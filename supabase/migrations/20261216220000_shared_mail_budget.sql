-- One budget across three queues. No account credentials or automatic activation.
alter table propina_private.turnia_mail_slots
 add column booking boolean not null default false,
 add constraint turnia_mail_slot_channel check(not (booking and promotional));
alter table propina_private.turnia_mail_budget
 add column per_second integer not null default 5 check(per_second>0),
 add column booking_reserve_day integer not null default 0 check(booking_reserve_day between 0 and per_day),
 add column booking_reserve_31_days integer not null default 0 check(booking_reserve_31_days between 0 and per_31_days);

create function propina_private.turnia_mail_usage_at(mark timestamptz)
returns table(last_second bigint,last_minute bigint,last_day bigint,last_month bigint,
              promo_day bigint,booking_day bigint,booking_month bigint)
language sql stable security invoker set search_path='' as $$
 select count(*) filter(where claimed_at>mark-interval '1 second'),
        count(*) filter(where claimed_at>mark-interval '60 seconds'),
        count(*) filter(where claimed_at>mark-interval '24 hours'),count(*),
        count(*) filter(where promotional and claimed_at>mark-interval '24 hours'),
        count(*) filter(where booking and claimed_at>mark-interval '24 hours'),
        count(*) filter(where booking)
 from propina_private.turnia_mail_slots where claimed_at>mark-interval '744 hours'
$$;
revoke all on function propina_private.turnia_mail_usage_at(timestamptz) from public,anon,authenticated,service_role;

create function propina_private.turnia_shared_mail_claim(channel text,rid uuid)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare cap propina_private.turnia_mail_budget%rowtype; mark timestamptz; usage record; job jsonb;
begin
 if channel is null or channel not in ('booking','confirmation','promo')
    or (channel='confirmation') is distinct from (rid is null) then
   raise exception 'Invalid queue';
 end if;
 select * into cap from propina_private.turnia_mail_budget where single_row for update;
 if not found then return jsonb_build_object('deferred',true,'reason','not_configured'); end if;
 mark:=clock_timestamp();
 delete from propina_private.turnia_mail_slots where claimed_at<=mark-interval '744 hours';
 select * into usage from propina_private.turnia_mail_usage_at(mark);
 if usage.last_second>=cap.per_second or usage.last_minute>=cap.per_minute
    or usage.last_day>=cap.per_day or usage.last_month>=cap.per_31_days
    or (channel='promo' and usage.promo_day>=cap.promo_per_day)
    or (channel<>'booking' and (
      usage.last_day-usage.booking_day>=cap.per_day-cap.booking_reserve_day or
      usage.last_month-usage.booking_month>=cap.per_31_days-cap.booking_reserve_31_days)) then
   return jsonb_build_object('deferred',true,'reason','budget');
 end if;
 case channel
  when 'booking' then job:=turnia_reservations_public.mail_claim(rid);
  when 'confirmation' then job:=turnia_marketing_public.claim_confirmation();
  when 'promo' then job:=turnia_marketing_public.promo_claim(rid);
 end case;
 if job->>'attempt_id' is not null then
   -- Make repeatable-read writers restart instead of using stale counts.
   update propina_private.turnia_mail_budget set single_row=true where single_row;
   insert into propina_private.turnia_mail_slots(claimed_at,promotional,booking)
    values(clock_timestamp(),channel='promo',channel='booking');
 end if;
 return job;
end $$;
revoke all on function propina_private.turnia_shared_mail_claim(text,uuid) from public,anon,authenticated,service_role;

create or replace function turnia_marketing_public.budgeted_claim(rid uuid,promo boolean)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if promo is null then raise exception 'Invalid queue'; end if;
 return propina_private.turnia_shared_mail_claim(case when promo then 'promo' else 'confirmation' end,rid);
end $$;
revoke all on function turnia_reservations_public.mail_claim(uuid) from public,anon,authenticated,service_role;
create function turnia_reservations_public.budgeted_mail_claim(rid uuid)
returns jsonb language sql security definer set search_path='' as $$
 select propina_private.turnia_shared_mail_claim('booking',rid)
$$;
revoke all on function turnia_reservations_public.budgeted_mail_claim(uuid) from public,anon,authenticated;
grant execute on function turnia_reservations_public.budgeted_mail_claim(uuid) to service_role;
create or replace function public.turnia_booking_mail_claim(p_restaurant uuid)
returns jsonb language sql security invoker set search_path='' as $$
 select turnia_reservations_public.budgeted_mail_claim(p_restaurant)
$$;

-- The owner sees aggregate attempts only, never addresses or message IDs.
create function public.turnia_owner_mail_usage()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare cap propina_private.turnia_mail_budget%rowtype; usage record;
begin
 if auth.uid() is null or propina_private.is_turnia_notification_owner() is distinct from true then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 select * into cap from propina_private.turnia_mail_budget where single_row;
 if not found then return jsonb_build_object('configured',false); end if;
 select * into usage from propina_private.turnia_mail_usage_at(statement_timestamp());
 return jsonb_build_object('configured',true,
  'day',usage.last_day,'day_limit',cap.per_day,'month',usage.last_month,'month_limit',cap.per_31_days,
  'promo',usage.promo_day,'promo_limit',cap.promo_per_day,'bookings',usage.booking_day,'booking_month',usage.booking_month,
  'reserved_day',cap.booking_reserve_day,'reserved_month',cap.booking_reserve_31_days);
end $$;
revoke all on function public.turnia_owner_mail_usage() from public,anon,authenticated,service_role;
grant execute on function public.turnia_owner_mail_usage() to authenticated;
