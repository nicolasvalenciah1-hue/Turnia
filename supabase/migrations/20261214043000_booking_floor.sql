-- Positions belong to a room. NULL keeps existing tables off the grid until positioned.
alter table propina_private.turnia_booking_tables
 add column floor_slot integer check (floor_slot between 1 and 144),
 add column floor_revision integer not null default 0,
 add constraint turnia_room_position unique (restaurant_id,room_id,floor_slot);

create function propina_private.reset_floor_position() returns trigger
language plpgsql set search_path='' as $$
begin
 if new.room_id is distinct from old.room_id or not new.active then
   new.floor_slot:=null;
 end if;
 if new.room_id is distinct from old.room_id or new.active is distinct from old.active
    or new.floor_slot is distinct from old.floor_slot then
   new.floor_revision:=old.floor_revision+1;
 end if;
 return new;
end $$;
revoke all on function propina_private.reset_floor_position() from public,anon,authenticated;
create trigger turnia_reset_floor before update of room_id,active,floor_slot
 on propina_private.turnia_booking_tables for each row execute function propina_private.reset_floor_position();

create function propina_private.turnia_floor_move(rid uuid,room uuid,tid uuid,expected integer,slot integer)
returns integer language plpgsql security definer set search_path='' as $$
declare result integer;
begin
 perform propina_private.turnia_booking_lock(rid);
 if slot is not null and slot not between 1 and 144 then raise exception 'Posición de mesa inválida.'; end if;
 update propina_private.turnia_booking_tables t set floor_slot=slot
 where t.restaurant_id=rid and t.room_id=room and t.id=tid and t.active and t.floor_revision=expected
 and exists(select 1 from propina_private.turnia_booking_rooms r where r.restaurant_id=rid and r.id=room and r.active)
 returning floor_revision into result;
 if result is null then raise exception 'Mesa desactualizada. Actualiza la agenda.'; end if;
 return result;
exception when unique_violation then raise exception 'Otra mesa ocupa esa posición. Actualiza la agenda.';
end $$;
create function public.turnia_floor_move(p_restaurant uuid,p_room uuid,p_table uuid,p_revision integer,p_slot integer)
returns integer language sql security invoker set search_path='' as $$
 select propina_private.turnia_floor_move(p_restaurant,p_room,p_table,p_revision,p_slot)
$$;
revoke all on function public.turnia_floor_move(uuid,uuid,uuid,integer,integer),propina_private.turnia_floor_move(uuid,uuid,uuid,integer,integer) from public,anon;
grant execute on function public.turnia_floor_move(uuid,uuid,uuid,integer,integer),propina_private.turnia_floor_move(uuid,uuid,uuid,integer,integer) to authenticated;
