-- Turnia Reservas: independent administrative foundation.
-- No public booking, payment or notifications are enabled by this migration.
create table propina_private.turnia_booking_settings (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 timezone text not null default 'America/Santiago' check(timezone='America/Santiago'),
 duration_minutes integer not null default 90 check(duration_minutes between 15 and 360),
 public_enabled boolean not null default false check(not public_enabled)
);
create table propina_private.turnia_booking_rooms (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 name text not null check(length(btrim(name)) between 1 and 80),
 active boolean not null default true,
 unique(restaurant_id,id)
);
create unique index turnia_booking_room_name on propina_private.turnia_booking_rooms(restaurant_id,lower(name));
create table propina_private.turnia_booking_tables (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 room_id uuid not null,
 name text not null check(length(btrim(name)) between 1 and 40),
 capacity integer not null check(capacity between 1 and 40),
 active boolean not null default true,
 unique(restaurant_id,id),
 foreign key(restaurant_id,room_id) references propina_private.turnia_booking_rooms(restaurant_id,id) on delete restrict
);
create unique index turnia_booking_table_name on propina_private.turnia_booking_tables(restaurant_id,room_id,lower(name));
create table propina_private.turnia_bookings (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 table_id uuid not null,
 request_id uuid not null,
 guest_name text not null check(length(btrim(guest_name)) between 1 and 100),
 guest_contact text not null default '' check(length(guest_contact)<=200),
 party_size integer not null check(party_size between 1 and 40),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 status text not null default 'confirmed' check(status in ('pending','confirmed','seated','completed','cancelled','no_show')),
 source text not null default 'manual' check(source in ('manual','walk_in')),
 note text not null default '' check(length(note)<=300),
 revision integer not null default 1,
 created_by uuid not null references auth.users(id),
 updated_at timestamptz not null default now(),
 unique(restaurant_id,id),
 unique(restaurant_id,request_id),
 foreign key(restaurant_id,table_id) references propina_private.turnia_booking_tables(restaurant_id,id) on delete restrict,
 check(ends_at>starts_at and ends_at<=starts_at+interval '6 hours')
);
create index turnia_booking_overlap on propina_private.turnia_bookings(restaurant_id,table_id,starts_at,ends_at) where status in ('pending','confirmed','seated');
create index turnia_booking_day on propina_private.turnia_bookings(restaurant_id,starts_at);
create table propina_private.turnia_booking_events (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 booking_id uuid not null,
 actor uuid not null references auth.users(id),
 action text not null check(action in ('created','rescheduled','status')),
 from_status text,
 to_status text not null,
 occurred_at timestamptz not null default now(),
 foreign key(restaurant_id,booking_id) references propina_private.turnia_bookings(restaurant_id,id) on delete restrict
);
alter table propina_private.turnia_booking_settings enable row level security;
alter table propina_private.turnia_booking_rooms enable row level security;
alter table propina_private.turnia_booking_tables enable row level security;
alter table propina_private.turnia_bookings enable row level security;
alter table propina_private.turnia_booking_events enable row level security;
revoke all on propina_private.turnia_booking_settings,propina_private.turnia_booking_rooms,propina_private.turnia_booking_tables,propina_private.turnia_bookings,propina_private.turnia_booking_events from public,anon,authenticated;

-- Reuse existing confirmed editor authorization; every mutating path uses
-- a tenant lock, including table configuration, to serialize overlap checks.
create function propina_private.turnia_booking_lock(rid uuid)
returns void language plpgsql security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
end;
$fn$;
revoke all on function propina_private.turnia_booking_lock(uuid) from public,anon,authenticated;

create function propina_private.turnia_booking_room_save(rid uuid,room uuid,label text,on_state boolean)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if label is null or length(btrim(label)) not between 1 and 80 or on_state is null then raise exception 'Salón inválido.';end if;
 if room is null then insert into propina_private.turnia_booking_rooms(restaurant_id,name,active) values(rid,btrim(label),on_state) returning id into result;
 else
 if not on_state and exists(select 1 from propina_private.turnia_booking_tables t join propina_private.turnia_bookings b on b.restaurant_id=t.restaurant_id and b.table_id=t.id where t.restaurant_id=rid and t.room_id=room and b.status in ('pending','confirmed','seated') and (b.ends_at>now() or b.status='seated')) then raise exception 'Hay reservas activas en este salón.';end if;
 update propina_private.turnia_booking_rooms set name=btrim(label),active=on_state where restaurant_id=rid and id=room returning id into result;
 end if;
 if result is null then raise exception 'Salón no disponible.';end if;return result;
end;
$fn$;
create function propina_private.turnia_booking_table_save(rid uuid,tid uuid,room uuid,label text,seats integer,on_state boolean)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if label is null or length(btrim(label)) not between 1 and 40 or seats is null or seats not between 1 and 40 or on_state is null then raise exception 'Mesa inválida.';end if;
 if not exists(select 1 from propina_private.turnia_booking_rooms where restaurant_id=rid and id=room and active) then raise exception 'Salón no disponible.';end if;
 if tid is null then insert into propina_private.turnia_booking_tables(restaurant_id,room_id,name,capacity,active) values(rid,room,btrim(label),seats,on_state) returning id into result;
 else
 if exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.table_id=tid and b.status in ('pending','confirmed','seated') and (b.ends_at>now() or b.status='seated') and (not on_state or b.party_size>seats)) then raise exception 'La mesa tiene reservas activas incompatibles.';end if;
 update propina_private.turnia_booking_tables set room_id=room,name=btrim(label),capacity=seats,active=on_state where restaurant_id=rid and id=tid returning id into result;
 end if;
 if result is null then raise exception 'Mesa no disponible.';end if;return result;
end;
$fn$;
create function propina_private.turnia_booking_save(rid uuid,bid uuid,expected integer,req uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare t uuid; person text; contact text; memo text; guests integer; st timestamptz; en timestamptz; local_st timestamp; minutes integer; src text; state text; prior record; result record;
begin
 perform propina_private.turnia_booking_lock(rid);
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>6000 or expected is null or req is null then raise exception 'Reserva inválida.';end if;
 if bid is null then
 select id,revision into result from propina_private.turnia_bookings where restaurant_id=rid and request_id=req;
 if found then return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',true);end if;
 if expected<>0 then raise exception 'Versión inválida.';end if;
 else
 select * into prior from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected;
 if not found or prior.status not in ('pending','confirmed') then raise exception 'Reserva desactualizada o no editable.';end if;
 end if;
 t:=(doc->>'table_id')::uuid;person:=btrim(doc->>'guest_name');contact:=btrim(coalesce(doc->>'guest_contact',''));memo:=btrim(coalesce(doc->>'note',''));
 guests:=(doc->>'party_size')::integer;local_st:=(doc->>'local_start')::timestamp; minutes:=(doc->>'duration_minutes')::integer;
 st:=local_st at time zone 'America/Santiago';en:=st+minutes*interval '1 minute';
 if local_st is null or minutes is null or minutes not between 15 and 360 or (st at time zone 'America/Santiago') is distinct from local_st then raise exception 'Horario local inválido.';end if;
 src:=coalesce(doc->>'source','manual');state:=coalesce(doc->>'status','confirmed');
 if person is null or length(person) not between 1 and 100 or length(contact)>200 or length(memo)>300 or guests is null or guests not between 1 and 40 or st is null or en is null or st<now()-interval '15 minutes' or st>now()+interval '365 days' or en<st+interval '15 minutes' or en>st+interval '6 hours' or src not in ('manual','walk_in') or state not in ('pending','confirmed') then raise exception 'Revisa nombre, fecha, duración y cantidad de personas.';end if;
 if not exists(select 1 from propina_private.turnia_booking_tables a join propina_private.turnia_booking_rooms r on r.restaurant_id=a.restaurant_id and r.id=a.room_id where a.restaurant_id=rid and a.id=t and a.active and r.active and a.capacity>=guests) then raise exception 'Mesa no disponible o capacidad insuficiente.';end if;
 if exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.table_id=t and b.id is distinct from bid and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes'))) then raise exception 'La mesa ya tiene una reserva en ese horario.';end if;
 if bid is null then
 insert into propina_private.turnia_bookings(restaurant_id,table_id,request_id,guest_name,guest_contact,party_size,starts_at,ends_at,status,source,note,created_by) values(rid,t,req,person,contact,guests,st,en,state,src,memo,auth.uid()) returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,to_status) values(rid,result.id,auth.uid(),'created',state);
 else
 update propina_private.turnia_bookings set table_id=t,guest_name=person,guest_contact=contact,party_size=guests,starts_at=st,ends_at=en,note=memo,revision=revision+1,updated_at=now() where restaurant_id=rid and id=bid returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,from_status,to_status) values(rid,bid,auth.uid(),'rescheduled',prior.status,prior.status);
 end if;
 return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',false);
end;
$fn$;
create function propina_private.turnia_booking_status(rid uuid,bid uuid,expected integer,next_status text)
returns integer language plpgsql security definer set search_path='' as $fn$
declare b record; result integer;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into b from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected;
 if not found then raise exception 'Reserva desactualizada.';end if;
 if not coalesce((b.status='pending' and next_status in ('confirmed','cancelled')) or (b.status='confirmed' and next_status in ('seated','cancelled','no_show')) or (b.status='seated' and next_status='completed'),false) then raise exception 'Cambio de estado inválido.';end if;
 if next_status='seated' and (b.starts_at>now()+interval '15 minutes' or b.ends_at<=now() or exists(select 1 from propina_private.turnia_bookings x where x.restaurant_id=rid and x.table_id=b.table_id and x.id<>bid and x.status='seated')) then raise exception 'La mesa no está lista para recibir esta reserva.';end if;
 if next_status='no_show' and b.starts_at>now() then raise exception 'La reserva todavía no comienza.';end if;
 update propina_private.turnia_bookings set status=next_status,revision=revision+1,updated_at=now() where restaurant_id=rid and id=bid returning revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,from_status,to_status) values(rid,bid,auth.uid(),'status',b.status,next_status);
 return result;
end;
$fn$;
create function propina_private.turnia_booking_day(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare lo timestamptz;hi timestamptz;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-730 or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 lo:=d::timestamp at time zone 'America/Santiago';hi:=(d+1)::timestamp at time zone 'America/Santiago';
 return jsonb_build_object('date',d,'timezone','America/Santiago','public_enabled',false,
 'rooms',coalesce((select jsonb_agg(to_jsonb(r) order by name) from propina_private.turnia_booking_rooms r where restaurant_id=rid),'[]'::jsonb),
 'tables',coalesce((select jsonb_agg(to_jsonb(t) order by name) from propina_private.turnia_booking_tables t where restaurant_id=rid),'[]'::jsonb),
 'bookings',coalesce((select jsonb_agg(to_jsonb(b) - 'request_id' - 'created_by' order by starts_at,id) from propina_private.turnia_bookings b where restaurant_id=rid and starts_at<hi and ends_at>lo),'[]'::jsonb));
end;
$fn$;
revoke all on function propina_private.turnia_booking_room_save(uuid,uuid,text,boolean),propina_private.turnia_booking_table_save(uuid,uuid,uuid,text,integer,boolean),propina_private.turnia_booking_save(uuid,uuid,integer,uuid,jsonb),propina_private.turnia_booking_status(uuid,uuid,integer,text),propina_private.turnia_booking_day(uuid,date) from public,anon;
grant execute on function propina_private.turnia_booking_room_save(uuid,uuid,text,boolean),propina_private.turnia_booking_table_save(uuid,uuid,uuid,text,integer,boolean),propina_private.turnia_booking_save(uuid,uuid,integer,uuid,jsonb),propina_private.turnia_booking_status(uuid,uuid,integer,text),propina_private.turnia_booking_day(uuid,date) to authenticated;
create function public.turnia_booking_room_save(p_restaurant uuid,p_room uuid,p_name text,p_active boolean) returns uuid language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_room_save(p_restaurant,p_room,p_name,p_active) $fn$;
create function public.turnia_booking_table_save(p_restaurant uuid,p_table uuid,p_room uuid,p_name text,p_capacity integer,p_active boolean) returns uuid language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_table_save(p_restaurant,p_table,p_room,p_name,p_capacity,p_active) $fn$;
create function public.turnia_booking_save(p_restaurant uuid,p_id uuid,p_revision integer,p_request uuid,p_document jsonb) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_save(p_restaurant,p_id,p_revision,p_request,p_document) $fn$;
create function public.turnia_booking_status(p_restaurant uuid,p_id uuid,p_revision integer,p_status text) returns integer language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_status(p_restaurant,p_id,p_revision,p_status) $fn$;
create function public.turnia_booking_day(p_restaurant uuid,p_date date) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_day(p_restaurant,p_date) $fn$;
revoke all on function public.turnia_booking_room_save(uuid,uuid,text,boolean),public.turnia_booking_table_save(uuid,uuid,uuid,text,integer,boolean),public.turnia_booking_save(uuid,uuid,integer,uuid,jsonb),public.turnia_booking_status(uuid,uuid,integer,text),public.turnia_booking_day(uuid,date) from public,anon;
grant execute on function public.turnia_booking_room_save(uuid,uuid,text,boolean),public.turnia_booking_table_save(uuid,uuid,uuid,text,integer,boolean),public.turnia_booking_save(uuid,uuid,integer,uuid,jsonb),public.turnia_booking_status(uuid,uuid,integer,text),public.turnia_booking_day(uuid,date) to authenticated;

-- Phase 2: weekly service windows, date overrides and temporary table blocks.
alter table propina_private.turnia_booking_settings add column hours_enabled boolean not null default false;
create table propina_private.turnia_booking_hours (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 weekday integer not null check(weekday between 1 and 7),
 windows jsonb not null,
 primary key(restaurant_id,weekday)
);
create table propina_private.turnia_booking_special_days (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 service_date date not null,
 windows jsonb not null,
 primary key(restaurant_id,service_date)
);
create table propina_private.turnia_booking_blocks (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 table_id uuid,
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 reason text not null check(length(btrim(reason)) between 1 and 100),
 active boolean not null default true,
 created_by uuid not null references auth.users(id),
 foreign key(restaurant_id,table_id) references propina_private.turnia_booking_tables(restaurant_id,id) on delete restrict,
 check(ends_at>starts_at and ends_at<=starts_at+interval '7 days')
);
create index turnia_booking_blocks_lookup on propina_private.turnia_booking_blocks(restaurant_id,starts_at,ends_at) where active;
alter table propina_private.turnia_booking_hours enable row level security;
alter table propina_private.turnia_booking_special_days enable row level security;
alter table propina_private.turnia_booking_blocks enable row level security;
revoke all on propina_private.turnia_booking_hours,propina_private.turnia_booking_special_days,propina_private.turnia_booking_blocks from public,anon,authenticated;
-- Windows are [start,end) in local minutes since service-day midnight.
-- End may extend to 03:00 the following day. Empty array means closed.
create function propina_private.turnia_booking_windows_valid(w jsonb)
returns boolean language plpgsql immutable set search_path='' as $fn$
declare item jsonb; lo integer; hi integer; previous_end integer:=0;
begin
 if w is null or jsonb_typeof(w)<>'array' then return false;end if;
 if jsonb_array_length(w)>4 then return false;end if;
 for item in select value from jsonb_array_elements(w) loop
 if jsonb_typeof(item)<>'array' or jsonb_array_length(item)<>2 then return false;end if;
 if jsonb_typeof(item->0)<>'number' or jsonb_typeof(item->1)<>'number' or (item->>0)!~'^[0-9]{1,4}$' or (item->>1)!~'^[0-9]{1,4}$' then return false;end if;
 lo:=(item->>0)::integer;hi:=(item->>1)::integer;
 if lo<previous_end or lo<0 or lo>=1440 or hi>1620 or hi-lo<15 then return false;end if;
 previous_end:=hi;
 end loop;
 return true;
end;
$fn$;
alter table propina_private.turnia_booking_hours add constraint booking_hours_valid check(propina_private.turnia_booking_windows_valid(windows));
alter table propina_private.turnia_booking_special_days add constraint booking_special_windows_valid check(propina_private.turnia_booking_windows_valid(windows));
revoke all on function propina_private.turnia_booking_windows_valid(jsonb) from public,anon,authenticated;
create function propina_private.turnia_booking_service_windows(rid uuid,d date)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select coalesce((select windows from propina_private.turnia_booking_special_days where restaurant_id=rid and service_date=d),(select windows from propina_private.turnia_booking_hours where restaurant_id=rid and weekday=extract(isodow from d)),'[]'::jsonb)
$fn$;
create function propina_private.turnia_booking_in_hours(rid uuid,st timestamptz,en timestamptz)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from (values ((st at time zone 'America/Santiago')::date),((st at time zone 'America/Santiago')::date-1)) dates(d)
 cross join lateral jsonb_array_elements(propina_private.turnia_booking_service_windows(rid,d)) w
 where st>=((d::timestamp+(w->>0)::integer*interval '1 minute') at time zone 'America/Santiago')
 and en<=((d::timestamp+(w->>1)::integer*interval '1 minute') at time zone 'America/Santiago')
 and not exists(select 1 from propina_private.turnia_booking_special_days x where x.restaurant_id=rid and x.service_date=(st at time zone 'America/Santiago')::date and x.windows='[]'::jsonb))
$fn$;
create function propina_private.turnia_booking_is_blocked(rid uuid,tid uuid,st timestamptz,en timestamptz)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_booking_blocks b where b.restaurant_id=rid and b.active and (b.table_id is null or b.table_id=tid) and b.starts_at<en and st<b.ends_at)
$fn$;
revoke all on function propina_private.turnia_booking_service_windows(uuid,date),propina_private.turnia_booking_in_hours(uuid,timestamptz,timestamptz),propina_private.turnia_booking_is_blocked(uuid,uuid,timestamptz,timestamptz) from public,anon,authenticated;

create function propina_private.turnia_booking_hours_save(rid uuid,enabled boolean,week jsonb)
returns void language plpgsql security definer set search_path='' as $fn$
declare i integer;
begin
 perform propina_private.turnia_booking_lock(rid);
 if enabled is null or week is null or jsonb_typeof(week)<>'array' or jsonb_array_length(week)<>7 then raise exception 'Horario semanal inválido.';end if;
 for i in 1..7 loop
 if not propina_private.turnia_booking_windows_valid(week->(i-1)) then raise exception 'Horario semanal inválido.';end if;
 insert into propina_private.turnia_booking_hours(restaurant_id,weekday,windows) values(rid,i,week->(i-1)) on conflict(restaurant_id,weekday) do update set windows=excluded.windows;
 end loop;
 insert into propina_private.turnia_booking_settings(restaurant_id,hours_enabled) values(rid,enabled) on conflict(restaurant_id) do update set hours_enabled=excluded.hours_enabled;
 if enabled and exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.status in ('pending','confirmed','seated') and b.ends_at>now() and not propina_private.turnia_booking_in_hours(rid,b.starts_at,b.ends_at)) then raise exception 'Existen reservas activas fuera del nuevo horario.';end if;
end;
$fn$;
create function propina_private.turnia_booking_special_save(rid uuid,d date,w jsonb)
returns void language plpgsql security definer set search_path='' as $fn$
begin
 perform propina_private.turnia_booking_lock(rid);
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha especial inválida.';end if;
 if w is null then delete from propina_private.turnia_booking_special_days where restaurant_id=rid and service_date=d;
 else
 if not propina_private.turnia_booking_windows_valid(w) then raise exception 'Horario especial inválido.';end if;
 insert into propina_private.turnia_booking_special_days(restaurant_id,service_date,windows) values(rid,d,w) on conflict(restaurant_id,service_date) do update set windows=excluded.windows;
 end if;
 if coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) and exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.status in ('pending','confirmed','seated') and b.ends_at>now() and not propina_private.turnia_booking_in_hours(rid,b.starts_at,b.ends_at)) then raise exception 'Existen reservas activas fuera del nuevo horario.';end if;
end;
$fn$;
create function propina_private.turnia_booking_block_save(rid uuid,tid uuid,local_start timestamp,local_end timestamp,reason text)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare st timestamptz;en timestamptz;result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 st:=local_start at time zone 'America/Santiago';en:=local_end at time zone 'America/Santiago';
 if st is null or en is null or st<now()-interval '15 minutes' or st>now()+interval '365 days' or en<=st or en>st+interval '7 days' or (st at time zone 'America/Santiago') is distinct from local_start or (en at time zone 'America/Santiago') is distinct from local_end or reason is null or length(btrim(reason)) not between 1 and 100 then raise exception 'Bloqueo inválido.';end if;
 if tid is not null and not exists(select 1 from propina_private.turnia_booking_tables where restaurant_id=rid and id=tid) then raise exception 'Mesa no disponible.';end if;
 if exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and (tid is null or b.table_id=tid) and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes'))) then raise exception 'El bloqueo coincide con reservas activas.';end if;
 insert into propina_private.turnia_booking_blocks(restaurant_id,table_id,starts_at,ends_at,reason,created_by) values(rid,tid,st,en,btrim(reason),auth.uid()) returning id into result;
 return result;
end;
$fn$;
create function propina_private.turnia_booking_block_remove(rid uuid,bid uuid)
returns boolean language plpgsql security definer set search_path='' as $fn$
begin
 perform propina_private.turnia_booking_lock(rid);
 update propina_private.turnia_booking_blocks set active=false where restaurant_id=rid and id=bid and active;return found;
end;
$fn$;
create function propina_private.turnia_booking_schedule(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-730 or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 return jsonb_build_object('enabled',coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),
 'week',(select jsonb_agg(coalesce(h.windows,'[]'::jsonb) order by i) from generate_series(1,7) i left join propina_private.turnia_booking_hours h on h.restaurant_id=rid and h.weekday=i),
 'special',(select windows from propina_private.turnia_booking_special_days where restaurant_id=rid and service_date=d),
 'blocks',coalesce((select jsonb_agg(to_jsonb(b)-'created_by' order by starts_at) from propina_private.turnia_booking_blocks b where restaurant_id=rid and active and starts_at<((d+1)::timestamp at time zone 'America/Santiago') and ends_at>(d::timestamp at time zone 'America/Santiago')),'[]'::jsonb));
end;
$fn$;
create function propina_private.turnia_booking_availability(rid uuid,d date,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+365 or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta de disponibilidad inválida.';end if;
 if not coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) then return jsonb_build_object('configured',false,'slots','[]'::jsonb);end if;
 return jsonb_build_object('configured',true,'slots',coalesce((select jsonb_agg(jsonb_build_object('local_start',to_char(s.local_st,'YYYY-MM-DD"T"HH24:MI'),'tables',s.tables) order by s.local_st) from (
 select x.local_st,jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'room',r.name,'capacity',t.capacity) order by t.capacity,t.name,t.id) tables
 from (select d::timestamp+i*interval '15 minutes' local_st from generate_series(0,95) i) x
 cross join lateral (select x.local_st at time zone 'America/Santiago' st) z
 join propina_private.turnia_booking_tables t on t.restaurant_id=rid and t.active and t.capacity>=guests
 join propina_private.turnia_booking_rooms r on r.restaurant_id=rid and r.id=t.room_id and r.active
 where z.st>=now() and (z.st at time zone 'America/Santiago')=x.local_st
 and propina_private.turnia_booking_in_hours(rid,z.st,z.st+minutes*interval '1 minute')
 and not propina_private.turnia_booking_is_blocked(rid,t.id,z.st,z.st+minutes*interval '1 minute')
 and not exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.table_id=t.id and b.status in ('pending','confirmed','seated') and b.starts_at<z.st+minutes*interval '1 minute' and (z.st<b.ends_at or (b.status='seated' and z.st<=now()+interval '15 minutes')))
 group by x.local_st) s),'[]'::jsonb));
end;
$fn$;
create or replace function propina_private.turnia_booking_save(rid uuid,bid uuid,expected integer,req uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare t uuid; person text; contact text; memo text; guests integer; st timestamptz; en timestamptz; local_st timestamp; minutes integer; src text; state text; prior record; result record;
begin
 perform propina_private.turnia_booking_lock(rid);
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>6000 or expected is null or req is null then raise exception 'Reserva inválida.';end if;
 if bid is null then
 select id,revision into result from propina_private.turnia_bookings where restaurant_id=rid and request_id=req;
 if found then return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',true);end if;
 if expected<>0 then raise exception 'Versión inválida.';end if;
 else
 select * into prior from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected;
 if not found or prior.status not in ('pending','confirmed') then raise exception 'Reserva desactualizada o no editable.';end if;
 end if;
 t:=(doc->>'table_id')::uuid;person:=btrim(doc->>'guest_name');contact:=btrim(coalesce(doc->>'guest_contact',''));memo:=btrim(coalesce(doc->>'note',''));
 guests:=(doc->>'party_size')::integer;local_st:=(doc->>'local_start')::timestamp; minutes:=(doc->>'duration_minutes')::integer;
 st:=local_st at time zone 'America/Santiago';en:=st+minutes*interval '1 minute';
 if local_st is null or minutes is null or minutes not between 15 and 360 or (st at time zone 'America/Santiago') is distinct from local_st then raise exception 'Horario local inválido.';end if;
 src:=coalesce(doc->>'source','manual');state:=coalesce(doc->>'status','confirmed');
 if person is null or length(person) not between 1 and 100 or length(contact)>200 or length(memo)>300 or guests is null or guests not between 1 and 40 or st is null or en is null or st<now()-interval '15 minutes' or st>now()+interval '365 days' or en<st+interval '15 minutes' or en>st+interval '6 hours' or src not in ('manual','walk_in') or state not in ('pending','confirmed') then raise exception 'Revisa nombre, fecha, duración y cantidad de personas.';end if;
 if not exists(select 1 from propina_private.turnia_booking_tables a join propina_private.turnia_booking_rooms r on r.restaurant_id=a.restaurant_id and r.id=a.room_id where a.restaurant_id=rid and a.id=t and a.active and r.active and a.capacity>=guests) then raise exception 'Mesa no disponible o capacidad insuficiente.';end if;
 if exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.table_id=t and b.id is distinct from bid and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes'))) then raise exception 'La mesa ya tiene una reserva en ese horario.';end if;
 if coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) and not propina_private.turnia_booking_in_hours(rid,st,en) then raise exception 'Reserva fuera del horario de atención.';end if;
 if propina_private.turnia_booking_is_blocked(rid,t,st,en) then raise exception 'Mesa bloqueada en ese horario.';end if;
 if bid is null then
 insert into propina_private.turnia_bookings(restaurant_id,table_id,request_id,guest_name,guest_contact,party_size,starts_at,ends_at,status,source,note,created_by) values(rid,t,req,person,contact,guests,st,en,state,src,memo,auth.uid()) returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,to_status) values(rid,result.id,auth.uid(),'created',state);
 else
 update propina_private.turnia_bookings set table_id=t,guest_name=person,guest_contact=contact,party_size=guests,starts_at=st,ends_at=en,note=memo,revision=revision+1,updated_at=now() where restaurant_id=rid and id=bid returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,from_status,to_status) values(rid,bid,auth.uid(),'rescheduled',prior.status,prior.status);
 end if;
 return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',false);
end;
$fn$;
revoke all on function propina_private.turnia_booking_hours_save(uuid,boolean,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_hours_save(uuid,boolean,jsonb) to authenticated;
create function public.turnia_booking_hours_save(p_restaurant uuid,p_enabled boolean,p_week jsonb) returns void language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_hours_save(p_restaurant,p_enabled,p_week) $fn$;
revoke all on function public.turnia_booking_hours_save(uuid,boolean,jsonb) from public,anon;
grant execute on function public.turnia_booking_hours_save(uuid,boolean,jsonb) to authenticated;
revoke all on function propina_private.turnia_booking_special_save(uuid,date,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_special_save(uuid,date,jsonb) to authenticated;
create function public.turnia_booking_special_save(p_restaurant uuid,p_date date,p_windows jsonb) returns void language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_special_save(p_restaurant,p_date,p_windows) $fn$;
revoke all on function public.turnia_booking_special_save(uuid,date,jsonb) from public,anon;
grant execute on function public.turnia_booking_special_save(uuid,date,jsonb) to authenticated;
revoke all on function propina_private.turnia_booking_block_save(uuid,uuid,timestamp,timestamp,text) from public,anon;
grant execute on function propina_private.turnia_booking_block_save(uuid,uuid,timestamp,timestamp,text) to authenticated;
create function public.turnia_booking_block_save(p_restaurant uuid,p_table uuid,p_start timestamp,p_end timestamp,p_reason text) returns uuid language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_block_save(p_restaurant,p_table,p_start,p_end,p_reason) $fn$;
revoke all on function public.turnia_booking_block_save(uuid,uuid,timestamp,timestamp,text) from public,anon;
grant execute on function public.turnia_booking_block_save(uuid,uuid,timestamp,timestamp,text) to authenticated;
revoke all on function propina_private.turnia_booking_block_remove(uuid,uuid) from public,anon;
grant execute on function propina_private.turnia_booking_block_remove(uuid,uuid) to authenticated;
create function public.turnia_booking_block_remove(p_restaurant uuid,p_id uuid) returns boolean language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_block_remove(p_restaurant,p_id) $fn$;
revoke all on function public.turnia_booking_block_remove(uuid,uuid) from public,anon;
grant execute on function public.turnia_booking_block_remove(uuid,uuid) to authenticated;
revoke all on function propina_private.turnia_booking_schedule(uuid,date) from public,anon;
grant execute on function propina_private.turnia_booking_schedule(uuid,date) to authenticated;
create function public.turnia_booking_schedule(p_restaurant uuid,p_date date) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_schedule(p_restaurant,p_date) $fn$;
revoke all on function public.turnia_booking_schedule(uuid,date) from public,anon;
grant execute on function public.turnia_booking_schedule(uuid,date) to authenticated;
revoke all on function propina_private.turnia_booking_availability(uuid,date,integer,integer) from public,anon;
grant execute on function propina_private.turnia_booking_availability(uuid,date,integer,integer) to authenticated;
create function public.turnia_booking_availability(p_restaurant uuid,p_date date,p_guests integer,p_minutes integer) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_availability(p_restaurant,p_date,p_guests,p_minutes) $fn$;
revoke all on function public.turnia_booking_availability(uuid,date,integer,integer) from public,anon;
grant execute on function public.turnia_booking_availability(uuid,date,integer,integer) to authenticated;

-- Phase 3: multiple explicitly selected physical tables per booking.
create table propina_private.turnia_booking_assignments (
 restaurant_id uuid not null, booking_id uuid not null, table_id uuid not null,
 primary key(restaurant_id,booking_id,table_id),
 foreign key(restaurant_id,booking_id) references propina_private.turnia_bookings(restaurant_id,id) on delete restrict,
 foreign key(restaurant_id,table_id) references propina_private.turnia_booking_tables(restaurant_id,id) on delete restrict
);
insert into propina_private.turnia_booking_assignments(restaurant_id,booking_id,table_id)
select restaurant_id,id,table_id from propina_private.turnia_bookings;
create index turnia_booking_assignment_table on propina_private.turnia_booking_assignments(restaurant_id,table_id,booking_id);
alter table propina_private.turnia_booking_assignments enable row level security;
revoke all on propina_private.turnia_booking_assignments from public,anon,authenticated;
create or replace function propina_private.turnia_booking_save(rid uuid,bid uuid,expected integer,req uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare t uuid; tids uuid[]; seat_count bigint; found_count bigint; room_count bigint; person text; contact text; memo text; guests integer; st timestamptz; en timestamptz; local_st timestamp; minutes integer; src text; state text; prior record; result record;
begin
 perform propina_private.turnia_booking_lock(rid);
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>6000 or expected is null or req is null then raise exception 'Reserva inválida.';end if;
 if bid is null then
 select id,revision into result from propina_private.turnia_bookings where restaurant_id=rid and request_id=req;
 if found then return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',true);end if;
 if expected<>0 then raise exception 'Versión inválida.';end if;
 else
 select * into prior from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected;
 if not found or prior.status not in ('pending','confirmed') then raise exception 'Reserva desactualizada o no editable.';end if;
 end if;
 if doc ? 'table_ids' then
 if jsonb_typeof(doc->'table_ids') is distinct from 'array' or jsonb_array_length(doc->'table_ids') not between 1 and 4 then raise exception 'Selecciona entre una y cuatro mesas.';end if;
 select array_agg(distinct value::uuid order by value::uuid) into tids from jsonb_array_elements_text(doc->'table_ids');
 if cardinality(tids)<>jsonb_array_length(doc->'table_ids') or array_position(tids,null::uuid) is not null then raise exception 'Mesas duplicadas o inválidas.';end if;
 else tids:=array[(doc->>'table_id')::uuid];end if;
 t:=tids[1];person:=btrim(doc->>'guest_name');contact:=btrim(coalesce(doc->>'guest_contact',''));memo:=btrim(coalesce(doc->>'note',''));
 guests:=(doc->>'party_size')::integer;local_st:=(doc->>'local_start')::timestamp; minutes:=(doc->>'duration_minutes')::integer;
 st:=local_st at time zone 'America/Santiago';en:=st+minutes*interval '1 minute';
 if local_st is null or minutes is null or minutes not between 15 and 360 or (st at time zone 'America/Santiago') is distinct from local_st then raise exception 'Horario local inválido.';end if;
 src:=coalesce(doc->>'source','manual');state:=coalesce(doc->>'status','confirmed');
 if person is null or length(person) not between 1 and 100 or length(contact)>200 or length(memo)>300 or guests is null or guests not between 1 and 40 or st is null or en is null or st<now()-interval '15 minutes' or st>now()+interval '365 days' or en<st+interval '15 minutes' or en>st+interval '6 hours' or src not in ('manual','walk_in') or state not in ('pending','confirmed') then raise exception 'Revisa nombre, fecha, duración y cantidad de personas.';end if;
 select count(*),coalesce(sum(a.capacity),0),count(distinct a.room_id) into found_count,seat_count,room_count from propina_private.turnia_booking_tables a join propina_private.turnia_booking_rooms r on r.restaurant_id=a.restaurant_id and r.id=a.room_id where a.restaurant_id=rid and a.id=any(tids) and a.active and r.active;
 if found_count<>cardinality(tids) or seat_count<guests or room_count<>1 then raise exception 'Mesa no disponible o capacidad insuficiente; las mesas deben estar en un mismo salón.';end if;
 if exists(select 1 from propina_private.turnia_bookings b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.restaurant_id=rid and a.table_id=any(tids) and b.id is distinct from bid and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes'))) then raise exception 'La mesa ya tiene una reserva en ese horario.';end if;
 if coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) and not propina_private.turnia_booking_in_hours(rid,st,en) then raise exception 'Reserva fuera del horario de atención.';end if;
 if exists(select 1 from unnest(tids) u(tid) where propina_private.turnia_booking_is_blocked(rid,u.tid,st,en)) then raise exception 'Mesa bloqueada en ese horario.';end if;
 if bid is null then
 insert into propina_private.turnia_bookings(restaurant_id,table_id,request_id,guest_name,guest_contact,party_size,starts_at,ends_at,status,source,note,created_by) values(rid,t,req,person,contact,guests,st,en,state,src,memo,auth.uid()) returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,to_status) values(rid,result.id,auth.uid(),'created',state);
 else
 update propina_private.turnia_bookings set table_id=t,guest_name=person,guest_contact=contact,party_size=guests,starts_at=st,ends_at=en,note=memo,revision=revision+1,updated_at=now() where restaurant_id=rid and id=bid returning id,revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,from_status,to_status) values(rid,bid,auth.uid(),'rescheduled',prior.status,prior.status);
 end if;
 delete from propina_private.turnia_booking_assignments where restaurant_id=rid and booking_id=result.id;
 insert into propina_private.turnia_booking_assignments(restaurant_id,booking_id,table_id) select rid,result.id,u from unnest(tids) u;
 return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',false);
end;
$fn$;
create or replace function propina_private.turnia_booking_room_save(rid uuid,room uuid,label text,on_state boolean)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if label is null or length(btrim(label)) not between 1 and 80 or on_state is null then raise exception 'Salón inválido.';end if;
 if room is null then insert into propina_private.turnia_booking_rooms(restaurant_id,name,active) values(rid,btrim(label),on_state) returning id into result;
 else
 if not on_state and exists(select 1 from propina_private.turnia_booking_tables t join propina_private.turnia_booking_assignments a on a.restaurant_id=t.restaurant_id and a.table_id=t.id join propina_private.turnia_bookings b on b.restaurant_id=a.restaurant_id and b.id=a.booking_id where t.restaurant_id=rid and t.room_id=room and b.status in ('pending','confirmed','seated') and (b.ends_at>now() or b.status='seated')) then raise exception 'Hay reservas activas en este salón.';end if;
 update propina_private.turnia_booking_rooms set name=btrim(label),active=on_state where restaurant_id=rid and id=room returning id into result;
 end if;
 if result is null then raise exception 'Salón no disponible.';end if;return result;
end;
$fn$;
create or replace function propina_private.turnia_booking_table_save(rid uuid,tid uuid,room uuid,label text,seats integer,on_state boolean)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if label is null or length(btrim(label)) not between 1 and 40 or seats is null or seats not between 1 and 40 or on_state is null then raise exception 'Mesa inválida.';end if;
 if not exists(select 1 from propina_private.turnia_booking_rooms where restaurant_id=rid and id=room and active) then raise exception 'Salón no disponible.';end if;
 if tid is null then insert into propina_private.turnia_booking_tables(restaurant_id,room_id,name,capacity,active) values(rid,room,btrim(label),seats,on_state) returning id into result;
 else
 if exists(select 1 from propina_private.turnia_bookings b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.restaurant_id=rid and a.table_id=tid and b.status in ('pending','confirmed','seated') and (b.ends_at>now() or b.status='seated') and (not on_state or (select capacity from propina_private.turnia_booking_tables where restaurant_id=rid and id=tid)>seats or (select room_id from propina_private.turnia_booking_tables where restaurant_id=rid and id=tid)<>room)) then raise exception 'La mesa tiene reservas activas incompatibles.';end if;
 update propina_private.turnia_booking_tables set room_id=room,name=btrim(label),capacity=seats,active=on_state where restaurant_id=rid and id=tid returning id into result;
 end if;
 if result is null then raise exception 'Mesa no disponible.';end if;return result;
end;
$fn$;
create or replace function propina_private.turnia_booking_status(rid uuid,bid uuid,expected integer,next_status text)
returns integer language plpgsql security definer set search_path='' as $fn$
declare b record; result integer;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into b from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected;
 if not found then raise exception 'Reserva desactualizada.';end if;
 if not coalesce((b.status='pending' and next_status in ('confirmed','cancelled')) or (b.status='confirmed' and next_status in ('seated','cancelled','no_show')) or (b.status='seated' and next_status='completed'),false) then raise exception 'Cambio de estado inválido.';end if;
 if next_status='seated' and (b.starts_at>now()+interval '15 minutes' or b.ends_at<=now() or exists(select 1 from propina_private.turnia_booking_assignments a join propina_private.turnia_booking_assignments ax on ax.restaurant_id=a.restaurant_id and ax.table_id=a.table_id join propina_private.turnia_bookings x on x.restaurant_id=ax.restaurant_id and x.id=ax.booking_id where a.restaurant_id=rid and a.booking_id=bid and x.id<>bid and x.status='seated')) then raise exception 'La mesa no está lista para recibir esta reserva.';end if;
 if next_status='no_show' and b.starts_at>now() then raise exception 'La reserva todavía no comienza.';end if;
 update propina_private.turnia_bookings set status=next_status,revision=revision+1,updated_at=now() where restaurant_id=rid and id=bid returning revision into result;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,action,from_status,to_status) values(rid,bid,auth.uid(),'status',b.status,next_status);
 return result;
end;
$fn$;
create or replace function propina_private.turnia_booking_day(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare lo timestamptz;hi timestamptz;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-730 or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 lo:=d::timestamp at time zone 'America/Santiago';hi:=(d+1)::timestamp at time zone 'America/Santiago';
 return jsonb_build_object('date',d,'timezone','America/Santiago','public_enabled',false,
 'rooms',coalesce((select jsonb_agg(to_jsonb(r) order by name) from propina_private.turnia_booking_rooms r where restaurant_id=rid),'[]'::jsonb),
 'tables',coalesce((select jsonb_agg(to_jsonb(t) order by name) from propina_private.turnia_booking_tables t where restaurant_id=rid),'[]'::jsonb),
 'bookings',coalesce((select jsonb_agg((to_jsonb(b) - 'request_id' - 'created_by') || jsonb_build_object('table_ids',(select jsonb_agg(a.table_id order by a.table_id) from propina_private.turnia_booking_assignments a where a.restaurant_id=b.restaurant_id and a.booking_id=b.id)) order by starts_at,id) from propina_private.turnia_bookings b where restaurant_id=rid and starts_at<hi and ends_at>lo),'[]'::jsonb));
end;
$fn$;
create or replace function propina_private.turnia_booking_block_save(rid uuid,tid uuid,local_start timestamp,local_end timestamp,reason text)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare st timestamptz;en timestamptz;result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 st:=local_start at time zone 'America/Santiago';en:=local_end at time zone 'America/Santiago';
 if st is null or en is null or st<now()-interval '15 minutes' or st>now()+interval '365 days' or en<=st or en>st+interval '7 days' or (st at time zone 'America/Santiago') is distinct from local_start or (en at time zone 'America/Santiago') is distinct from local_end or reason is null or length(btrim(reason)) not between 1 and 100 then raise exception 'Bloqueo inválido.';end if;
 if tid is not null and not exists(select 1 from propina_private.turnia_booking_tables where restaurant_id=rid and id=tid) then raise exception 'Mesa no disponible.';end if;
 if exists(select 1 from propina_private.turnia_bookings b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.restaurant_id=rid and (tid is null or a.table_id=tid) and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes'))) then raise exception 'El bloqueo coincide con reservas activas.';end if;
 insert into propina_private.turnia_booking_blocks(restaurant_id,table_id,starts_at,ends_at,reason,created_by) values(rid,tid,st,en,btrim(reason),auth.uid()) returning id into result;
 return result;
end;
$fn$;
create or replace function propina_private.turnia_booking_availability(rid uuid,d date,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+365 or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta de disponibilidad inválida.';end if;
 if not coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) then return jsonb_build_object('configured',false,'slots','[]'::jsonb);end if;
 return jsonb_build_object('configured',true,'slots',coalesce((select jsonb_agg(jsonb_build_object('local_start',to_char(s.local_st,'YYYY-MM-DD"T"HH24:MI'),'tables',s.tables) order by s.local_st) from (
 select x.local_st,jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'room',r.name,'capacity',t.capacity) order by t.capacity,t.name,t.id) tables
 from (select d::timestamp+i*interval '15 minutes' local_st from generate_series(0,95) i) x
 cross join lateral (select x.local_st at time zone 'America/Santiago' st) z
 join propina_private.turnia_booking_tables t on t.restaurant_id=rid and t.active and t.capacity>=guests
 join propina_private.turnia_booking_rooms r on r.restaurant_id=rid and r.id=t.room_id and r.active
 where z.st>=now() and (z.st at time zone 'America/Santiago')=x.local_st
 and propina_private.turnia_booking_in_hours(rid,z.st,z.st+minutes*interval '1 minute')
 and not propina_private.turnia_booking_is_blocked(rid,t.id,z.st,z.st+minutes*interval '1 minute')
 and not exists(select 1 from propina_private.turnia_bookings b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.restaurant_id=rid and a.table_id=t.id and b.status in ('pending','confirmed','seated') and b.starts_at<z.st+minutes*interval '1 minute' and (z.st<b.ends_at or (b.status='seated' and z.st<=now()+interval '15 minutes')))
 group by x.local_st) s),'[]'::jsonb));
end;
$fn$;
create function propina_private.turnia_booking_calendar(rid uuid,d date,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or days is null or days not between 1 and 31 or d<(now() at time zone 'America/Santiago')::date-730 or d+days-1>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Periodo inválido.';end if;
 return (select jsonb_agg(jsonb_build_object('date',x.d,'total',x.total,'guests',x.guests,'confirmed',x.confirmed,'pending',x.pending,'seated',x.seated,'completed',x.completed,'cancelled',x.cancelled,'no_show',x.no_show) order by x.d) from (
 select d+i d,count(b.id) total,coalesce(sum(b.party_size) filter(where b.status not in ('cancelled','no_show')),0) guests,count(b.id) filter(where b.status='confirmed') confirmed,count(b.id) filter(where b.status='pending') pending,count(b.id) filter(where b.status='seated') seated,count(b.id) filter(where b.status='completed') completed,count(b.id) filter(where b.status='cancelled') cancelled,count(b.id) filter(where b.status='no_show') no_show
 from generate_series(0,days-1) i left join propina_private.turnia_bookings b on b.restaurant_id=rid and b.starts_at>=((d+i)::timestamp at time zone 'America/Santiago') and b.starts_at<((d+i+1)::timestamp at time zone 'America/Santiago') group by i) x);
end;
$fn$;
revoke all on function propina_private.turnia_booking_calendar(uuid,date,integer) from public,anon;
grant execute on function propina_private.turnia_booking_calendar(uuid,date,integer) to authenticated;
create function public.turnia_booking_calendar(p_restaurant uuid,p_start date,p_days integer) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_calendar(p_restaurant,p_start,p_days) $fn$;
revoke all on function public.turnia_booking_calendar(uuid,date,integer) from public,anon;
grant execute on function public.turnia_booking_calendar(uuid,date,integer) to authenticated;

-- Phase 4: public request intake (NOT an instant confirmed booking).
-- Technical activation remains disabled; do not enable until consent/privacy and
-- confirmation delivery have been audited. No anonymous access to guest records.
alter table propina_private.turnia_booking_settings
 add column request_code uuid not null default gen_random_uuid() unique,
 add column requests_enabled boolean not null default false,
 add column privacy_url text,
 add column captcha_site_key text,
 add column advance_days integer not null default 30 check(advance_days between 1 and 60),
 add constraint turnia_booking_request_gate check(not requests_enabled or (hours_enabled and privacy_url is not null and privacy_url ~ '^https://[^[:space:]]+$' and captcha_site_key is not null and length(captcha_site_key) between 1 and 100));
create table propina_private.turnia_booking_requests (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 request_id uuid not null,
 guest_name text not null check(length(btrim(guest_name)) between 1 and 100),
 email text not null check(length(email) between 3 and 254 and email=lower(btrim(email))),
 party_size integer not null check(party_size between 1 and 40),
 local_start timestamp not null,
 duration_minutes integer not null check(duration_minutes between 15 and 360),
 status text not null default 'pending' check(status in ('pending','accepted','declined','expired')),
 received_at timestamptz not null default now(),
 expires_at timestamptz not null,
 booking_id uuid,
 reviewed_at timestamptz,
 reviewed_by uuid references auth.users(id),
 unique(restaurant_id,request_id),
 foreign key(restaurant_id,booking_id) references propina_private.turnia_bookings(restaurant_id,id) on delete restrict,
 check((status='accepted')=(booking_id is not null))
);
create index turnia_booking_request_queue on propina_private.turnia_booking_requests(restaurant_id,status,received_at);
create index turnia_booking_request_email on propina_private.turnia_booking_requests(restaurant_id,email,received_at);
alter table propina_private.turnia_booking_requests enable row level security;
revoke all on propina_private.turnia_booking_requests from public,anon,authenticated;
create schema if not exists turnia_reservations_public;
revoke all on schema turnia_reservations_public from public,anon,authenticated;
grant usage on schema turnia_reservations_public to service_role;
create function propina_private.turnia_booking_slots_internal(rid uuid,d date,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+365 or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta de disponibilidad inválida.';end if;
 if not coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) then return jsonb_build_object('configured',false,'slots','[]'::jsonb);end if;
 return jsonb_build_object('configured',true,'slots',coalesce((select jsonb_agg(jsonb_build_object('local_start',to_char(s.local_st,'YYYY-MM-DD"T"HH24:MI'),'tables',s.tables) order by s.local_st) from (
 select x.local_st,jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'room',r.name,'capacity',t.capacity) order by t.capacity,t.name,t.id) tables
 from (select d::timestamp+i*interval '15 minutes' local_st from generate_series(0,95) i) x
 cross join lateral (select x.local_st at time zone 'America/Santiago' st) z
 join propina_private.turnia_booking_tables t on t.restaurant_id=rid and t.active and t.capacity>=guests
 join propina_private.turnia_booking_rooms r on r.restaurant_id=rid and r.id=t.room_id and r.active
 where z.st>=now() and (z.st at time zone 'America/Santiago')=x.local_st
 and propina_private.turnia_booking_in_hours(rid,z.st,z.st+minutes*interval '1 minute')
 and not propina_private.turnia_booking_is_blocked(rid,t.id,z.st,z.st+minutes*interval '1 minute')
 and not exists(select 1 from propina_private.turnia_bookings b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.restaurant_id=rid and a.table_id=t.id and b.status in ('pending','confirmed','seated') and b.starts_at<z.st+minutes*interval '1 minute' and (z.st<b.ends_at or (b.status='seated' and z.st<=now()+interval '15 minutes')))
 group by x.local_st) s),'[]'::jsonb));
end;
$fn$;
revoke all on function propina_private.turnia_booking_slots_internal(uuid,date,integer,integer) from public,anon,authenticated;
create or replace function propina_private.turnia_booking_availability(rid uuid,d date,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return propina_private.turnia_booking_slots_internal(rid,d,guests,minutes);
end;
$fn$;
create function turnia_reservations_public.config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select jsonb_build_object('name',r.name,'privacy_url',s.privacy_url,'captcha_site_key',s.captcha_site_key,'duration_minutes',s.duration_minutes,'advance_days',s.advance_days)
 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 where s.request_code=code and s.requests_enabled and s.hours_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
$fn$;
create function turnia_reservations_public.slots(code uuid,d date,guests integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare cfg jsonb; rid uuid; raw jsonb;
begin
 cfg:=turnia_reservations_public.config(code);
 if cfg is null then return null;end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date or d>(now() at time zone 'America/Santiago')::date+(cfg->>'advance_days')::integer or guests is null or guests not between 1 and 40 then return null;end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 raw:=propina_private.turnia_booking_slots_internal(rid,d,guests,(cfg->>'duration_minutes')::integer);
 return jsonb_build_object('slots',coalesce((select jsonb_agg(x->>'local_start' order by x->>'local_start') from jsonb_array_elements(raw->'slots') x),'[]'::jsonb),'duration_minutes',cfg->'duration_minutes');
end;
$fn$;
create function turnia_reservations_public.request(code uuid,req uuid,person text,email_input text,guests integer,local_st timestamp)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare cfg jsonb; rid uuid; normalized text:=lower(btrim(email_input)); st timestamptz; available jsonb; n integer;
begin
 cfg:=turnia_reservations_public.config(code);
 if cfg is null or req is null or person is null or length(btrim(person)) not between 1 and 100 or normalized is null or length(normalized) not between 3 and 254 or normalized !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or guests is null or guests not between 1 and 40 or local_st is null then return false;end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 cfg:=turnia_reservations_public.config(code);if cfg is null then return false;end if;
 if exists(select 1 from propina_private.turnia_booking_requests where restaurant_id=rid and request_id=req) then return true;end if;
 st:=local_st at time zone 'America/Santiago';
 if st<now()+interval '30 minutes' or (st at time zone 'America/Santiago') is distinct from local_st then return false;end if;
 if (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and received_at>now()-interval '10 minutes')>=20 or (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and email=normalized and received_at>now()-interval '24 hours')>=3 then return false;end if;
 available:=turnia_reservations_public.slots(code,local_st::date,guests);
 if available is null or not exists(select 1 from jsonb_array_elements_text(available->'slots') x where x=to_char(local_st,'YYYY-MM-DD"T"HH24:MI')) then return false;end if;
 insert into propina_private.turnia_booking_requests(restaurant_id,request_id,guest_name,email,party_size,local_start,duration_minutes,expires_at) values(rid,req,btrim(person),normalized,guests,local_st,(cfg->>'duration_minutes')::integer,least(st,now()+interval '24 hours'));
 return true;
end;
$fn$;
revoke all on function turnia_reservations_public.config(uuid),turnia_reservations_public.slots(uuid,date,integer),turnia_reservations_public.request(uuid,uuid,text,text,integer,timestamp) from public,anon,authenticated;
grant execute on function turnia_reservations_public.config(uuid),turnia_reservations_public.slots(uuid,date,integer),turnia_reservations_public.request(uuid,uuid,text,text,integer,timestamp) to service_role;
create function public.turnia_booking_guest_config(p_code uuid) returns jsonb language sql stable security invoker set search_path='' as $fn$ select turnia_reservations_public.config(p_code) $fn$;
create function public.turnia_booking_guest_slots(p_code uuid,p_date date,p_guests integer) returns jsonb language sql stable security invoker set search_path='' as $fn$ select turnia_reservations_public.slots(p_code,p_date,p_guests) $fn$;
create function public.turnia_booking_guest_request(p_code uuid,p_request uuid,p_name text,p_email text,p_guests integer,p_start timestamp) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.request(p_code,p_request,p_name,p_email,p_guests,p_start) $fn$;
revoke all on function public.turnia_booking_guest_config(uuid),public.turnia_booking_guest_slots(uuid,date,integer),public.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp) from public,anon,authenticated;
grant execute on function public.turnia_booking_guest_config(uuid),public.turnia_booking_guest_slots(uuid,date,integer),public.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp) to service_role;
create function propina_private.turnia_booking_request_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and requests_enabled),'requests',coalesce((select jsonb_agg(to_jsonb(q)-'request_id'-'reviewed_by' order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$fn$;
create function propina_private.turnia_booking_request_review(rid uuid,qid uuid,accept boolean,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare q record; saved jsonb;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into q from propina_private.turnia_booking_requests where restaurant_id=rid and id=qid and status='pending' for update;
 if not found or q.expires_at<=now() or accept is null then raise exception 'Solicitud no disponible.';end if;
 if not accept then update propina_private.turnia_booking_requests set status='declined',reviewed_at=now(),reviewed_by=auth.uid() where id=qid;return jsonb_build_object('status','declined');end if;
 saved:=propina_private.turnia_booking_save(rid,null,0,q.id,jsonb_build_object('table_ids',tids,'guest_name',q.guest_name,'guest_contact',q.email,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes,'source','manual','status','confirmed','note','Solicitud web aceptada'));
 update propina_private.turnia_booking_requests set status='accepted',booking_id=(saved->>'id')::uuid,reviewed_at=now(),reviewed_by=auth.uid() where id=qid;
 return jsonb_build_object('status','accepted','booking_id',saved->>'id');
end;
$fn$;
revoke all on function propina_private.turnia_booking_request_list(uuid),propina_private.turnia_booking_request_review(uuid,uuid,boolean,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_request_list(uuid),propina_private.turnia_booking_request_review(uuid,uuid,boolean,jsonb) to authenticated;
create function public.turnia_booking_request_list(p_restaurant uuid) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_request_list(p_restaurant) $fn$;
create function public.turnia_booking_request_review(p_restaurant uuid,p_id uuid,p_accept boolean,p_tables jsonb) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_request_review(p_restaurant,p_id,p_accept,p_tables) $fn$;
revoke all on function public.turnia_booking_request_list(uuid),public.turnia_booking_request_review(uuid,uuid,boolean,jsonb) from public,anon;
grant execute on function public.turnia_booking_request_list(uuid),public.turnia_booking_request_review(uuid,uuid,boolean,jsonb) to authenticated;

-- Phase 5: internal waitlist, atomic conversion and non-causal operational metrics.
create table propina_private.turnia_booking_waitlist (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 request_id uuid not null,
 guest_name text not null check(length(btrim(guest_name)) between 1 and 100),
 guest_contact text not null default '' check(length(guest_contact)<=200),
 party_size integer not null check(party_size between 1 and 40),
 earliest_local timestamp not null,
 latest_local timestamp not null,
 duration_minutes integer not null check(duration_minutes between 15 and 360),
 status text not null default 'waiting' check(status in ('waiting','contacted','booked','left')),
 booking_id uuid,
 revision integer not null default 1,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 created_by uuid not null references auth.users(id),
 updated_by uuid not null references auth.users(id),
 unique(restaurant_id,request_id),
 foreign key(restaurant_id,booking_id) references propina_private.turnia_bookings(restaurant_id,id) on delete restrict,
 check(latest_local>=earliest_local and latest_local<=earliest_local+interval '6 hours'),
 check((status='booked')=(booking_id is not null))
);
create index turnia_booking_waitlist_open on propina_private.turnia_booking_waitlist(restaurant_id,earliest_local,created_at) where status in ('waiting','contacted');
alter table propina_private.turnia_booking_waitlist enable row level security;
revoke all on propina_private.turnia_booking_waitlist from public,anon,authenticated;
create function propina_private.turnia_booking_waitlist_add(rid uuid,req uuid,doc jsonb)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare person text:=btrim(doc->>'guest_name');contact text:=btrim(coalesce(doc->>'guest_contact',''));guests integer:=(doc->>'party_size')::integer;lo timestamp:=(doc->>'earliest_local')::timestamp;hi timestamp:=(doc->>'latest_local')::timestamp;minutes integer:=(doc->>'duration_minutes')::integer;result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if req is null or doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>4000 then raise exception 'Solicitud inválida.';end if;
 select id into result from propina_private.turnia_booking_waitlist where restaurant_id=rid and request_id=req;
 if found then return result;end if;
 if person is null or length(person) not between 1 and 100 or length(contact)>200 or guests is null or guests not between 1 and 40 or lo is null or hi is null or hi<lo or hi>lo+interval '6 hours' or lo<(now() at time zone 'America/Santiago')-interval '15 minutes' or lo>(now() at time zone 'America/Santiago')+interval '60 days' or minutes is null or minutes not between 15 and 360 then raise exception 'Revisa los datos de la lista de espera.';end if;
 insert into propina_private.turnia_booking_waitlist(restaurant_id,request_id,guest_name,guest_contact,party_size,earliest_local,latest_local,duration_minutes,created_by,updated_by) values(rid,req,person,contact,guests,lo,hi,minutes,auth.uid(),auth.uid()) returning id into result;
 return result;
end;
$fn$;
create function propina_private.turnia_booking_waitlist_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return coalesce((select jsonb_agg(to_jsonb(q)-'request_id'-'created_by'-'updated_by' order by earliest_local,created_at) from (select * from propina_private.turnia_booking_waitlist where restaurant_id=rid and status in ('waiting','contacted') and latest_local>=(now() at time zone 'America/Santiago')-interval '15 minutes' order by earliest_local,created_at limit 100) q),'[]'::jsonb);
end;
$fn$;
create function propina_private.turnia_booking_waitlist_action(rid uuid,wid uuid,expected integer,action text,local_st timestamp,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare w record;saved jsonb;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into w from propina_private.turnia_booking_waitlist where restaurant_id=rid and id=wid and revision=expected and status in ('waiting','contacted');
 if not found then raise exception 'Lista de espera desactualizada.';end if;
 if action in ('contacted','left') then
 update propina_private.turnia_booking_waitlist set status=action,revision=revision+1,updated_at=now(),updated_by=auth.uid() where id=wid;
 return jsonb_build_object('status',action);
 end if;
 if action is distinct from 'book' or local_st is null or local_st<w.earliest_local or local_st>w.latest_local then raise exception 'Horario fuera de la solicitud.';end if;
 saved:=propina_private.turnia_booking_save(rid,null,0,w.id,jsonb_build_object('table_ids',tids,'guest_name',w.guest_name,'guest_contact',w.guest_contact,'party_size',w.party_size,'local_start',local_st,'duration_minutes',w.duration_minutes,'source','manual','status','confirmed','note','Desde lista de espera'));
 update propina_private.turnia_booking_waitlist set status='booked',booking_id=(saved->>'id')::uuid,revision=revision+1,updated_at=now(),updated_by=auth.uid() where id=wid;
 return jsonb_build_object('status','booked','booking_id',saved->>'id');
end;
$fn$;
create function propina_private.turnia_booking_metrics(rid uuid,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare lo timestamptz;hi timestamptz;today date:=(now() at time zone 'America/Santiago')::date;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if days is null or days not in (7,30,90) then raise exception 'Periodo inválido.';end if;
 lo:=(today-days+1)::timestamp at time zone 'America/Santiago';hi:=least(now(),(today+1)::timestamp at time zone 'America/Santiago');
 return (with b as (select * from propina_private.turnia_bookings where restaurant_id=rid and starts_at>=lo and starts_at<hi),
 q as (select * from propina_private.turnia_booking_requests where restaurant_id=rid and received_at>=lo and received_at<hi),
 w as (select * from propina_private.turnia_booking_waitlist where restaurant_id=rid and created_at>=lo and created_at<hi)
 select jsonb_build_object('bookings',(select count(*) from b),'arrived',(select count(*) from b where status in ('seated','completed')),'no_show',(select count(*) from b where status='no_show'),'cancelled',(select count(*) from b where status='cancelled'),'unresolved',(select count(*) from b where status in ('pending','confirmed')),'arrived_guests',(select coalesce(sum(party_size),0) from b where status in ('seated','completed')),'scheduled_table_minutes',(select coalesce(sum(extract(epoch from (b.ends_at-b.starts_at))/60),0)::bigint from b join propina_private.turnia_booking_assignments a on a.restaurant_id=b.restaurant_id and a.booking_id=b.id where b.status not in ('cancelled','no_show')),'web_received',(select count(*) from q),'web_accepted',(select count(*) from q where status='accepted'),'waitlist_received',(select count(*) from w),'waitlist_booked',(select count(*) from w where status='booked'),'real_occupancy_available',false));
end;
$fn$;
revoke all on function propina_private.turnia_booking_waitlist_add(uuid,uuid,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_waitlist_add(uuid,uuid,jsonb) to authenticated;
create function public.turnia_booking_waitlist_add(p_restaurant uuid,p_request uuid,p_document jsonb) returns uuid language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_waitlist_add(p_restaurant,p_request,p_document) $fn$;
revoke all on function public.turnia_booking_waitlist_add(uuid,uuid,jsonb) from public,anon;
grant execute on function public.turnia_booking_waitlist_add(uuid,uuid,jsonb) to authenticated;
revoke all on function propina_private.turnia_booking_waitlist_list(uuid) from public,anon;
grant execute on function propina_private.turnia_booking_waitlist_list(uuid) to authenticated;
create function public.turnia_booking_waitlist_list(p_restaurant uuid) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_waitlist_list(p_restaurant) $fn$;
revoke all on function public.turnia_booking_waitlist_list(uuid) from public,anon;
grant execute on function public.turnia_booking_waitlist_list(uuid) to authenticated;
revoke all on function propina_private.turnia_booking_waitlist_action(uuid,uuid,integer,text,timestamp,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_waitlist_action(uuid,uuid,integer,text,timestamp,jsonb) to authenticated;
create function public.turnia_booking_waitlist_action(p_restaurant uuid,p_id uuid,p_revision integer,p_action text,p_start timestamp,p_tables jsonb) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_waitlist_action(p_restaurant,p_id,p_revision,p_action,p_start,p_tables) $fn$;
revoke all on function public.turnia_booking_waitlist_action(uuid,uuid,integer,text,timestamp,jsonb) from public,anon;
grant execute on function public.turnia_booking_waitlist_action(uuid,uuid,integer,text,timestamp,jsonb) to authenticated;
revoke all on function propina_private.turnia_booking_metrics(uuid,integer) from public,anon;
grant execute on function propina_private.turnia_booking_metrics(uuid,integer) to authenticated;
create function public.turnia_booking_metrics(p_restaurant uuid,p_days integer) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_metrics(p_restaurant,p_days) $fn$;
revoke all on function public.turnia_booking_metrics(uuid,integer) from public,anon;
grant execute on function public.turnia_booking_metrics(uuid,integer) to authenticated;

-- Phase 6: verified guest email and transaction-only notifications.
alter table propina_private.turnia_booking_requests add column email_verified_at timestamptz;
alter table propina_private.turnia_booking_requests add column privacy_url_snapshot text;
alter table propina_private.turnia_booking_requests add constraint turnia_booking_requests_identity unique(restaurant_id,id);
alter table propina_private.turnia_booking_settings add column transactional_mail_enabled boolean not null default false;
alter table propina_private.turnia_booking_settings add constraint turnia_booking_mail_gate check(not requests_enabled or transactional_mail_enabled);
create table propina_private.turnia_booking_mail_queue (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 request_id uuid not null,
 kind text not null check(kind in ('verify','accepted','declined','reminder')),
 due_at timestamptz not null,
 expires_at timestamptz not null,
 booking_revision integer,
 status text not null default 'queued' check(status in ('queued','processing','accepted','failed','uncertain','skipped')),
 attempt_id uuid,
 attempted_at timestamptz,
 prepared_at timestamptz,
 finished_at timestamptz,
 provider_id text,
 created_at timestamptz not null default now(),
 unique(restaurant_id,request_id,kind),
 foreign key(restaurant_id,request_id) references propina_private.turnia_booking_requests(restaurant_id,id) on delete cascade,
 check(expires_at>due_at)
);
create index turnia_booking_mail_due on propina_private.turnia_booking_mail_queue(restaurant_id,due_at) where status='queued';
create table propina_private.turnia_booking_guest_tokens (
 token_hash text primary key check(token_hash ~ '^[0-9a-f]{64}$'),
 restaurant_id uuid not null,
 request_id uuid not null,
 purpose text not null check(purpose in ('verify','cancel')),
 expires_at timestamptz not null,
 used_at timestamptz,
 foreign key(restaurant_id,request_id) references propina_private.turnia_booking_requests(restaurant_id,id) on delete cascade,
 unique(restaurant_id,request_id,purpose)
);
alter table propina_private.turnia_booking_mail_queue enable row level security;
alter table propina_private.turnia_booking_guest_tokens enable row level security;
revoke all on propina_private.turnia_booking_mail_queue,propina_private.turnia_booking_guest_tokens from public,anon,authenticated;

create function propina_private.turnia_booking_request_queue()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if tg_op='INSERT' then
 new.privacy_url_snapshot:=(select privacy_url from propina_private.turnia_booking_settings where restaurant_id=new.restaurant_id);
 return new;
 end if;return new;
end;
$fn$;
create trigger turnia_booking_request_snapshot before insert on propina_private.turnia_booking_requests for each row execute function propina_private.turnia_booking_request_queue();
create function propina_private.turnia_booking_mail_enqueue()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare b record;due timestamptz;
begin
 if tg_op='INSERT' then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at) values(new.restaurant_id,new.id,'verify',now(),new.expires_at);
 elsif new.status is distinct from old.status and new.email_verified_at is not null and new.status in ('accepted','declined') then
 if new.status='accepted' then
 select starts_at,revision into b from propina_private.turnia_bookings where restaurant_id=new.restaurant_id and id=new.booking_id;
 if found and b.starts_at>now() then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at,booking_revision) values(new.restaurant_id,new.id,'accepted',now(),b.starts_at,b.revision) on conflict do nothing;
 due:=greatest(now()+interval '2 hours',b.starts_at-interval '24 hours');
 if due<b.starts_at-interval '2 hours' then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at,booking_revision) values(new.restaurant_id,new.id,'reminder',due,b.starts_at-interval '2 hours',b.revision) on conflict do nothing;
 end if;
 end if;
 else
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at) values(new.restaurant_id,new.id,'declined',now(),now()+interval '24 hours') on conflict do nothing;
 end if;
 end if;
 return new;
end;
$fn$;
create trigger turnia_booking_request_mail after insert or update of status on propina_private.turnia_booking_requests for each row execute function propina_private.turnia_booking_mail_enqueue();
revoke all on function propina_private.turnia_booking_request_queue(),propina_private.turnia_booking_mail_enqueue() from public,anon,authenticated;
-- Guest cancellation audit never impersonates a staff member.
alter table propina_private.turnia_booking_events alter column actor drop not null;
alter table propina_private.turnia_booking_events add column actor_kind text not null default 'staff' check(actor_kind in ('staff','guest'));
alter table propina_private.turnia_booking_events add constraint turnia_booking_event_actor check((actor_kind='staff' and actor is not null) or (actor_kind='guest' and actor is null and action='status' and to_status='cancelled'));

create function turnia_reservations_public.mail_eligible(job uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_booking_mail_queue m
 join propina_private.turnia_booking_requests q on q.restaurant_id=m.restaurant_id and q.id=m.request_id
 join propina_private.turnia_booking_settings s on s.restaurant_id=m.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 left join propina_private.turnia_bookings b on b.restaurant_id=q.restaurant_id and b.id=q.booking_id
 where m.id=job and m.due_at<=now() and m.expires_at>now() and s.transactional_mail_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and ((m.kind='verify' and q.status='pending' and q.email_verified_at is null and s.requests_enabled and q.expires_at>now())
 or (m.kind='declined' and q.status='declined' and q.email_verified_at is not null)
 or (m.kind in ('accepted','reminder') and q.status='accepted' and q.email_verified_at is not null and b.status='confirmed' and b.revision=m.booking_revision and b.starts_at>now())))
$fn$;
create function turnia_reservations_public.mail_claim(rid uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare m record;aid uuid:=gen_random_uuid();
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('booking-mail:'||rid::text,0));
 update propina_private.turnia_booking_mail_queue set status='uncertain',finished_at=now() where restaurant_id=rid and status='processing' and attempted_at<now()-interval '10 minutes';
 update propina_private.turnia_booking_mail_queue set status='skipped',finished_at=now() where restaurant_id=rid and status='queued' and expires_at<=now();
 select a.*,q.guest_name,q.email,q.party_size,q.local_start,q.expires_at request_expiry,r.name restaurant_name into m
 from propina_private.turnia_booking_mail_queue a join propina_private.turnia_booking_requests q on q.restaurant_id=a.restaurant_id and q.id=a.request_id join public.propina_restaurants r on r.id=a.restaurant_id
 where a.restaurant_id=rid and a.status='queued' and a.due_at<=now() order by a.due_at,a.id limit 1 for update of a skip locked;
 if not found then return null;end if;
 if not turnia_reservations_public.mail_eligible(m.id) then update propina_private.turnia_booking_mail_queue set status='skipped',finished_at=now() where id=m.id;return jsonb_build_object('skipped',true);end if;
 update propina_private.turnia_booking_mail_queue set status='processing',attempt_id=aid,attempted_at=now() where id=m.id;
 return jsonb_build_object('id',m.id,'attempt_id',aid,'kind',m.kind,'name',m.guest_name,'email',m.email,'party_size',m.party_size,'local_start',to_char(m.local_start,'YYYY-MM-DD HH24:MI'),'restaurant_name',m.restaurant_name);
end;
$fn$;
create function turnia_reservations_public.mail_prepare(job uuid,aid uuid,h text)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare m record;q record;b record;can_cancel boolean:=false;
begin
 select * into m from propina_private.turnia_booking_mail_queue where id=job and attempt_id=aid and status='processing' and prepared_at is null and attempted_at>now()-interval '10 minutes' for update;
 if not found or not turnia_reservations_public.mail_eligible(job) then return null;end if;
 select * into q from propina_private.turnia_booking_requests where restaurant_id=m.restaurant_id and id=m.request_id;
 if m.kind in ('verify','accepted') and (h is null or h !~ '^[0-9a-f]{64}$') then return null;end if;
 if m.kind='verify' then
 insert into propina_private.turnia_booking_guest_tokens(token_hash,restaurant_id,request_id,purpose,expires_at) values(h,m.restaurant_id,m.request_id,'verify',q.expires_at);
 elsif m.kind='accepted' then
 select * into b from propina_private.turnia_bookings where restaurant_id=q.restaurant_id and id=q.booking_id;
 -- No self-service cancellation after the 2-hour cutoff, and no payment handling yet.
 if b.starts_at>now()+interval '2 hours' then
 insert into propina_private.turnia_booking_guest_tokens(token_hash,restaurant_id,request_id,purpose,expires_at) values(h,m.restaurant_id,m.request_id,'cancel',b.starts_at-interval '2 hours');
 can_cancel:=true;
 end if;
 end if;
 update propina_private.turnia_booking_mail_queue set prepared_at=now() where id=job;
 return jsonb_build_object('ok',true,'cancel_link',can_cancel);
end;
$fn$;
create function turnia_reservations_public.mail_finish(job uuid,aid uuid,outcome text,pid text)
returns boolean language plpgsql security definer set search_path='' as $fn$
begin
 if outcome is null or outcome not in ('accepted','failed','uncertain','skipped') or (outcome='accepted' and (pid is null or length(pid) not between 1 and 200)) then return false;end if;
 update propina_private.turnia_booking_mail_queue set status=outcome,finished_at=now(),provider_id=case when outcome='accepted' then pid else null end where id=job and attempt_id=aid and status='processing';return found;
end;
$fn$;
create function turnia_reservations_public.consume(h text,action text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare t record;q record;b record;
begin
 if h is null or h !~ '^[0-9a-f]{64}$' or action is null or action not in ('verify','cancel') then return false;end if;
 select restaurant_id into t from propina_private.turnia_booking_guest_tokens where token_hash=h and purpose=action;
 if not found then return false;end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||t.restaurant_id::text,0));
 select * into t from propina_private.turnia_booking_guest_tokens where token_hash=h and purpose=action for update;
 if not found or t.expires_at<=now() then return false;end if;
 select * into q from propina_private.turnia_booking_requests where restaurant_id=t.restaurant_id and id=t.request_id for update;
 if not found then return false;end if;
 if action='verify' then
 if q.email_verified_at is not null then return true;end if;
 if q.status<>'pending' or q.expires_at<=now() or t.used_at is not null then return false;end if;
 update propina_private.turnia_booking_requests set email_verified_at=now() where id=q.id;
 else
 select * into b from propina_private.turnia_bookings where restaurant_id=q.restaurant_id and id=q.booking_id for update;
 if not found or q.email_verified_at is null then return false;end if;
 if b.status='cancelled' and t.used_at is not null then return true;end if;
 if t.used_at is not null or b.status<>'confirmed' or b.starts_at<=now()+interval '2 hours' then return false;end if;
 update propina_private.turnia_bookings set status='cancelled',revision=revision+1,updated_at=now() where id=b.id and restaurant_id=b.restaurant_id;
 insert into propina_private.turnia_booking_events(restaurant_id,booking_id,actor,actor_kind,action,from_status,to_status) values(b.restaurant_id,b.id,null,'guest','status','confirmed','cancelled');
 end if;
 update propina_private.turnia_booking_guest_tokens set used_at=now() where token_hash=h;return true;
end;
$fn$;
revoke all on function turnia_reservations_public.mail_eligible(uuid),turnia_reservations_public.mail_claim(uuid),turnia_reservations_public.mail_prepare(uuid,uuid,text),turnia_reservations_public.mail_finish(uuid,uuid,text,text),turnia_reservations_public.consume(text,text) from public,anon,authenticated;
grant execute on function turnia_reservations_public.mail_claim(uuid),turnia_reservations_public.mail_prepare(uuid,uuid,text),turnia_reservations_public.mail_finish(uuid,uuid,text,text),turnia_reservations_public.consume(text,text) to service_role;
create function public.turnia_booking_mail_claim(p_restaurant uuid) returns jsonb language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.mail_claim(p_restaurant) $fn$;
revoke all on function public.turnia_booking_mail_claim(uuid) from public,anon,authenticated;
grant execute on function public.turnia_booking_mail_claim(uuid) to service_role;
create function public.turnia_booking_mail_prepare(p_job uuid,p_attempt uuid,p_hash text) returns jsonb language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.mail_prepare(p_job,p_attempt,p_hash) $fn$;
revoke all on function public.turnia_booking_mail_prepare(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.turnia_booking_mail_prepare(uuid,uuid,text) to service_role;
create function public.turnia_booking_mail_finish(p_job uuid,p_attempt uuid,p_outcome text,p_provider_id text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.mail_finish(p_job,p_attempt,p_outcome,p_provider_id) $fn$;
revoke all on function public.turnia_booking_mail_finish(uuid,uuid,text,text) from public,anon,authenticated;
grant execute on function public.turnia_booking_mail_finish(uuid,uuid,text,text) to service_role;
create function public.turnia_booking_consume(p_hash text,p_action text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.consume(p_hash,p_action) $fn$;
revoke all on function public.turnia_booking_consume(text,text) from public,anon,authenticated;
grant execute on function public.turnia_booking_consume(text,text) to service_role;
create or replace function propina_private.turnia_booking_request_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and requests_enabled),'requests',coalesce((select jsonb_agg(to_jsonb(q)-'request_id'-'reviewed_by' order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and email_verified_at is not null and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$fn$;
create or replace function propina_private.turnia_booking_request_review(rid uuid,qid uuid,accept boolean,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare q record; saved jsonb;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into q from propina_private.turnia_booking_requests where restaurant_id=rid and id=qid and status='pending' for update;
 if not found or q.email_verified_at is null or q.expires_at<=now() or accept is null then raise exception 'Solicitud no disponible.';end if;
 if not accept then update propina_private.turnia_booking_requests set status='declined',reviewed_at=now(),reviewed_by=auth.uid() where id=qid;return jsonb_build_object('status','declined');end if;
 saved:=propina_private.turnia_booking_save(rid,null,0,q.id,jsonb_build_object('table_ids',tids,'guest_name',q.guest_name,'guest_contact',q.email,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes,'source','manual','status','confirmed','note','Solicitud web aceptada'));
 update propina_private.turnia_booking_requests set status='accepted',booking_id=(saved->>'id')::uuid,reviewed_at=now(),reviewed_by=auth.uid() where id=qid;
 return jsonb_build_object('status','accepted','booking_id',saved->>'id');
end;
$fn$;

-- Phase 7: only explicitly approved, physically joinable combinations are automatic candidates.
create table propina_private.turnia_booking_groups (
 id uuid primary key default gen_random_uuid(),restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 label text not null check(length(btrim(label)) between 1 and 80),table_ids uuid[] not null check(cardinality(table_ids) between 2 and 4),
 active boolean not null default true,unique(restaurant_id,table_ids)
);
alter table propina_private.turnia_booking_groups enable row level security;
revoke all on propina_private.turnia_booking_groups from public,anon,authenticated;
create function propina_private.turnia_booking_group_save(rid uuid,gid uuid,label text,ids jsonb,on_state boolean)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare tids uuid[];n bigint;rooms bigint;result uuid;
begin
 perform propina_private.turnia_booking_lock(rid);
 if label is null or length(btrim(label)) not between 1 and 80 or on_state is null or jsonb_typeof(ids) is distinct from 'array' or jsonb_array_length(ids) not between 2 and 4 then raise exception 'Combinación inválida.';end if;
 select array_agg(distinct value::uuid order by value::uuid) into tids from jsonb_array_elements_text(ids);
 if cardinality(tids)<>jsonb_array_length(ids) or array_position(tids,null::uuid) is not null then raise exception 'Mesas duplicadas o inválidas.';end if;
 select count(*),count(distinct t.room_id) into n,rooms from propina_private.turnia_booking_tables t join propina_private.turnia_booking_rooms r on r.restaurant_id=t.restaurant_id and r.id=t.room_id where t.restaurant_id=rid and t.id=any(tids) and (not on_state or (t.active and r.active));
 if n<>cardinality(tids) or rooms<>1 then raise exception 'Las mesas deben pertenecer al mismo salón y estar habilitadas.';end if;
 if gid is null then
 insert into propina_private.turnia_booking_groups(restaurant_id,label,table_ids,active) values(rid,btrim(label),tids,on_state) returning id into result;
 else update propina_private.turnia_booking_groups set label=btrim(label),table_ids=tids,active=on_state where restaurant_id=rid and id=gid returning id into result;
 end if;
 if result is null then raise exception 'Combinación no disponible.';end if;return result;
end;
$fn$;
create function propina_private.turnia_booking_group_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return coalesce((select jsonb_agg(to_jsonb(g) order by label,id) from propina_private.turnia_booking_groups g where restaurant_id=rid),'[]'::jsonb);
end;
$fn$;
create function propina_private.turnia_booking_candidates(rid uuid,st timestamptz,en timestamptz,guests integer)
returns table(id uuid,table_ids uuid[],name text,room text,capacity bigint)
language sql stable security definer set search_path='' as $fn$
 with options as (
 select t.id,array[t.id] ids,t.name label from propina_private.turnia_booking_tables t where restaurant_id=rid and active
 union all select g.id,g.table_ids,g.label from propina_private.turnia_booking_groups g where restaurant_id=rid and active
 ), free as (
 select t.id,t.room_id,t.capacity,r.name room from propina_private.turnia_booking_tables t join propina_private.turnia_booking_rooms r on r.restaurant_id=t.restaurant_id and r.id=t.room_id
 where t.restaurant_id=rid and t.active and r.active and not propina_private.turnia_booking_is_blocked(rid,t.id,st,en)
 and not exists(select 1 from propina_private.turnia_booking_assignments a join propina_private.turnia_bookings b on b.restaurant_id=a.restaurant_id and b.id=a.booking_id where a.restaurant_id=rid and a.table_id=t.id and b.status in ('pending','confirmed','seated') and b.starts_at<en and (st<b.ends_at or (b.status='seated' and st<=now()+interval '15 minutes')))
 )
 select o.id,o.ids,o.label,min(f.room),sum(f.capacity) from options o join free f on f.id=any(o.ids) group by o.id,o.ids,o.label
 having count(*)=cardinality(o.ids) and count(distinct f.room_id)=1 and sum(f.capacity)>=guests
 order by cardinality(o.ids),sum(f.capacity),o.label,o.id
$fn$;
revoke all on function propina_private.turnia_booking_candidates(uuid,timestamptz,timestamptz,integer) from public,anon,authenticated;
create function propina_private.turnia_booking_suggest(rid uuid,local_st timestamp,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare st timestamptz;en timestamptz;chosen record;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if local_st is null or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta inválida.';end if;
 st:=local_st at time zone 'America/Santiago';en:=st+minutes*interval '1 minute';
 if st<now()-interval '15 minutes' or st>now()+interval '365 days' or (st at time zone 'America/Santiago') is distinct from local_st then return null;end if;
 if coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) and not propina_private.turnia_booking_in_hours(rid,st,en) then return null;end if;
 select * into chosen from propina_private.turnia_booking_candidates(rid,st,en,guests) limit 1;
 if not found then return null;end if;return to_jsonb(chosen);
end;
$fn$;
revoke all on function propina_private.turnia_booking_group_save(uuid,uuid,text,jsonb,boolean) from public,anon;
grant execute on function propina_private.turnia_booking_group_save(uuid,uuid,text,jsonb,boolean) to authenticated;
create function public.turnia_booking_group_save(p_restaurant uuid,p_id uuid,p_label text,p_tables jsonb,p_active boolean) returns uuid language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_group_save(p_restaurant,p_id,p_label,p_tables,p_active) $fn$;
revoke all on function public.turnia_booking_group_save(uuid,uuid,text,jsonb,boolean) from public,anon;
grant execute on function public.turnia_booking_group_save(uuid,uuid,text,jsonb,boolean) to authenticated;
revoke all on function propina_private.turnia_booking_group_list(uuid) from public,anon;
grant execute on function propina_private.turnia_booking_group_list(uuid) to authenticated;
create function public.turnia_booking_group_list(p_restaurant uuid) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_group_list(p_restaurant) $fn$;
revoke all on function public.turnia_booking_group_list(uuid) from public,anon;
grant execute on function public.turnia_booking_group_list(uuid) to authenticated;
revoke all on function propina_private.turnia_booking_suggest(uuid,timestamp,integer,integer) from public,anon;
grant execute on function propina_private.turnia_booking_suggest(uuid,timestamp,integer,integer) to authenticated;
create function public.turnia_booking_suggest(p_restaurant uuid,p_start timestamp,p_guests integer,p_minutes integer) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_suggest(p_restaurant,p_start,p_guests,p_minutes) $fn$;
revoke all on function public.turnia_booking_suggest(uuid,timestamp,integer,integer) from public,anon;
grant execute on function public.turnia_booking_suggest(uuid,timestamp,integer,integer) to authenticated;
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
 and propina_private.turnia_booking_in_hours(rid,z.st,z.st+minutes*interval '1 minute')
 group by x.local_st) s),'[]'::jsonb));
end;
$fn$;
create or replace function propina_private.turnia_booking_request_review(rid uuid,qid uuid,accept boolean,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare q record; saved jsonb; selected jsonb;
begin
 perform propina_private.turnia_booking_lock(rid);
 select * into q from propina_private.turnia_booking_requests where restaurant_id=rid and id=qid and status='pending' for update;
 if not found or q.email_verified_at is null or q.expires_at<=now() or accept is null then raise exception 'Solicitud no disponible.';end if;
 if not accept then update propina_private.turnia_booking_requests set status='declined',reviewed_at=now(),reviewed_by=auth.uid() where id=qid;return jsonb_build_object('status','declined');end if;
 if tids is null then
 selected:=propina_private.turnia_booking_suggest(rid,q.local_start,q.party_size,q.duration_minutes);
 if selected is null then raise exception 'No hay mesas disponibles para esta solicitud.';end if;
 tids:=selected->'table_ids';
 end if;
 saved:=propina_private.turnia_booking_save(rid,null,0,q.id,jsonb_build_object('table_ids',tids,'guest_name',q.guest_name,'guest_contact',q.email,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes,'source','manual','status','confirmed','note','Solicitud web aceptada'));
 update propina_private.turnia_booking_requests set status='accepted',booking_id=(saved->>'id')::uuid,reviewed_at=now(),reviewed_by=auth.uid() where id=qid;
 return jsonb_build_object('status','accepted','booking_id',saved->>'id');
end;
$fn$;

-- Return only a public booking code for an active published menu of the same tenant.
create function propina_private.turnia_booking_link_for_menu(code uuid)
returns uuid language plpgsql stable security definer set search_path='' as $fn$
declare result uuid;
begin
 select s.request_code into result from propina_private.turnia_menus m
 join propina_private.turnia_booking_settings s on s.restaurant_id=m.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and s.requests_enabled and s.hours_enabled and s.transactional_mail_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
 return result;
end;
$fn$;
revoke all on function propina_private.turnia_booking_link_for_menu(uuid) from public;
grant execute on function propina_private.turnia_booking_link_for_menu(uuid) to anon,authenticated,service_role;
create function public.turnia_booking_link_for_menu(p_code uuid)
returns uuid language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_link_for_menu(p_code) $fn$;
revoke all on function public.turnia_booking_link_for_menu(uuid) from public;
grant execute on function public.turnia_booking_link_for_menu(uuid) to anon,authenticated,service_role;

-- Phase 8: deposit policy and sandbox-only payment ledger.
-- Intentionally cannot activate real deposits or make a booking depend on payment.
create table propina_private.turnia_booking_guarantee_policy (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 mode text not null default 'free' check(mode in ('free','fixed','per_person')),
 amount_clp integer not null default 0 check(amount_clp between 0 and 1000000),
 cancellation_hours integer not null default 2 check(cancellation_hours between 2 and 72),
 terms text not null default '' check(length(terms)<=1000),
 revision integer not null default 1,
 live_enabled boolean not null default false check(not live_enabled),
 check((mode='free' and amount_clp=0) or (mode<>'free' and amount_clp>0 and length(btrim(terms))>=10))
);
create table propina_private.turnia_booking_payment_trials (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 request_id uuid not null, policy_revision integer not null, party_size integer not null check(party_size between 1 and 40),
 amount_clp integer not null check(amount_clp between 1 and 4000000),currency text not null default 'CLP' check(currency='CLP'),
 mode text not null check(mode in ('fixed','per_person')),terms text not null,
 state text not null default 'quoted' check(state in ('quoted','pending','approved','rejected','expired','refund_pending','refunded','review')),
 expires_at timestamptz not null, revision integer not null default 1,created_at timestamptz not null default now(),
 created_by uuid not null references auth.users(id),
 unique(restaurant_id,request_id),unique(restaurant_id,id)
);
create table propina_private.turnia_booking_payment_trial_events (
 restaurant_id uuid not null,trial_id uuid not null,event_id uuid not null,outcome text not null,
 occurred_at timestamptz not null default now(), actor uuid not null references auth.users(id),
 primary key(restaurant_id,event_id),
 foreign key(restaurant_id,trial_id) references propina_private.turnia_booking_payment_trials(restaurant_id,id) on delete restrict
);
alter table propina_private.turnia_booking_guarantee_policy enable row level security;
alter table propina_private.turnia_booking_payment_trials enable row level security;
alter table propina_private.turnia_booking_payment_trial_events enable row level security;
revoke all on propina_private.turnia_booking_guarantee_policy,propina_private.turnia_booking_payment_trials,propina_private.turnia_booking_payment_trial_events from public,anon,authenticated;
create function propina_private.turnia_booking_guarantee_save(rid uuid,expected integer,doc jsonb)
returns integer language plpgsql security definer set search_path='' as $fn$
declare m text:=doc->>'mode';a integer:=(doc->>'amount_clp')::integer;h integer:=(doc->>'cancellation_hours')::integer;t text:=btrim(coalesce(doc->>'terms',''));rev integer;
begin
 perform propina_private.turnia_booking_lock(rid);
 if doc is null or jsonb_typeof(doc)<>'object' or expected is null or expected<0 or m is null or m not in ('free','fixed','per_person') or a is null or a not between 0 and 1000000 or h is null or h not between 2 and 72 or length(t)>1000 or (m='free' and a<>0) or (m<>'free' and (a<=0 or length(t)<10)) then raise exception 'Política de garantía inválida.';end if;
 if expected=0 then insert into propina_private.turnia_booking_guarantee_policy(restaurant_id,mode,amount_clp,cancellation_hours,terms) values(rid,m,a,h,t) on conflict do nothing returning revision into rev;
 else update propina_private.turnia_booking_guarantee_policy set mode=m,amount_clp=a,cancellation_hours=h,terms=t,revision=revision+1 where restaurant_id=rid and revision=expected returning revision into rev;
 end if;
 if rev is null then raise exception 'Política desactualizada.';end if;return rev;
end;
$fn$;
create function propina_private.turnia_booking_guarantee_quote(rid uuid,req uuid,guests integer)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare p record;v record;amount bigint;
begin
 perform propina_private.turnia_booking_lock(rid);
 if req is null or guests is null or guests not between 1 and 40 then raise exception 'Cotización inválida.';end if;
 select * into v from propina_private.turnia_booking_payment_trials where restaurant_id=rid and request_id=req;
 if found then return to_jsonb(v)-'created_by'-'request_id';end if;
 select * into p from propina_private.turnia_booking_guarantee_policy where restaurant_id=rid;
 if not found or p.mode='free' then return jsonb_build_object('mode','free','amount_clp',0,'state','free','simulation',true);end if;
 amount:=p.amount_clp::bigint*case when p.mode='per_person' then guests else 1 end;
 if amount>4000000 then raise exception 'Importe de prueba fuera de rango.';end if;
 insert into propina_private.turnia_booking_payment_trials(restaurant_id,request_id,policy_revision,party_size,amount_clp,mode,terms,expires_at,created_by)
 values(rid,req,p.revision,guests,amount,p.mode,p.terms,now()+interval '15 minutes',auth.uid()) returning * into v;
 return to_jsonb(v)-'created_by'-'request_id';
end;
$fn$;
create function propina_private.turnia_booking_guarantee_simulate(rid uuid,trial uuid,expected integer,eid uuid,outcome text,reported_amount integer,reported_currency text)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v record;next_state text;prior record;
begin
 perform propina_private.turnia_booking_lock(rid);
 if eid is null or outcome is null or outcome not in ('pending','approved','rejected','expire','refund','refund_complete') then raise exception 'Evento de prueba inválido.';end if;
 select * into prior from propina_private.turnia_booking_payment_trial_events where restaurant_id=rid and event_id=eid;
 if found then
 if prior.trial_id<>trial then raise exception 'Evento de prueba duplicado.';end if;
 select * into v from propina_private.turnia_booking_payment_trials where restaurant_id=rid and id=trial;
 return to_jsonb(v)-'created_by'-'request_id';
 end if;
 select * into v from propina_private.turnia_booking_payment_trials where restaurant_id=rid and id=trial and revision=expected;
 if not found then raise exception 'Prueba desactualizada.';end if;
 if outcome='approved' and (reported_amount is distinct from v.amount_clp or reported_currency is distinct from 'CLP' or v.expires_at<=now() or v.state='expired') then next_state:='review';
 elsif v.state in ('quoted','pending') and outcome in ('pending','approved','rejected') and v.expires_at>now() then next_state:=outcome;
 elsif v.state in ('quoted','pending') and outcome='expire' then next_state:='expired';
 elsif v.state='approved' and outcome='refund' then next_state:='refund_pending';
 elsif v.state='refund_pending' and outcome='refund_complete' then next_state:='refunded';
 else raise exception 'Transición de prueba inválida.';end if;
 update propina_private.turnia_booking_payment_trials set state=next_state,revision=revision+1 where restaurant_id=rid and id=trial returning * into v;
 insert into propina_private.turnia_booking_payment_trial_events(restaurant_id,trial_id,event_id,outcome,actor) values(rid,trial,eid,outcome,auth.uid());
 return to_jsonb(v)-'created_by'-'request_id';
end;
$fn$;
create function propina_private.turnia_booking_guarantee_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('live_enabled',false,'simulation',true,'policy',coalesce((select to_jsonb(p)-'restaurant_id' from propina_private.turnia_booking_guarantee_policy p where restaurant_id=rid),jsonb_build_object('mode','free','amount_clp',0,'cancellation_hours',2,'terms','','revision',0)),'trials',coalesce((select jsonb_agg(to_jsonb(v)-'created_by'-'request_id' order by created_at desc) from (select * from propina_private.turnia_booking_payment_trials where restaurant_id=rid order by created_at desc limit 25) v),'[]'::jsonb));
end;
$fn$;
revoke all on function propina_private.turnia_booking_guarantee_save(uuid,integer,jsonb) from public,anon;
grant execute on function propina_private.turnia_booking_guarantee_save(uuid,integer,jsonb) to authenticated;
create function public.turnia_booking_guarantee_save(p_restaurant uuid,p_revision integer,p_document jsonb) returns integer language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_guarantee_save(p_restaurant,p_revision,p_document) $fn$;
revoke all on function public.turnia_booking_guarantee_save(uuid,integer,jsonb) from public,anon;
grant execute on function public.turnia_booking_guarantee_save(uuid,integer,jsonb) to authenticated;
revoke all on function propina_private.turnia_booking_guarantee_quote(uuid,uuid,integer) from public,anon;
grant execute on function propina_private.turnia_booking_guarantee_quote(uuid,uuid,integer) to authenticated;
create function public.turnia_booking_guarantee_quote(p_restaurant uuid,p_request uuid,p_guests integer) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_guarantee_quote(p_restaurant,p_request,p_guests) $fn$;
revoke all on function public.turnia_booking_guarantee_quote(uuid,uuid,integer) from public,anon;
grant execute on function public.turnia_booking_guarantee_quote(uuid,uuid,integer) to authenticated;
revoke all on function propina_private.turnia_booking_guarantee_simulate(uuid,uuid,integer,uuid,text,integer,text) from public,anon;
grant execute on function propina_private.turnia_booking_guarantee_simulate(uuid,uuid,integer,uuid,text,integer,text) to authenticated;
create function public.turnia_booking_guarantee_simulate(p_restaurant uuid,p_id uuid,p_revision integer,p_event uuid,p_outcome text,p_amount integer,p_currency text) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_guarantee_simulate(p_restaurant,p_id,p_revision,p_event,p_outcome,p_amount,p_currency) $fn$;
revoke all on function public.turnia_booking_guarantee_simulate(uuid,uuid,integer,uuid,text,integer,text) from public,anon;
grant execute on function public.turnia_booking_guarantee_simulate(uuid,uuid,integer,uuid,text,integer,text) to authenticated;
revoke all on function propina_private.turnia_booking_guarantee_list(uuid) from public,anon;
grant execute on function propina_private.turnia_booking_guarantee_list(uuid) to authenticated;
create function public.turnia_booking_guarantee_list(p_restaurant uuid) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_guarantee_list(p_restaurant) $fn$;
revoke all on function public.turnia_booking_guarantee_list(uuid) from public,anon;
grant execute on function public.turnia_booking_guarantee_list(uuid) to authenticated;

-- This optional lookup requires the deployed menu module; if no menu exists, omit CTA.
create function propina_private.turnia_booking_menu_code(rid uuid)
returns uuid language plpgsql stable security definer set search_path='' as $fn$
declare result uuid;
begin
 if to_regclass('propina_private.turnia_menus') is null then return null;end if;
 select public_code into result from propina_private.turnia_menus where restaurant_id=rid and published is not null;
 return result;
end;
$fn$;
revoke all on function propina_private.turnia_booking_menu_code(uuid) from public,anon,authenticated;
create or replace function turnia_reservations_public.config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select jsonb_build_object('name',r.name,'privacy_url',s.privacy_url,'captcha_site_key',s.captcha_site_key,'duration_minutes',s.duration_minutes,'advance_days',s.advance_days,'menu_code',propina_private.turnia_booking_menu_code(r.id))
 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 where s.request_code=code and s.requests_enabled and s.hours_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
$fn$;

-- Phase 9: supersede obsolete transactional messages when the booking changes.
alter table propina_private.turnia_booking_mail_queue drop constraint turnia_booking_mail_queue_restaurant_id_request_id_kind_key;
alter table propina_private.turnia_booking_mail_queue add column generation integer not null default 1 check(generation>0);
alter table propina_private.turnia_booking_mail_queue add constraint turnia_booking_mail_generation unique(restaurant_id,request_id,kind,generation);
alter table propina_private.turnia_booking_mail_queue drop constraint turnia_booking_mail_queue_kind_check;
alter table propina_private.turnia_booking_mail_queue add constraint turnia_booking_mail_kind check(kind in ('verify','accepted','declined','reminder','cancelled'));
create function propina_private.turnia_booking_reschedule_mail()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare q record;due timestamptz;g integer;
begin
 if new.revision=old.revision then return new;end if;
 select * into q from propina_private.turnia_booking_requests where restaurant_id=new.restaurant_id and booking_id=new.id and status='accepted' and email_verified_at is not null;
 if not found then return new;end if;
 if new.status='cancelled' or (new.status='confirmed' and old.status='confirmed') then
 update propina_private.turnia_booking_mail_queue set status='skipped',finished_at=now() where restaurant_id=new.restaurant_id and request_id=q.id and kind in ('accepted','reminder') and status='queued';
 -- Revoke links from prior booking versions, except the cancellation token being consumed.
 if new.status='confirmed' then delete from propina_private.turnia_booking_guest_tokens where restaurant_id=new.restaurant_id and request_id=q.id and purpose='cancel';end if;
 select coalesce(max(generation),0)+1 into g from propina_private.turnia_booking_mail_queue where restaurant_id=new.restaurant_id and request_id=q.id;
 if new.status='cancelled' then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,generation,due_at,expires_at,booking_revision) values(new.restaurant_id,q.id,'cancelled',g,now(),now()+interval '24 hours',new.revision);
 elsif new.starts_at>now() then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,generation,due_at,expires_at,booking_revision) values(new.restaurant_id,q.id,'accepted',g,now(),new.starts_at,new.revision);
 due:=greatest(now()+interval '2 hours',new.starts_at-interval '24 hours');
 if due<new.starts_at-interval '2 hours' then insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,generation,due_at,expires_at,booking_revision) values(new.restaurant_id,q.id,'reminder',g,due,new.starts_at-interval '2 hours',new.revision);end if;
 end if;
 end if;
 return new;
end;
$fn$;
create trigger turnia_booking_revision_mail after update of revision on propina_private.turnia_bookings for each row execute function propina_private.turnia_booking_reschedule_mail();
revoke all on function propina_private.turnia_booking_reschedule_mail() from public,anon,authenticated;
create or replace function turnia_reservations_public.mail_eligible(job uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_booking_mail_queue m
 join propina_private.turnia_booking_requests q on q.restaurant_id=m.restaurant_id and q.id=m.request_id
 join propina_private.turnia_booking_settings s on s.restaurant_id=m.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 left join propina_private.turnia_bookings b on b.restaurant_id=q.restaurant_id and b.id=q.booking_id
 where m.id=job and m.due_at<=now() and m.expires_at>now() and s.transactional_mail_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and ((m.kind='verify' and q.status='pending' and q.email_verified_at is null and s.requests_enabled and q.expires_at>now())
 or (m.kind='declined' and q.status='declined' and q.email_verified_at is not null)
 or (m.kind='cancelled' and q.status='accepted' and q.email_verified_at is not null and b.status='cancelled' and b.revision=m.booking_revision)
 or (m.kind in ('accepted','reminder') and q.status='accepted' and q.email_verified_at is not null and b.status='confirmed' and b.revision=m.booking_revision and b.starts_at>now())))
$fn$;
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
 return jsonb_build_object('id',m.id,'attempt_id',aid,'kind',m.kind,'name',m.guest_name,'email',m.email,'party_size',m.party_size,'local_start',to_char(m.local_start,'YYYY-MM-DD HH24:MI'),'restaurant_name',m.restaurant_name);
end;
$fn$;

-- Keep the administrative schema unexposed to anonymous callers.
revoke execute on function propina_private.turnia_booking_link_for_menu(uuid) from anon,authenticated,service_role;
grant usage on schema turnia_reservations_public to anon,authenticated;
create function turnia_reservations_public.link_for_menu(code uuid)
returns uuid language sql stable security definer set search_path='' as $fn$ select propina_private.turnia_booking_link_for_menu(code) $fn$;
revoke all on function turnia_reservations_public.link_for_menu(uuid) from public;
grant execute on function turnia_reservations_public.link_for_menu(uuid) to anon,authenticated,service_role;
create or replace function public.turnia_booking_link_for_menu(p_code uuid)
returns uuid language sql stable security invoker set search_path='' as $fn$ select turnia_reservations_public.link_for_menu(p_code) $fn$;

-- Phase 10: limited explicit verification resend, no automatic retry of uncertain sends.
create function turnia_reservations_public.resend(code uuid,req uuid,email_input text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare rid uuid;q record;last_job record;cnt integer;
begin
 if turnia_reservations_public.config(code) is null or req is null or email_input is null or length(email_input)>254 then return true;end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 if turnia_reservations_public.config(code) is null then return true;end if;
 select * into q from propina_private.turnia_booking_requests where restaurant_id=rid and request_id=req and email=lower(btrim(email_input)) and status='pending' and email_verified_at is null and expires_at>now()+interval '15 minutes';
 if not found then return true;end if;
 select count(*) into cnt from propina_private.turnia_booking_mail_queue where restaurant_id=rid and request_id=q.id and kind='verify';
 if cnt>=3 then return true;end if;
 select * into last_job from propina_private.turnia_booking_mail_queue where restaurant_id=rid and request_id=q.id and kind='verify' order by generation desc limit 1 for update;
 if not found or last_job.status not in ('accepted','failed') or last_job.finished_at is null or last_job.finished_at>now()-interval '10 minutes' then return true;end if;
 delete from propina_private.turnia_booking_guest_tokens where restaurant_id=rid and request_id=q.id and purpose='verify';
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,generation,due_at,expires_at) values(rid,q.id,'verify',last_job.generation+1,now(),q.expires_at);
 return true;
end;
$fn$;
revoke all on function turnia_reservations_public.resend(uuid,uuid,text) from public,anon,authenticated;
grant execute on function turnia_reservations_public.resend(uuid,uuid,text) to service_role;
create function public.turnia_booking_guest_resend(p_code uuid,p_request uuid,p_email text)
returns boolean language sql security invoker set search_path='' as $fn$ select turnia_reservations_public.resend(p_code,p_request,p_email) $fn$;
revoke all on function public.turnia_booking_guest_resend(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.turnia_booking_guest_resend(uuid,uuid,text) to service_role;
