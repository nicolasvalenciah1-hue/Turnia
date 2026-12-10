-- Explicit guest recovery only: no scheduler, no delivery flags and no data backfill.
-- Keep prior attempts so late provider events still suppress the correct contact.
create index turnia_consent_tenant_requested on propina_private.turnia_marketing_consent_events(restaurant_id,occurred_at) where event_type='requested';
create index turnia_consent_contact_requested on propina_private.turnia_marketing_consent_events(contact_id,occurred_at) where event_type='requested';
create table propina_private.turnia_confirmation_history (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 contact_id uuid not null,
 created_at timestamptz not null,
 status text not null check(status in ('queued','processing','accepted','failed','uncertain','skipped')),
 attempt_id uuid,
 attempted_at timestamptz,
 finished_at timestamptz,
 provider_id text,
 error_code text,
 archived_at timestamptz not null default now(),
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade
);
create index turnia_confirmation_history_provider on propina_private.turnia_confirmation_history(provider_id) where provider_id is not null;
alter table propina_private.turnia_confirmation_history enable row level security;
revoke all on propina_private.turnia_confirmation_history from public,anon,authenticated;
create view propina_private.turnia_confirmation_attempts as
 select restaurant_id,contact_id,created_at,status,attempt_id,attempted_at,finished_at,provider_id,error_code from propina_private.turnia_marketing_confirmation_queue
 union all
 select restaurant_id,contact_id,created_at,status,attempt_id,attempted_at,finished_at,provider_id,error_code from propina_private.turnia_confirmation_history;
revoke all on propina_private.turnia_confirmation_attempts from public,anon,authenticated;

create or replace function turnia_marketing_public.config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('privacy_url',s.privacy_url,'consent_version',s.consent_version,'captcha_site_key',s.captcha_site_key)
 from propina_private.turnia_marketing_settings s
 join propina_private.turnia_menus m on m.restaurant_id=s.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and s.enabled and r.active and r.archived_at is null and (not propina_private.turnia_plan_required(r.id) or ((propina_private.turnia_plan_rights(r.id)->>'active')::boolean is true and (propina_private.turnia_plan_rights(r.id)->>'contact_limit')::integer>0))
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;

create or replace function turnia_marketing_public.request_registration(code uuid, person_name text, person_email text,
 birth_month smallint,birth_day smallint, consent boolean, version text)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; cid uuid; cfg jsonb; person record; job record; normalized text:=lower(btrim(person_email));
begin
 if consent is distinct from true then return false; end if;
 cfg:=turnia_marketing_public.config(code);
 if cfg is null or version is distinct from cfg->>'consent_version' then return false; end if;
 if person_name is null or char_length(btrim(person_name)) not between 1 and 100
 or normalized is null or char_length(normalized) not between 3 and 254
 or normalized !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then return false; end if;
 if not ((birth_month is null and birth_day is null) or
 (birth_month is not null and birth_day is not null and birth_month between 1 and 12 and birth_day between 1 and
 case birth_month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end)) then return false; end if;
 select m.restaurant_id into rid from propina_private.turnia_menus m where m.public_code=code;
 if rid is null then return false; end if;
 -- Bound new requests per tenant; serialize the check to avoid races.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(rid::text, 0));
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('plan-contacts:'||rid::text,0));
 -- Recheck settings after lock waits; policy/publication can have changed.
 cfg:=turnia_marketing_public.config(code);
 if cfg is null or version is distinct from cfg->>'consent_version' then return false; end if;
 select * into person from propina_private.turnia_marketing_contacts
 where restaurant_id=rid and email=normalized for update;
 if found then
  -- A public form cannot overwrite an existing person's identity or remove suppression.
  if person.status='subscribed' or person.mail_suppressed_at is not null then return true; end if;
  select * into job from propina_private.turnia_marketing_confirmation_queue where contact_id=person.id for update;
  if job.status='processing' then return true; end if;
  if job.status='queued' and job.created_at>now()-interval '24 hours' then return true; end if;
  if job.status in ('accepted','uncertain') and person.status='pending' and exists(
   select 1 from propina_private.turnia_marketing_tokens where contact_id=person.id and purpose='confirm' and expires_at>now() and used_at is null
  ) then return true; end if;
  if person.consent_requested_at>now()-interval '10 minutes' or
   (select count(*) from propina_private.turnia_marketing_consent_events where contact_id=person.id and event_type='requested' and occurred_at>now()-interval '24 hours')>=3 then return true; end if;
  if person.status='unsubscribed' and not propina_private.turnia_plan_registration_available(rid) then return true; end if;
 else
  if not propina_private.turnia_plan_registration_available(rid) then return true; end if;
 end if;
 -- Count requests, including retries, not just newly inserted contacts.
 if (select count(*) from propina_private.turnia_marketing_consent_events where restaurant_id=rid and event_type='requested' and occurred_at>now()-interval '10 minutes')>=50 then return true; end if;
 if person.id is null then
  insert into propina_private.turnia_marketing_contacts(restaurant_id,name,email,birthday_month,birthday_day,consent_version)
  values(rid,btrim(person_name),normalized,birth_month,birth_day,version) returning id into cid;
  if cid is null then return true; end if;
  insert into propina_private.turnia_marketing_confirmation_queue(restaurant_id,contact_id) values(rid,cid);
 else
  cid:=person.id;
  insert into propina_private.turnia_confirmation_history(restaurant_id,contact_id,created_at,status,attempt_id,attempted_at,finished_at,provider_id,error_code)
  select restaurant_id,contact_id,created_at,
   case when status='queued' then 'skipped' else status end,
   attempt_id,attempted_at,coalesce(finished_at,now()),provider_id,
   case when status='queued' then 'request_expired' else error_code end
  from propina_private.turnia_marketing_confirmation_queue where contact_id=cid;
  -- Old unsubscribe links stay valid; obsolete confirmations cannot reactivate consent.
  delete from propina_private.turnia_marketing_tokens where contact_id=cid and purpose='confirm';
  update propina_private.turnia_marketing_contacts set status='pending',consent_version=version,
   consent_requested_at=now(),confirmed_at=null,unsubscribed_at=null where id=cid;
  insert into propina_private.turnia_marketing_confirmation_queue(restaurant_id,contact_id) values(rid,cid)
  on conflict(contact_id) do update set created_at=now(),status='queued',attempt_id=null,
   attempted_at=null,finished_at=null,provider_id=null,error_code=null;
 end if;
 insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
 values(rid,cid,'requested',version);
 return true;
end;
$$;

create or replace function turnia_marketing_public.prepare_confirmation(cid uuid,aid uuid,confirm_hash text,unsubscribe_hash text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare rid uuid;
begin
 if confirm_hash is null or unsubscribe_hash is null or confirm_hash !~ '^[0-9a-f]{64}$' or unsubscribe_hash !~ '^[0-9a-f]{64}$' or confirm_hash=unsubscribe_hash then return false; end if;
 -- Same lock order as registration and token consumption.
 perform 1 from propina_private.turnia_marketing_contacts where id=cid for update;
 select q.restaurant_id into rid from propina_private.turnia_marketing_confirmation_queue q
 join propina_private.turnia_marketing_contacts c on c.id=q.contact_id and c.restaurant_id=q.restaurant_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=q.restaurant_id
 join public.propina_restaurants r on r.id=q.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=q.restaurant_id
 where q.contact_id=cid and q.attempt_id=aid and q.status='processing'
 and q.attempted_at>now()-interval '10 minutes' and c.status='pending' and c.mail_suppressed_at is null
 and s.enabled and s.consent_version=c.consent_version and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id) for update of q;
 if not found then return false; end if;
 if exists(select 1 from propina_private.turnia_marketing_tokens where contact_id=cid and purpose='confirm') then return false; end if;
 insert into propina_private.turnia_marketing_tokens(token_hash,restaurant_id,contact_id,purpose,expires_at)
 values(confirm_hash,rid,cid,'confirm',now()+interval '48 hours'),(unsubscribe_hash,rid,cid,'unsubscribe','infinity'::timestamptz);
 return true;
end;
$fn$;

create or replace function propina_private.turnia_marketing_admin(rid uuid, search text, state text, page integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb; needle text:=lower(btrim(coalesce(search,''))); today date:=(now() at time zone 'America/Santiago')::date;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso para administrar este restaurante.' using errcode='42501'; end if;
 if length(needle)>100 or state is null or state not in ('all','pending','subscribed','unsubscribed') or page is null or page not between 0 and 10000 then raise exception 'Filtro inválido.'; end if;
 with contacts as (
 select c.*, (select min(candidate) from (
 select pg_catalog.make_date(y,c.birthday_month,least(c.birthday_day,case when c.birthday_month=2 and not (y%4=0 and (y%100<>0 or y%400=0)) then 28 else 31 end)) as candidate
 from (values(extract(year from today)::int),(extract(year from today)::int+1)) years(y)
 where c.birthday_month is not null) dates where candidate>=today) as next_birthday
 from propina_private.turnia_marketing_contacts c where c.restaurant_id=rid
 ), filtered as (
 select * from contacts where (state='all' or status=state) and (needle='' or strpos(lower(name),needle)>0 or strpos(email,needle)>0)
 ), paged as (
 select id,name,email,status,birthday_month,birthday_day,next_birthday,created_at,confirmed_at from filtered order by created_at desc,id limit 50 offset page*50
 )
 select jsonb_build_object(
 'settings',coalesce((select jsonb_build_object('enabled',s.enabled,'birthday_discount_percent',s.birthday_discount_percent,'birthday_lead_days',s.birthday_lead_days,'updated_at',s.updated_at) from propina_private.turnia_marketing_settings s where s.restaurant_id=rid),
 jsonb_build_object('enabled',false,'birthday_discount_percent',10,'birthday_lead_days',7,'updated_at',null)),
 'counts',jsonb_build_object('total',(select count(*) from contacts),'subscribed',(select count(*) from contacts where status='subscribed'),'pending',(select count(*) from contacts where status='pending'),'unsubscribed',(select count(*) from contacts where status='unsubscribed'),'birthdays',(select count(*) from contacts where status='subscribed' and next_birthday<today+30)),
 'confirmation_delivery',(select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_confirmation_attempts where restaurant_id=rid group by status) qstats),
 'total_filtered',(select count(*) from filtered),
 'contacts',coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc,p.id) from paged p),'[]'::jsonb),
 'birthdays',coalesce((select jsonb_agg(to_jsonb(b) order by b.next_birthday,b.id) from (select id,name,next_birthday from contacts where status='subscribed' and next_birthday<today+30 order by next_birthday,id limit 50) b),'[]'::jsonb)
 ) into result;
 return result;
end;
$$;

create or replace function propina_private.turnia_confirmation_summary(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 return (select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_confirmation_attempts where restaurant_id=rid group by status) totals);
end;
$fn$;

create or replace function propina_private.turnia_marketing_stats(rid uuid,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare today date:=(now() at time zone 'America/Santiago')::date; first_day date; start_at timestamptz; end_at timestamptz; result jsonb;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if days is null or days not in (7,30,90) then raise exception 'Periodo inválido.'; end if;
 first_day:=today-days+1;
 start_at:=first_day::timestamp at time zone 'America/Santiago';
 end_at:=(today+1)::timestamp at time zone 'America/Santiago';
 with registrations as (
  select (created_at at time zone 'America/Santiago')::date d,count(*) n,count(*) filter(where confirmed_at is not null) confirmed
  from propina_private.turnia_marketing_contacts where restaurant_id=rid and created_at>=start_at and created_at<end_at group by 1
 ), events as (
  select (occurred_at at time zone 'America/Santiago')::date d,count(*) filter(where event_type='confirmed') confirmed,count(*) filter(where event_type='unsubscribed') optouts
  from propina_private.turnia_marketing_consent_events where restaurant_id=rid and occurred_at>=start_at and occurred_at<end_at group by 1
 ), issued as (
  select (issued_at at time zone 'America/Santiago')::date d,count(*) n,count(*) filter(where redeemed_at is not null) redeemed_cohort
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and issued_at>=start_at and issued_at<end_at group by 1
 ), redeemed as (
  select (redeemed_at at time zone 'America/Santiago')::date d,count(*) n,sum(eligible_subtotal) gross,sum(discount_amount) discount
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and redeemed_at>=start_at and redeemed_at<end_at group by 1
 ), daily as (
  select first_day+i d,coalesce(r.n,0) registrations,coalesce(r.confirmed,0) confirmed_cohort,coalesce(e.confirmed,0) confirmations,coalesce(e.optouts,0) optouts,coalesce(j.n,0) issued,coalesce(j.redeemed_cohort,0) redeemed_cohort,coalesce(k.n,0) redeemed,coalesce(k.gross,0) gross_clp,coalesce(k.discount,0) discount_clp
  from generate_series(0,days-1) i left join registrations r on r.d=first_day+i left join events e on e.d=first_day+i left join issued j on j.d=first_day+i left join redeemed k on k.d=first_day+i
 ), offers as (
  select offer_key,min(title) title,count(*) filter(where issued_at>=start_at and issued_at<end_at) issued,
  count(*) filter(where redeemed_at>=start_at and redeemed_at<end_at) redeemed,
  coalesce(sum(eligible_subtotal) filter(where redeemed_at>=start_at and redeemed_at<end_at),0) gross_clp,
  coalesce(sum(discount_amount) filter(where redeemed_at>=start_at and redeemed_at<end_at),0) discount_clp
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and ((issued_at>=start_at and issued_at<end_at) or (redeemed_at>=start_at and redeemed_at<end_at)) group by offer_key order by redeemed desc,issued desc,offer_key limit 20
 )
 select jsonb_build_object('days',days,'from',first_day,'to',today,'timezone','America/Santiago',
 'current_subscribers',(select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and status='subscribed'),
 'totals',(select jsonb_build_object('registrations',sum(registrations),'confirmed_cohort',sum(confirmed_cohort),'confirmations',sum(confirmations),'optouts',sum(optouts),'issued',sum(issued),'redeemed_cohort',sum(redeemed_cohort),'redeemed',sum(redeemed),'gross_clp',sum(gross_clp),'discount_clp',sum(discount_clp)) from daily),
 'confirmation_attempts',(select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_confirmation_attempts where restaurant_id=rid and attempted_at>=start_at and attempted_at<end_at group by status) q),
 'daily',(select jsonb_agg(to_jsonb(d) order by d.d) from daily d),
 'offers',(select coalesce(jsonb_agg(to_jsonb(o) order by o.redeemed desc,o.issued desc,o.offer_key),'[]'::jsonb) from offers o),
 'promotional_delivery_available',false) into result;
 return result;
end;
$fn$;

create or replace function turnia_marketing_public.record_delivery(eid text,pid text,k text,occurred timestamptz)
returns text language plpgsql security definer set search_path='' as $fn$
declare match record; matches integer; n integer;
begin
 if eid is null or length(eid) not between 1 and 200 or pid is null or length(pid) not between 1 and 200 or k is null or k not in ('delivered','delivery_delayed','bounced','complained','failed','suppressed') or occurred is null or occurred>now()+interval '10 minutes' then return 'invalid'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('delivery:'||pid,0));
 if exists(select 1 from propina_private.turnia_marketing_delivery_events where event_id=eid) then return 'duplicate'; end if;
 select count(*) into matches from (
 select id from propina_private.turnia_marketing_outbox where provider_id=pid
 union all select contact_id from propina_private.turnia_confirmation_attempts where provider_id=pid
 ) q;
 if matches<>1 then return 'unmatched'; end if;
 select o.restaurant_id,o.contact_id,o.id promo_id into match from propina_private.turnia_marketing_outbox o where o.provider_id=pid;
 if not found then select q.restaurant_id,q.contact_id,null::uuid promo_id into match from propina_private.turnia_confirmation_attempts q where q.provider_id=pid; end if;
 insert into propina_private.turnia_marketing_delivery_events(event_id,provider_id,kind,occurred_at,restaurant_id,contact_id,promo_id)
 values(eid,pid,k,occurred,match.restaurant_id,match.contact_id,match.promo_id) on conflict do nothing;
 get diagnostics n=row_count;
 if n=0 then return 'duplicate'; end if;
 -- Suppression is separate from a voluntary unsubscribe; do not invent consent events.
 if k in ('bounced','complained','suppressed') then
 update propina_private.turnia_marketing_contacts set mail_suppressed_at=coalesce(mail_suppressed_at,now()) where restaurant_id=match.restaurant_id and id=match.contact_id;
 end if;
 return 'recorded';
end;
$fn$;

-- Reconfirmed guests do not receive stale promotional jobs from an earlier consent.
create or replace function turnia_marketing_public.promo_eligible(job uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_marketing_outbox o
 join propina_private.turnia_marketing_contacts c on c.restaurant_id=o.restaurant_id and c.id=o.contact_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=o.restaurant_id
 join public.propina_restaurants r on r.id=o.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=o.restaurant_id
 join propina_private.turnia_marketing_approvals a on a.restaurant_id=o.restaurant_id and a.source=o.source and a.source_id=o.source_id and a.revision=o.source_revision
 where o.id=job and propina_private.turnia_plan_promo_allowed(o.restaurant_id,o.source,false) and o.expires_at>now() and o.due_at<=now() and o.due_at>=greatest(s.promotions_start_at,a.approved_at)
 and s.enabled and s.promotions_enabled and o.due_at>=c.confirmed_at and c.status='subscribed' and c.mail_suppressed_at is null and c.consent_version=s.consent_version
 and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and ((o.source='campaign' and exists(select 1 from propina_private.turnia_marketing_campaigns k where k.restaurant_id=o.restaurant_id and k.id::text=o.source_id and k.revision=o.source_revision and k.status='planned'))
 or (o.source<>'campaign' and exists(select 1 from propina_private.turnia_marketing_rules k where k.restaurant_id=o.restaurant_id and k.kind=o.source and k.revision=o.source_revision and k.enabled))));
$fn$;
