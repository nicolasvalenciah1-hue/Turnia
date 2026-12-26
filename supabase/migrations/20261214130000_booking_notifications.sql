-- Read-only operations view. Private mail/provider credentials and tokens never leave this RPC.
create function propina_private.turnia_booking_mail_day(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare lo timestamptz;hi timestamptz;result jsonb;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-730 or d>(now() at time zone 'America/Santiago')::date+365 then
   raise exception 'Fecha fuera de rango.';
 end if;
 lo:=d::timestamp at time zone 'America/Santiago';
 hi:=(d+1)::timestamp at time zone 'America/Santiago';
 with entries as (
   select m.id,q.id request_id,q.booking_id,coalesce(b.guest_name,q.guest_name) guest_name,
     coalesce(b.starts_at at time zone 'America/Santiago',q.local_start) local_start,
     m.kind,m.generation,m.booking_revision,b.revision current_revision,m.due_at,m.expires_at,
     m.attempted_at,m.finished_at,m.status,
     m.booking_revision is not null and m.booking_revision is distinct from b.revision as previous_version,
     case when m.status='processing' and m.attempted_at<now()-interval '10 minutes' then 'uncertain'
          when m.status='queued' and m.expires_at<=now() then 'expired'
          when m.status='queued' and (
            (m.booking_revision is not null and m.booking_revision is distinct from b.revision)
            or (m.kind in ('accepted','reminder') and b.status is distinct from 'confirmed')
            or (m.kind='cancelled' and b.status is distinct from 'cancelled')
            or (m.kind='verify' and q.email_verified_at is not null)
            or (m.kind='declined' and q.status is distinct from 'declined')) then 'obsolete'
          when m.status='queued' and m.due_at>now() then 'scheduled'
          else m.status end display_status
   from propina_private.turnia_booking_requests q
   join propina_private.turnia_booking_mail_queue m on m.restaurant_id=q.restaurant_id and m.request_id=q.id
   left join propina_private.turnia_bookings b on b.restaurant_id=q.restaurant_id and b.id=q.booking_id
   where q.restaurant_id=rid and q.email_verified_at is not null
     and ((b.id is not null and b.starts_at<hi and b.ends_at>lo)
       or (b.id is null and q.local_start>=d::timestamp and q.local_start<(d+1)::timestamp))
 ), recent as (
   select * from entries order by due_at desc,id desc limit 100
 )
 select jsonb_build_object('date',d,'enabled',coalesce((select transactional_mail_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),
   'total',(select count(*) from entries),
   'messages',coalesce((select jsonb_agg(to_jsonb(r) order by due_at desc,id desc) from recent r),'[]'::jsonb))
 into result;
 return result;
end $$;
revoke all on function propina_private.turnia_booking_mail_day(uuid,date) from public,anon,service_role;
grant execute on function propina_private.turnia_booking_mail_day(uuid,date) to authenticated;
create function public.turnia_booking_mail_day(p_restaurant uuid,p_date date)
returns jsonb language sql stable security invoker set search_path='' as $$
 select propina_private.turnia_booking_mail_day(p_restaurant,p_date)
$$;
revoke all on function public.turnia_booking_mail_day(uuid,date) from public,anon,service_role;
grant execute on function public.turnia_booking_mail_day(uuid,date) to authenticated;


create or replace function turnia_reservations_public.mail_claim(rid uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare m record;aid uuid:=gen_random_uuid();
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('booking-mail:'||rid::text,0));
 update propina_private.turnia_booking_mail_queue set status='uncertain',finished_at=now() where restaurant_id=rid and status='processing' and attempted_at<now()-interval '10 minutes';
 update propina_private.turnia_booking_mail_queue set status='skipped',finished_at=now() where restaurant_id=rid and status='queued' and expires_at<=now();
 select a.*,coalesce(b.guest_name,q.guest_name) guest_name,q.email,coalesce(b.party_size,q.party_size) party_size,coalesce(b.starts_at at time zone 'America/Santiago',q.local_start) local_start,q.expires_at request_expiry,r.name restaurant_name into m
 from propina_private.turnia_booking_mail_queue a join propina_private.turnia_booking_requests q on q.restaurant_id=a.restaurant_id and q.id=a.request_id join public.propina_restaurants r on r.id=a.restaurant_id left join propina_private.turnia_bookings b on b.restaurant_id=q.restaurant_id and b.id=q.booking_id
 where a.restaurant_id=rid and a.status='queued' and a.due_at<=now() order by a.due_at,a.id limit 1 for update of a skip locked;
 if not found then return null;end if;
 if not turnia_reservations_public.mail_eligible(m.id) then update propina_private.turnia_booking_mail_queue set status='skipped',finished_at=now() where id=m.id;return jsonb_build_object('skipped',true);end if;
 update propina_private.turnia_booking_mail_queue set status='processing',attempt_id=aid,attempted_at=now() where id=m.id;
 return jsonb_build_object('id',m.id,'attempt_id',aid,'kind',m.kind,'name',m.guest_name,'email',m.email,'party_size',m.party_size,'local_start',to_char(m.local_start,'YYYY-MM-DD HH24:MI'),'restaurant_name',m.restaurant_name,'updated',m.kind='accepted' and exists(select 1 from propina_private.turnia_booking_mail_queue prior where prior.restaurant_id=m.restaurant_id and prior.request_id=m.request_id and prior.kind='accepted' and prior.generation<m.generation));
end;
$fn$;
