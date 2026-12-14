-- Limits apply to the two Marketing workers sharing one provider account.
-- Provision only after confirming provider capacity. No row = paused.
create table propina_private.turnia_mail_budget (
 single_row boolean primary key default true check(single_row),
 per_minute integer not null check(per_minute>0),
 per_day integer not null check(per_day>0),
 per_31_days integer not null check(per_31_days>0),
 promo_per_day integer not null check(promo_per_day between 0 and per_day)
);
create table propina_private.turnia_mail_slots (
 claimed_at timestamptz not null,
 promotional boolean not null
);
create index turnia_mail_slots_time on propina_private.turnia_mail_slots(claimed_at);
alter table propina_private.turnia_mail_budget enable row level security;
alter table propina_private.turnia_mail_slots enable row level security;
revoke all on propina_private.turnia_mail_budget,propina_private.turnia_mail_slots from public,anon,authenticated,service_role;
revoke execute on function turnia_marketing_public.claim_confirmation(),turnia_marketing_public.promo_claim(uuid) from service_role;

-- Claim and reserve together. Never move a queued item to processing if capacity is unavailable.
create function turnia_marketing_public.budgeted_claim(rid uuid,promo boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
declare cap propina_private.turnia_mail_budget%rowtype; at_time timestamptz; job jsonb;
 m bigint; d bigint; p bigint; total bigint;
begin
 if promo is null or promo is distinct from (rid is not null) then raise exception 'Invalid queue'; end if;
 select * into cap from propina_private.turnia_mail_budget where single_row for update;
 if not found then return jsonb_build_object('deferred',true,'reason','not_configured'); end if;
 at_time:=clock_timestamp();
 delete from propina_private.turnia_mail_slots where claimed_at<=at_time-interval '744 hours';
 select count(*) filter(where claimed_at>at_time-interval '60 seconds'),
        count(*) filter(where claimed_at>at_time-interval '24 hours'),
        count(*) filter(where claimed_at>at_time-interval '24 hours' and promotional),
        count(*) into m,d,p,total
 from propina_private.turnia_mail_slots;
 if m>=cap.per_minute or d>=cap.per_day or total>=cap.per_31_days or (promo and p>=cap.promo_per_day) then
   return jsonb_build_object('deferred',true,'reason','budget');
 end if;
 if promo then job:=turnia_marketing_public.promo_claim(rid);
 else job:=turnia_marketing_public.claim_confirmation(); end if;
 if job->>'attempt_id' is not null then
   -- Make concurrent repeatable-read claimers restart rather than use a stale count.
   update propina_private.turnia_mail_budget set single_row=true where single_row;
   insert into propina_private.turnia_mail_slots values(clock_timestamp(),promo);
 end if;
 return job;
end $$;
revoke all on function turnia_marketing_public.budgeted_claim(uuid,boolean) from public,anon,authenticated;
grant execute on function turnia_marketing_public.budgeted_claim(uuid,boolean) to service_role;
create or replace function public.turnia_confirmation_claim()
returns jsonb language sql security invoker set search_path='' as $$
 select turnia_marketing_public.budgeted_claim(null,false)
$$;
create or replace function public.turnia_promo_claim(p_restaurant uuid)
returns jsonb language sql security invoker set search_path='' as $$
 select turnia_marketing_public.budgeted_claim(p_restaurant,true)
$$;

-- Only aggregate readiness and per-rule counts leave the database.
create or replace function propina_private.turnia_rules_preview(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare today date:=(now() at time zone 'America/Santiago')::date;
 s propina_private.turnia_marketing_settings%rowtype; lead integer; result jsonb;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 select * into s from propina_private.turnia_marketing_settings where restaurant_id=rid;
 lead:=coalesce(s.birthday_lead_days,7);
 with people as (
   select id,birthday_month,birthday_day,confirmed_at
   from propina_private.turnia_marketing_contacts
   where restaurant_id=rid and status='subscribed' and confirmed_at<=now()
     and mail_suppressed_at is null and consent_version=s.consent_version
 ), rules as (
   select r.*,a.approved_at,a.coupon_discount,
     propina_private.turnia_plan_promo_allowed(rid,r.kind,true) as plan_allowed
   from propina_private.turnia_marketing_rules r
   left join propina_private.turnia_marketing_approvals a
     on a.restaurant_id=r.restaurant_id and a.source=r.kind and a.source_id=r.kind and a.revision=r.revision
   where r.restaurant_id=rid
 ), dates as (
   select today+i as d from generate_series(0,6) i
 ), occurrences as (
   select r.kind,d.d,r.local_time,(d.d+r.local_time) at time zone 'America/Santiago' as due,
     case when r.kind='birthday' then extract(year from d.d+lead)::text else d.d::text end occurrence
   from rules r cross join dates d where r.enabled and
   (r.kind='birthday' or (r.kind in ('weekly','happy_hour') and r.weekday=extract(isodow from d.d)))
 ), counts as (
   select o.*, (select count(*) from people c where
     (o.kind<>'birthday' or (c.birthday_month=extract(month from o.d+lead)
       and (c.birthday_day=extract(day from o.d+lead)
         or (c.birthday_month=2 and c.birthday_day=29 and extract(day from o.d+lead)=28 and extract(month from o.d+lead+1)=3))))
     and not exists(select 1 from propina_private.turnia_marketing_outbox x
       where x.restaurant_id=rid and x.contact_id=c.id and x.source=o.kind and x.source_id=o.kind and x.occurrence=o.occurrence)
     and not exists(select 1 from propina_private.turnia_marketing_outbox x
       where x.restaurant_id=rid and x.contact_id=c.id and x.status in ('processing','accepted','uncertain')
       and x.attempted_at>o.due-interval '24 hours')
     and (select count(*) from propina_private.turnia_marketing_outbox x
       where x.restaurant_id=rid and x.contact_id=c.id and x.status in ('processing','accepted','uncertain')
       and x.attempted_at>o.due-interval '7 days')<3
   ) recipients from occurrences o where o.due>=now()
 )
 select jsonb_build_object('mode','simulation','timezone','America/Santiago','birthday_lead_days',lead,
   'birthday_discount_percent',coalesce(s.birthday_discount_percent,10),
   'confirmed_contacts',(select count(*) from people),
   'local_enabled',coalesce(s.enabled and s.promotions_enabled and s.promotions_start_at<=now(),false)
     and exists(select 1 from public.propina_restaurants r join propina_private.turnia_menus m on m.restaurant_id=r.id
       where r.id=rid and r.active and r.archived_at is null and m.published is not null
       and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)),
   'budget_configured',exists(select 1 from propina_private.turnia_mail_budget where promo_per_day>0),
   'automatic_coupons',coalesce(s.coupons_enabled and s.automatic_coupons_enabled,false),
   'rules',coalesce((select jsonb_agg(to_jsonb(r)-'restaurant_id' order by kind) from rules r),'[]'::jsonb),
   'upcoming',coalesce((select jsonb_agg(jsonb_build_object('kind',kind,'date',d,'time',local_time,'recipients',recipients)
     order by d,local_time,kind) from counts),'[]'::jsonb))
 into result;
 return result;
end $$;
