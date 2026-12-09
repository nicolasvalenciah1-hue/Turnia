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
