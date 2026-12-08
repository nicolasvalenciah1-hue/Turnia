-- The membership predicate must not inherit restaurant SELECT restrictions.
-- Narrow identity-bound lookup; it grants no restaurant data or general access.
create function propina_private.turnia_can_open_support(rid uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null and exists (
  select 1 from public.propina_access a
  join public.propina_restaurants r on r.id=a.restaurant_id
  join auth.users u on u.id=a.user_id
  where a.user_id=auth.uid() and a.restaurant_id=rid and a.active
    and r.active and r.archived_at is null and u.email_confirmed_at is not null
 );
$$;
revoke all on function propina_private.turnia_can_open_support(uuid) from public,anon;
grant execute on function propina_private.turnia_can_open_support(uuid) to authenticated;
alter policy turnia_support_tickets_create on public.turnia_support_tickets
 with check (created_by=(select auth.uid()) and status='pendiente'
             and propina_private.turnia_can_open_support(restaurant_id));
