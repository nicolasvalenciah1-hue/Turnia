-- Layout data only. The agenda already reads the authorized room/table rows.
alter table propina_private.turnia_booking_rooms
 add column plan_revision integer not null default 0,
 add column floor_plan jsonb not null default '{"cols":6,"rows":4,"marks":{}}';
alter table propina_private.turnia_booking_tables
 add column plan_shape text check(plan_shape in ('round','square','long','tall'));

-- A legacy client can still use the six-column grid before a layout is saved.
create function propina_private.check_room_plan_slot() returns trigger
language plpgsql set search_path='' as $$
declare doc jsonb; rev integer;
begin
 if new.floor_slot is null or new.floor_slot is not distinct from old.floor_slot then return new;end if;
 select floor_plan,plan_revision into doc,rev from propina_private.turnia_booking_rooms
 where restaurant_id=new.restaurant_id and id=new.room_id;
 if rev>0 and (new.floor_slot>(doc->>'cols')::int*(doc->>'rows')::int or
    (doc->'marks') ? (new.floor_slot::text)) then
  raise exception 'Esa posición no está disponible en este plano.';
 end if;
 return new;
end $$;
revoke all on function propina_private.check_room_plan_slot() from public,anon,authenticated;
create trigger turnia_validate_room_slot before update of floor_slot on propina_private.turnia_booking_tables
 for each row execute function propina_private.check_room_plan_slot();

create function propina_private.turnia_plan_save(rid uuid,room uuid,expected integer,doc jsonb,items jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare next_rev integer; width int; height int; size int; entry jsonb; ref text;
begin
 perform propina_private.turnia_booking_lock(rid);
 select plan_revision+1 into next_rev from propina_private.turnia_booking_rooms
  where restaurant_id=rid and id=room and active and plan_revision=expected for update;
 if not found then raise exception 'El salón cambió. Actualiza la agenda.' using errcode='PT409'; end if;
 if jsonb_typeof(doc) is distinct from 'object' or jsonb_typeof(items) is distinct from 'array'
    or octet_length(doc::text)>12000 or octet_length(items::text)>262144 then
  raise exception 'Plano inválido.' using errcode='22023';end if;
 if (doc - array['cols','rows','marks']) <> '{}'::jsonb or jsonb_typeof(doc->'marks') is distinct from 'object'
  or jsonb_typeof(doc->'cols') is distinct from 'number' or jsonb_typeof(doc->'rows') is distinct from 'number'
  or doc->>'cols' !~ '^[0-9]{1,2}$' or doc->>'rows' !~ '^[0-9]{1,2}$' then raise exception 'Revisa las dimensiones del plano.';end if;
 width:=(doc->>'cols')::int; height:=(doc->>'rows')::int; size:=width*height;
 if width not between 3 and 12 or height not between 3 and 24 or size>144 then raise exception 'Tamaño de plano inválido.';end if;
 for ref,entry in select key,value from jsonb_each(doc->'marks') loop
  if ref !~ '^[1-9][0-9]{0,2}$' or ref::int>size or jsonb_typeof(entry)<>'string'
     or (entry #>> '{}') not in ('door','bar','kitchen','wc','wall','plant','cash','exit','stairs') then
    raise exception 'Elemento de plano inválido.';end if;
 end loop;
 for entry in select value from jsonb_array_elements(items) loop
  if jsonb_typeof(entry) is distinct from 'object' or not (entry ?& array['id','revision','slot','shape'])
     or coalesce(entry->>'shape','') not in ('round','square','long','tall')
     or jsonb_typeof(entry->'revision') is distinct from 'number'
     or (entry->'slot'<>'null'::jsonb and (jsonb_typeof(entry->'slot')<>'number' or entry->>'slot' !~ '^[1-9][0-9]{0,2}$'
        or (entry->>'slot')::int>size or (doc->'marks') ? (entry->>'slot'))) then
    raise exception 'Mesa o posición inválida.';end if;
 end loop;
 if exists(select 1 from jsonb_array_elements(items) x where x->>'slot' is not null group by x->>'slot' having count(*)>1) then
    raise exception 'Hay dos mesas en la misma posición.';end if;
 -- All active tables must still belong to this exact room, without omissions or duplicates.
 if (select jsonb_object_agg(id::text,floor_revision) from propina_private.turnia_booking_tables
     where restaurant_id=rid and room_id=room and active) is distinct from
    (select jsonb_object_agg(x->>'id',x->'revision') from jsonb_array_elements(items) x)
    or jsonb_array_length(items)<>(select count(distinct x->>'id') from jsonb_array_elements(items) x)
    or jsonb_array_length(items)=0 then
    raise exception 'Las mesas cambiaron. Actualiza la agenda.' using errcode='PT409';end if;
 update propina_private.turnia_booking_rooms set floor_plan=doc,plan_revision=next_rev where restaurant_id=rid and id=room;
 -- Clear moved slots first to allow swaps under the existing unique constraint.
 update propina_private.turnia_booking_tables t set floor_slot=null
 from jsonb_to_recordset(items) x(id uuid,slot integer)
 where t.restaurant_id=rid and t.room_id=room and t.active and t.id=x.id
 and t.floor_slot is not null and t.floor_slot is distinct from x.slot;
 update propina_private.turnia_booking_tables t set floor_slot=x.slot,plan_shape=x.shape
 from jsonb_to_recordset(items) x(id uuid,slot integer,shape text)
 where t.restaurant_id=rid and t.room_id=room and t.active and t.id=x.id
 and (t.floor_slot is distinct from x.slot or t.plan_shape is distinct from x.shape);
 return next_rev;
end $$;
create function public.turnia_plan_save(p_restaurant uuid,p_room uuid,p_revision integer,p_plan jsonb,p_tables jsonb)
returns integer language sql security invoker set search_path='' as $$
 select propina_private.turnia_plan_save(p_restaurant,p_room,p_revision,p_plan,p_tables)
$$;
revoke all on function public.turnia_plan_save(uuid,uuid,integer,jsonb,jsonb),propina_private.turnia_plan_save(uuid,uuid,integer,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.turnia_plan_save(uuid,uuid,integer,jsonb,jsonb),propina_private.turnia_plan_save(uuid,uuid,integer,jsonb,jsonb) to authenticated;
