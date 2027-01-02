alter table propina_private.turnia_booking_settings add column grace_minutes integer not null default 0 check(grace_minutes between 0 and 120);

create function propina_private.turnia_guard_arrival() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status='no_show' and old.status='confirmed' and now()<old.starts_at+
  coalesce((select grace_minutes from propina_private.turnia_booking_settings where restaurant_id=old.restaurant_id),0)*interval '1 minute'
 then raise exception 'Aún no termina la tolerancia de llegada.'; end if;
 return new;
end $$;
revoke all on function propina_private.turnia_guard_arrival() from public,anon,authenticated,service_role;
create trigger turnia_guard_arrival before update of status on propina_private.turnia_bookings for each row execute function propina_private.turnia_guard_arrival();

create function propina_private.turnia_service_board(rid uuid,minutes integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare st timestamptz:=date_trunc('minute',now())+interval '1 minute'; result jsonb;
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if minutes is not null then
  perform propina_private.turnia_booking_lock(rid);
  insert into propina_private.turnia_booking_settings(restaurant_id,grace_minutes) values(rid,minutes)
  on conflict(restaurant_id) do update set grace_minutes=excluded.grace_minutes;
 end if;
 with desks as (
  select t.id,t.name,t.capacity,r.name room from propina_private.turnia_booking_tables t
  join propina_private.turnia_booking_rooms r on r.restaurant_id=t.restaurant_id and r.id=t.room_id
  where t.restaurant_id=rid and t.active and r.active
 ), spans as (
  select a.table_id,b.starts_at s,b.ends_at e,case when b.status='seated' then 'busy' else 'held' end kind
  from propina_private.turnia_booking_assignments a join propina_private.turnia_bookings b on b.id=a.booking_id and b.restaurant_id=a.restaurant_id
  where a.restaurant_id=rid and (b.status='seated' or (b.status in ('pending','confirmed') and b.ends_at>now()))
  union all select table_id,starts_at,ends_at,'blocked' from propina_private.turnia_booking_blocks where restaurant_id=rid and active and ends_at>now()
  union all select web_table_id,local_start at time zone 'America/Santiago',(local_start at time zone 'America/Santiago')+duration_minutes*interval '1 minute','held'
  from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and expires_at>now() and web_table_id is not null
 ), live as (
  select d.*,coalesce(x.kind,'free') state,x.e until_time from desks d left join lateral (
   select kind,e from spans where (table_id=d.id or table_id is null) and (kind='busy' or (s<=now() and e>now()))
   order by case kind when 'busy' then 1 when 'blocked' then 2 else 3 end,e limit 1
  ) x on true
 ), offers as (
  select w.id,w.guest_name,w.party_size,t.room,t.name,st at time zone 'America/Santiago' local_start,t.id table_id,w.created_at
  from propina_private.turnia_booking_waitlist w cross join lateral (
   select * from live d where d.capacity>=w.party_size and d.state='free'
   and not exists(select 1 from spans where (table_id=d.id or table_id is null) and s<st+w.duration_minutes*interval '1 minute' and e>st)
   order by d.capacity,d.name,d.id limit 1
  ) t where w.restaurant_id=rid and w.status='waiting' and (st at time zone 'America/Santiago') between w.earliest_local and w.latest_local
  and (not coalesce((select hours_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false)
    or propina_private.turnia_booking_in_hours(rid,st,st+w.duration_minutes*interval '1 minute'))
 )
 select jsonb_build_object('now',now(),'grace',coalesce((select grace_minutes from propina_private.turnia_booking_settings where restaurant_id=rid),0),
 'tables',coalesce((select jsonb_agg(l) from live l),'[]'::jsonb),
 'offers',coalesce((select jsonb_agg(o order by o.created_at) from (select distinct on (table_id) * from offers order by table_id,created_at,id) o),'[]'::jsonb)) into result;
 return result;
end $$;
create function public.turnia_service_board(p_restaurant uuid,p_grace integer default null) returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_service_board(p_restaurant,p_grace)
$$;
revoke all on function public.turnia_service_board(uuid,integer),propina_private.turnia_service_board(uuid,integer) from public,anon,service_role;
grant execute on function public.turnia_service_board(uuid,integer),propina_private.turnia_service_board(uuid,integer) to authenticated;
