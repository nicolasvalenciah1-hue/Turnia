-- Missing public reader capability, copied from the existing menu migration.
create schema turnia_menu_public;
revoke all on schema turnia_menu_public from public;
grant usage on schema turnia_menu_public to anon,authenticated;
create function turnia_menu_public.read_menu(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select (m.published-'categories') || jsonb_build_object('categories',
  coalesce((select jsonb_agg((c.value-'items'-'visible')||jsonb_build_object('items',
   (select coalesce(jsonb_agg(i.value-'visible' order by i.ord),'[]') from jsonb_array_elements(c.value->'items') with ordinality i(value,ord) where (i.value->>'visible')::boolean)) order by c.ord)
   from jsonb_array_elements(m.published->'categories') with ordinality c(value,ord)
   where (c.value->>'visible')::boolean and exists(select 1 from jsonb_array_elements(c.value->'items') i where (i->>'visible')::boolean)),'[]'))
 from propina_private.turnia_menus m join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;
revoke all on function turnia_menu_public.read_menu(uuid) from public;
grant execute on function turnia_menu_public.read_menu(uuid) to anon,authenticated;
