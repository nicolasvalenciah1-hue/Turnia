-- Explicit reception access. No current worker is granted access automatically.
create function propina_private.turnia_booking_staff_owner(rid uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(propina_private.turnia_can_manage_menu(rid),false) and exists(
 select 1 from public.propina_restaurants r join public.propina_access a on a.restaurant_id=r.id
 where r.id=rid and r.owner_id=auth.uid() and a.user_id=auth.uid() and a.active and a.role='owner');
$$;
revoke all on function propina_private.turnia_booking_staff_owner(uuid) from public,anon,authenticated;
create table propina_private.turnia_booking_staff (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 granted_by uuid not null references auth.users(id),
 granted_at timestamptz not null default now(),
 primary key(restaurant_id,user_id),
 foreign key(user_id,restaurant_id) references public.propina_access(user_id,restaurant_id) on delete cascade
);
alter table propina_private.turnia_booking_staff enable row level security;
revoke all on propina_private.turnia_booking_staff from public,anon,authenticated;
create function propina_private.turnia_booking_can_operate(rid uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select coalesce(propina_private.turnia_can_manage_menu(rid),false) or exists(
 select 1 from propina_private.turnia_booking_staff g
 join public.propina_access a on a.restaurant_id=g.restaurant_id and a.user_id=g.user_id
 join public.propina_restaurants r on r.id=g.restaurant_id
 join auth.users u on u.id=g.user_id
 join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=r.id
 where g.restaurant_id=rid and g.user_id=auth.uid() and g.granted_by=r.owner_id and u.email_confirmed_at is not null and a.active and a.role='viewer' and w.active and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id))
$fn$;
revoke all on function propina_private.turnia_booking_can_operate(uuid) from public,anon;
grant execute on function propina_private.turnia_booking_can_operate(uuid) to authenticated;
create function public.turnia_booking_staff_allowed(p_restaurant uuid)
returns boolean language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_can_operate(p_restaurant) $fn$;
revoke all on function public.turnia_booking_staff_allowed(uuid) from public,anon;
grant execute on function public.turnia_booking_staff_allowed(uuid) to authenticated;

create function propina_private.turnia_booking_staff_manage(rid uuid,uid uuid,allow_access boolean)
returns boolean language plpgsql security definer set search_path='' as $fn$
begin
 if not propina_private.turnia_booking_staff_owner(rid)
 or exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=rid) then raise exception 'Sin permiso.' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 if not propina_private.turnia_booking_staff_owner(rid) then raise exception 'Sin permiso.' using errcode='42501';end if;
 if allow_access is null or uid is null then raise exception 'Datos inválidos.'; end if;
 if not allow_access then
 delete from propina_private.turnia_booking_staff where restaurant_id=rid and user_id=uid;return true;
 end if;
 perform 1 from public.propina_access a join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id where a.restaurant_id=rid and a.user_id=uid for update of a,w;
 if not exists(select 1 from public.propina_access a join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id join auth.users u on u.id=a.user_id where a.restaurant_id=rid and a.user_id=uid and a.active and a.role='viewer' and w.active and u.email_confirmed_at is not null) then raise exception 'Colaborador no elegible.';end if;
 if not propina_private.turnia_booking_staff_owner(rid) then raise exception 'Sin permiso.' using errcode='42501';end if;
 insert into propina_private.turnia_booking_staff(restaurant_id,user_id,granted_by) values(rid,uid,auth.uid()) on conflict(restaurant_id,user_id) do update set granted_by=excluded.granted_by,granted_at=now();return true;
end;
$fn$;
revoke all on function propina_private.turnia_booking_staff_manage(uuid,uuid,boolean) from public,anon;
grant execute on function propina_private.turnia_booking_staff_manage(uuid,uuid,boolean) to authenticated;
create function public.turnia_booking_staff_set(p_restaurant uuid,p_user uuid,p_allow boolean)
returns boolean language sql security invoker set search_path='' as $fn$ select propina_private.turnia_booking_staff_manage(p_restaurant,p_user,p_allow) $fn$;
revoke all on function public.turnia_booking_staff_set(uuid,uuid,boolean) from public,anon;
grant execute on function public.turnia_booking_staff_set(uuid,uuid,boolean) to authenticated;

create function propina_private.turnia_booking_staff_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if not propina_private.turnia_booking_staff_owner(rid) or exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=rid) then raise exception 'Sin permiso.' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('user_id',a.user_id,'worker_name',w.name,'allowed',g.user_id is not null and g.granted_by=auth.uid()) order by w.name,a.user_id) from public.propina_access a join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id join auth.users u on u.id=a.user_id left join propina_private.turnia_booking_staff g on g.restaurant_id=a.restaurant_id and g.user_id=a.user_id where a.restaurant_id=rid and a.active and a.role='viewer' and w.active and u.email_confirmed_at is not null),'[]'::jsonb);
end;
$fn$;
revoke all on function propina_private.turnia_booking_staff_list(uuid) from public,anon;
grant execute on function propina_private.turnia_booking_staff_list(uuid) to authenticated;
create function public.turnia_booking_staff_list(p_restaurant uuid)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_booking_staff_list(p_restaurant) $fn$;
revoke all on function public.turnia_booking_staff_list(uuid) from public,anon;
grant execute on function public.turnia_booking_staff_list(uuid) to authenticated;
-- A removed, deactivated or relinked staff membership loses its delegated grant.
create function propina_private.turnia_booking_staff_revoke_changed()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if not new.active or new.role<>'viewer' or new.worker_id is distinct from old.worker_id then
 delete from propina_private.turnia_booking_staff where restaurant_id=old.restaurant_id and user_id=old.user_id;
 end if;
 return new;
end;
$fn$;
revoke all on function propina_private.turnia_booking_staff_revoke_changed() from public,anon,authenticated;
create trigger turnia_booking_staff_access_changed after update of active,role,worker_id on public.propina_access for each row execute function propina_private.turnia_booking_staff_revoke_changed();

-- Audit grants and revocations, including automatic membership revocation.
create table propina_private.turnia_booking_staff_events (
 id uuid primary key default gen_random_uuid(),restaurant_id uuid not null,user_id uuid not null,
 actor uuid,allowed boolean not null,created_at timestamptz not null default now()
);
alter table propina_private.turnia_booking_staff_events enable row level security;
revoke all on propina_private.turnia_booking_staff_events from public,anon,authenticated;
create function propina_private.turnia_booking_staff_audit()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if TG_OP='DELETE' then
 insert into propina_private.turnia_booking_staff_events(restaurant_id,user_id,actor,allowed) values(old.restaurant_id,old.user_id,auth.uid(),false);return old;
 end if;
 insert into propina_private.turnia_booking_staff_events(restaurant_id,user_id,actor,allowed) values(new.restaurant_id,new.user_id,auth.uid(),true);return new;
end $$;
revoke all on function propina_private.turnia_booking_staff_audit() from public,anon,authenticated;
create trigger turnia_booking_staff_audit after insert or update or delete on propina_private.turnia_booking_staff for each row execute function propina_private.turnia_booking_staff_audit();
create function propina_private.turnia_booking_staff_worker_changed()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not new.active or new.restaurant_id is distinct from old.restaurant_id then
 delete from propina_private.turnia_booking_staff g using public.propina_access a where g.restaurant_id=a.restaurant_id and g.user_id=a.user_id and a.worker_id=old.id and a.restaurant_id=old.restaurant_id;
 end if;
 return new;
end $$;
revoke all on function propina_private.turnia_booking_staff_worker_changed() from public,anon,authenticated;
create trigger turnia_booking_staff_worker_changed after update of active,restaurant_id on public.propina_workers for each row execute function propina_private.turnia_booking_staff_worker_changed();

-- Ownership changes require a new owner's explicit authorization.
create function propina_private.turnia_booking_staff_owner_changed()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.owner_id is distinct from old.owner_id then delete from propina_private.turnia_booking_staff where restaurant_id=old.id;end if;
 return new;
end $$;
revoke all on function propina_private.turnia_booking_staff_owner_changed() from public,anon,authenticated;
create trigger turnia_booking_staff_owner_changed after update of owner_id on public.propina_restaurants for each row execute function propina_private.turnia_booking_staff_owner_changed();

-- Configuration retains the original admin-only lock. Operations use this one.
create function propina_private.turnia_booking_operate_lock(rid uuid)
returns void language plpgsql security definer set search_path='' as $$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
end $$;
revoke all on function propina_private.turnia_booking_operate_lock(uuid) from public,anon,authenticated;
create or replace function propina_private.turnia_booking_suggest(rid uuid,local_st timestamp,guests integer,minutes integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare st timestamptz;en timestamptz;chosen record;
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if local_st is null or guests is null or guests not between 1 and 40 or minutes is null or minutes not between 15 and 360 then raise exception 'Consulta inválida.';end if;
 st:=local_st at time zone 'America/Santiago';en:=st+minutes*interval '1 minute';
 if st<now()-interval '15 minutes' or st>now()+interval '365 days' or (st at time zone 'America/Santiago') is distinct from local_st then return null;end if;
 if coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false) and not propina_private.turnia_booking_in_hours(rid,st,en) then return null;end if;
 select * into chosen from propina_private.turnia_booking_candidates(rid,st,en,guests) limit 1;
 if not found then return null;end if;return to_jsonb(chosen);
end;
$fn$;

create or replace function propina_private.turnia_booking_save(rid uuid,bid uuid,expected integer,req uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare t uuid; tids uuid[]; seat_count bigint; found_count bigint; room_count bigint; person text; contact text; memo text; guests integer; st timestamptz; en timestamptz; local_st timestamp; minutes integer; src text; state text; prior record; result record;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>6000 or expected is null or req is null then raise exception 'Reserva inválida.';end if;
 if bid is null then
 select id,revision into result from propina_private.turnia_bookings where restaurant_id=rid and request_id=req;
 if found then return jsonb_build_object('id',result.id,'revision',result.revision,'duplicate',true);end if;
 if expected<>0 then raise exception 'Versión inválida.';end if;
 else
 select * into prior from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected and
 (propina_private.turnia_can_manage_menu(rid) or ends_at > (((now() at time zone 'America/Santiago')::date-1)::timestamp at time zone 'America/Santiago'));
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

create or replace function propina_private.turnia_booking_status(rid uuid,bid uuid,expected integer,next_status text)
returns integer language plpgsql security definer set search_path='' as $fn$
declare b record; result integer;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
 select * into b from propina_private.turnia_bookings where restaurant_id=rid and id=bid and revision=expected and
 (propina_private.turnia_can_manage_menu(rid) or ends_at > (((now() at time zone 'America/Santiago')::date-1)::timestamp at time zone 'America/Santiago'));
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
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-(case when propina_private.turnia_can_manage_menu(rid) then 730 else 1 end) or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 lo:=d::timestamp at time zone 'America/Santiago';hi:=(d+1)::timestamp at time zone 'America/Santiago';
 return jsonb_build_object('date',d,'timezone','America/Santiago','public_enabled',false,
 'rooms',coalesce((select jsonb_agg(to_jsonb(r) order by name) from propina_private.turnia_booking_rooms r where restaurant_id=rid),'[]'::jsonb),
 'tables',coalesce((select jsonb_agg(to_jsonb(t) order by name) from propina_private.turnia_booking_tables t where restaurant_id=rid),'[]'::jsonb),
 'bookings',coalesce((select jsonb_agg((to_jsonb(b) - 'request_id' - 'created_by') || jsonb_build_object('table_ids',(select jsonb_agg(a.table_id order by a.table_id) from propina_private.turnia_booking_assignments a where a.restaurant_id=b.restaurant_id and a.booking_id=b.id)) order by starts_at,id) from propina_private.turnia_bookings b where restaurant_id=rid and starts_at<hi and ends_at>lo),'[]'::jsonb));
end;
$fn$;

create or replace function propina_private.turnia_booking_schedule(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-(case when propina_private.turnia_can_manage_menu(rid) then 730 else 1 end) or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then
  return jsonb_build_object('blocks',coalesce((select jsonb_agg(jsonb_build_object(
   'table_id',b.table_id,'starts_at',b.starts_at,'ends_at',b.ends_at) order by b.starts_at)
   from propina_private.turnia_booking_blocks b where b.restaurant_id=rid and b.active
   and b.starts_at<((d+1)::timestamp at time zone 'America/Santiago')
   and b.ends_at>(d::timestamp at time zone 'America/Santiago')),'[]'::jsonb));
 end if;
 return jsonb_build_object('enabled',coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),
 'week',(select jsonb_agg(coalesce(h.windows,'[]'::jsonb) order by i) from generate_series(1,7) i left join propina_private.turnia_booking_hours h on h.restaurant_id=rid and h.weekday=i),
 'special',(select windows from propina_private.turnia_booking_special_days where restaurant_id=rid and service_date=d),
 'blocks',coalesce((select jsonb_agg(to_jsonb(b)-'created_by' order by starts_at) from propina_private.turnia_booking_blocks b where restaurant_id=rid and active and starts_at<((d+1)::timestamp at time zone 'America/Santiago') and ends_at>(d::timestamp at time zone 'America/Santiago')),'[]'::jsonb));
end;
$fn$;

create or replace function propina_private.turnia_booking_mail_day(rid uuid,d date)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare lo timestamptz;hi timestamptz;result jsonb;
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-(case when propina_private.turnia_can_manage_menu(rid) then 730 else 1 end) or d>(now() at time zone 'America/Santiago')::date+365 then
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

create or replace function propina_private.turnia_booking_request_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and requests_enabled),'requests',coalesce((select jsonb_agg(case when propina_private.turnia_can_manage_menu(rid) then to_jsonb(q)-'request_id'-'reviewed_by' else jsonb_build_object('id',q.id,'guest_name',q.guest_name,'email',q.email,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes) end order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and email_verified_at is not null and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$fn$;

create or replace function propina_private.turnia_booking_request_review(rid uuid,qid uuid,accept boolean,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare q record; saved jsonb; selected jsonb;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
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

create or replace function propina_private.turnia_booking_waitlist_add(rid uuid,req uuid,doc jsonb)
returns uuid language plpgsql security definer set search_path='' as $fn$
declare person text:=btrim(doc->>'guest_name');contact text:=btrim(coalesce(doc->>'guest_contact',''));guests integer:=(doc->>'party_size')::integer;lo timestamp:=(doc->>'earliest_local')::timestamp;hi timestamp:=(doc->>'latest_local')::timestamp;minutes integer:=(doc->>'duration_minutes')::integer;result uuid;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
 if req is null or doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>4000 then raise exception 'Solicitud inválida.';end if;
 select id into result from propina_private.turnia_booking_waitlist where restaurant_id=rid and request_id=req;
 if found then return result;end if;
 if person is null or length(person) not between 1 and 100 or length(contact)>200 or guests is null or guests not between 1 and 40 or lo is null or hi is null or hi<lo or hi>lo+interval '6 hours' or lo<(now() at time zone 'America/Santiago')-interval '15 minutes' or lo>(now() at time zone 'America/Santiago')+interval '60 days' or minutes is null or minutes not between 15 and 360 then raise exception 'Revisa los datos de la lista de espera.';end if;
 insert into propina_private.turnia_booking_waitlist(restaurant_id,request_id,guest_name,guest_contact,party_size,earliest_local,latest_local,duration_minutes,created_by,updated_by) values(rid,req,person,contact,guests,lo,hi,minutes,auth.uid(),auth.uid()) returning id into result;
 return result;
end;
$fn$;

create or replace function propina_private.turnia_booking_waitlist_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return coalesce((select jsonb_agg(to_jsonb(q)-'request_id'-'created_by'-'updated_by' order by earliest_local,created_at) from (select * from propina_private.turnia_booking_waitlist where restaurant_id=rid and status in ('waiting','contacted') and latest_local>=(now() at time zone 'America/Santiago')-interval '15 minutes' order by earliest_local,created_at limit 100) q),'[]'::jsonb);
end;
$fn$;

create or replace function propina_private.turnia_booking_waitlist_action(rid uuid,wid uuid,expected integer,action text,local_st timestamp,tids jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare w record;saved jsonb;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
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
