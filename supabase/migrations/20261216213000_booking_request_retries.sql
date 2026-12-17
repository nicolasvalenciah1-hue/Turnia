-- Keep the original function signature, privileges, tenant lock and queue trigger.
create or replace function turnia_reservations_public.request(code uuid,req uuid,person text,email_input text,guests integer,local_st timestamp)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare cfg jsonb; rid uuid; normalized text:=lower(btrim(email_input)); st timestamptz; available jsonb; previous propina_private.turnia_booking_requests%rowtype;
begin
 cfg:=turnia_reservations_public.config(code);
 if cfg is null or req is null or person is null or length(btrim(person)) not between 1 and 100 or normalized is null or length(normalized) not between 3 and 254 or normalized !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or guests is null or guests not between 1 and 40 or local_st is null then return false;end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 cfg:=turnia_reservations_public.config(code);if cfg is null then return false;end if;
 -- Only acknowledge a retry of the same pending request after a lost response.
 select * into previous from propina_private.turnia_booking_requests
 where restaurant_id=rid and request_id=req;
 if found then
  return previous.guest_name=btrim(person) and previous.email=normalized
     and previous.party_size=guests and previous.local_start=local_st
     and previous.status='pending' and previous.expires_at>clock_timestamp();
 end if;
 st:=local_st at time zone 'America/Santiago';
 if local_st<>date_trunc('minute',local_st) or st<now()+interval '30 minutes' or (st at time zone 'America/Santiago') is distinct from local_st then return false;end if;
 if (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and received_at>now()-interval '10 minutes')>=20 or (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and email=normalized and received_at>now()-interval '24 hours')>=3 then return false;end if;
 available:=turnia_reservations_public.slots(code,local_st::date,guests);
 if available is null or not exists(select 1 from jsonb_array_elements_text(available->'slots') x where x=to_char(local_st,'YYYY-MM-DD"T"HH24:MI')) then return false;end if;
 insert into propina_private.turnia_booking_requests(restaurant_id,request_id,guest_name,email,party_size,local_start,duration_minutes,expires_at) values(rid,req,btrim(person),normalized,guests,local_st,(cfg->>'duration_minutes')::integer,least(st,now()+interval '24 hours'));
 return true;
end;
$fn$;
