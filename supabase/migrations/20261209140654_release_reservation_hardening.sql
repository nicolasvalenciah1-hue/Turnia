-- Additive release hardening. No rows are rewritten and no service is enabled.
create or replace function propina_private.turnia_booking_lock(rid uuid)
returns void language plpgsql security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 -- Access can be revoked while this transaction waits behind another operator.
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
end;
$fn$;

-- The public form has no UTC-offset selector. Do not silently pick an occurrence
-- of a repeated local hour during the Chile continental autumn transition.
create function propina_private.turnia_booking_unambiguous(st timestamptz)
returns boolean language sql stable set search_path='' as $fn$
 select st is not null
 and ((st-interval '1 hour') at time zone 'America/Santiago')<>(st at time zone 'America/Santiago')
 and ((st+interval '1 hour') at time zone 'America/Santiago')<>(st at time zone 'America/Santiago');
$fn$;
revoke all on function propina_private.turnia_booking_unambiguous(timestamptz) from public,anon,authenticated;
create function propina_private.turnia_booking_check_clock()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if not propina_private.turnia_booking_unambiguous(new.starts_at) or not propina_private.turnia_booking_unambiguous(new.ends_at) then
 raise exception 'Horario ambiguo por cambio de hora en Chile. Elige otro horario.';
 end if;
 return new;
end;
$fn$;
revoke all on function propina_private.turnia_booking_check_clock() from public,anon,authenticated;
create trigger turnia_booking_check_clock before insert or update of starts_at,ends_at on propina_private.turnia_bookings for each row execute function propina_private.turnia_booking_check_clock();

create or replace function propina_private.turnia_booking_slots_internal(rid uuid,d date,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+365 or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta de disponibilidad inválida.';end if;
 if not coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) then return jsonb_build_object('configured',false,'slots','[]'::jsonb);end if;
 return jsonb_build_object('configured',true,'slots',coalesce((select jsonb_agg(jsonb_build_object('local_start',to_char(s.local_st,'YYYY-MM-DD"T"HH24:MI'),'tables',s.tables) order by s.local_st) from (
 select x.local_st,jsonb_agg(to_jsonb(t) order by cardinality(t.table_ids),t.capacity,t.name,t.id) tables
 from (select d::timestamp+i*interval '15 minutes' local_st from generate_series(0,95) i) x
 cross join lateral (select x.local_st at time zone 'America/Santiago' st) z
 cross join lateral propina_private.turnia_booking_candidates(rid,z.st,z.st+minutes*interval '1 minute',guests) t
 where z.st>=now() and (z.st at time zone 'America/Santiago')=x.local_st
 and propina_private.turnia_booking_unambiguous(z.st) and propina_private.turnia_booking_unambiguous(z.st+minutes*interval '1 minute')
 and propina_private.turnia_booking_in_hours(rid,z.st,z.st+minutes*interval '1 minute')
 group by x.local_st) s),'[]'::jsonb));
end;
$fn$;
