-- Non-binding inquiries. No membership, pricing, payment or mail changes.
create table propina_private.turnia_membership_requests(
  id uuid primary key,
  restaurant_id uuid not null references public.propina_restaurants(id),
  requester uuid not null,
  choice text not null check(choice in ('renew','essential','growth','pro')),
  status text not null default 'pending' check(status in ('pending','review','answered','withdrawn')),
  response text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check(case when status='answered' then response is not null and char_length(btrim(response)) between 5 and 500
        else response is null end)
);
alter table propina_private.turnia_membership_requests enable row level security;
revoke all on propina_private.turnia_membership_requests from public,anon,authenticated,service_role;
create unique index turnia_one_open_membership_request
  on propina_private.turnia_membership_requests(restaurant_id,requester) where status in ('pending','review');
create index turnia_membership_requests_by_local
  on propina_private.turnia_membership_requests(restaurant_id,requester,created_at desc);
create index turnia_membership_requests_by_status
  on propina_private.turnia_membership_requests(status,updated_at desc);

create function propina_private.turnia_membership_requests(
 p_restaurant uuid,p_action text,p_id uuid,p_value text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor_id uuid:=auth.uid();
 central boolean:=p_restaurant is null;
 row_data propina_private.turnia_membership_requests;
 result jsonb;
begin
 if actor_id is null or p_action is null then
   raise exception 'Sin permiso.' using errcode='42501';
 end if;
 if central then
   if not coalesce(propina_private.is_turnia_notification_owner(),false)
      or p_action not in ('list','review','answer') then
     raise exception 'Sin permiso.' using errcode='42501';
   end if;
 else
   if p_action not in ('list','request','withdraw') then
     raise exception 'Sin permiso.' using errcode='42501';
   end if;
   perform 1 from public.propina_restaurants r
     join public.propina_access a on a.restaurant_id=r.id and a.user_id=actor_id
     where r.id=p_restaurant and r.owner_id=actor_id and a.role='owner' and a.active
       and r.active and r.archived_at is null
       and not exists(select 1 from propina_private.turnia_worker_teams w where w.restaurant_id=r.id)
     for share of r,a;
   if not found then raise exception 'Sin permiso.' using errcode='42501'; end if;
 end if;
 if p_action='list' then
   with permitted as (
     select q.id,q.choice,q.status,q.response,q.created_at,q.updated_at,r.name as restaurant
     from propina_private.turnia_membership_requests q
     join public.propina_restaurants r on r.id=q.restaurant_id and r.owner_id=q.requester
     where central or (q.restaurant_id=p_restaurant and q.requester=actor_id)
   ), visible as (
     select * from permitted where status in ('pending','review')
     union all
     (select * from permitted where status in ('answered','withdrawn')
      order by updated_at desc,id limit case when central then 20 else 5 end)
   )
   select coalesce(jsonb_agg(to_jsonb(v) order by (v.status in ('pending','review')) desc,
     case when v.status in ('pending','review') then v.created_at end asc,v.updated_at desc,v.id),'[]'::jsonb)
     into result from visible v;
   return result;
 end if;
 if p_id is null then raise exception 'Falta la referencia.'; end if;
 if p_action='request' then
   if p_value is null or p_value not in ('renew','essential','growth','pro') then
     raise exception 'Selecciona una opción válida.';
   end if;
   insert into propina_private.turnia_membership_requests(id,restaurant_id,requester,choice)
     values(p_id,p_restaurant,actor_id,p_value)
     on conflict do nothing returning * into row_data;
   if not found then
     select * into row_data from propina_private.turnia_membership_requests
       where id=p_id and restaurant_id=p_restaurant and requester=actor_id and choice=p_value;
     if not found then raise exception 'Actualiza tus solicitudes antes de volver a enviar.' using errcode='P0001'; end if;
     return jsonb_build_object('id',row_data.id,'status',row_data.status);
   end if;
 else
   if p_action='answer' and (p_value is null or char_length(btrim(p_value)) not between 5 and 500) then
     raise exception 'La respuesta debe tener entre 5 y 500 caracteres.';
   end if;
   update propina_private.turnia_membership_requests q
     set status=case p_action when 'withdraw' then 'withdrawn' when 'review' then 'review' else 'answered' end,
       updated_at=clock_timestamp(),response=case when p_action='answer' then btrim(p_value) end
     where q.id=p_id and q.status in ('pending','review') and (p_action<>'review' or q.status='pending')
       and (central or (q.restaurant_id=p_restaurant and q.requester=actor_id))
       and exists(select 1 from public.propina_restaurants r where r.id=q.restaurant_id and r.owner_id=q.requester)
     returning q.* into row_data;
   if not found then raise exception 'Solicitud no disponible o ya atendida. Actualiza la lista.'; end if;
 end if;
 insert into propina_private.access_audit(actor,action,target,details)
   values(actor_id,'membership_request_'||p_action,row_data.id,
     jsonb_build_object('restaurant',row_data.restaurant_id,'status',row_data.status));
 return jsonb_build_object('id',row_data.id,'status',row_data.status);
end $$;

create function public.turnia_membership_requests(
 p_restaurant uuid,p_action text,p_id uuid default null,p_value text default null
) returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_membership_requests(p_restaurant,p_action,p_id,p_value)
$$;
revoke all on function public.turnia_membership_requests(uuid,text,uuid,text),
 propina_private.turnia_membership_requests(uuid,text,uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.turnia_membership_requests(uuid,text,uuid,text),
 propina_private.turnia_membership_requests(uuid,text,uuid,text) to authenticated;
