-- Keep the PostgREST contract while moving privileged code outside exposed schemas.
-- ALTER ... SET SCHEMA preserves the implementation, its owner, checks and ACL.
-- Both existing callers already have USAGE on propina_private. No schema grants.

alter function public.propina_create_restaurant_with_profile(text, jsonb) set schema propina_private;
create function public.propina_create_restaurant_with_profile(restaurant_name text, profile jsonb) returns uuid
language sql volatile security invoker set search_path='' as $$
  select propina_private.propina_create_restaurant_with_profile($1, $2)
$$;
revoke all on function public.propina_create_restaurant_with_profile(text, jsonb) from public,anon,authenticated,service_role;
grant execute on function public.propina_create_restaurant_with_profile(text, jsonb) to authenticated,service_role;

alter function public.propina_restaurant_business_profile(uuid) set schema propina_private;
create function public.propina_restaurant_business_profile(rid uuid) returns jsonb
language sql volatile security invoker set search_path='' as $$
  select propina_private.propina_restaurant_business_profile($1)
$$;
revoke all on function public.propina_restaurant_business_profile(uuid) from public,anon,authenticated,service_role;
grant execute on function public.propina_restaurant_business_profile(uuid) to authenticated,service_role;

alter function public.propina_update_restaurant_business_profile(uuid, text, jsonb) set schema propina_private;
create function public.propina_update_restaurant_business_profile(rid uuid, restaurant_name text, profile jsonb) returns jsonb
language sql volatile security invoker set search_path='' as $$
  select propina_private.propina_update_restaurant_business_profile($1, $2, $3)
$$;
revoke all on function public.propina_update_restaurant_business_profile(uuid, text, jsonb) from public,anon,authenticated,service_role;
grant execute on function public.propina_update_restaurant_business_profile(uuid, text, jsonb) to authenticated,service_role;

alter function public.turnia_create_worker_team(text) set schema propina_private;
create function public.turnia_create_worker_team(team_name text) returns uuid
language sql volatile security invoker set search_path='' as $$
  select propina_private.turnia_create_worker_team($1)
$$;
revoke all on function public.turnia_create_worker_team(text) from public,anon,authenticated,service_role;
grant execute on function public.turnia_create_worker_team(text) to authenticated,service_role;

alter function public.turnia_delete_unused_area(uuid, uuid) set schema propina_private;
create function public.turnia_delete_unused_area(p_area_id uuid, p_destination_area_id uuid DEFAULT NULL::uuid) returns jsonb
language sql volatile security invoker set search_path='' as $$
  select propina_private.turnia_delete_unused_area($1, $2)
$$;
revoke all on function public.turnia_delete_unused_area(uuid, uuid) from public,anon,authenticated,service_role;
grant execute on function public.turnia_delete_unused_area(uuid, uuid) to authenticated,service_role;

alter function public.turnia_is_worker_team(uuid) set schema propina_private;
create function public.turnia_is_worker_team(p_workspace_id uuid) returns boolean
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_is_worker_team($1)
$$;
revoke all on function public.turnia_is_worker_team(uuid) from public,anon,authenticated,service_role;
grant execute on function public.turnia_is_worker_team(uuid) to authenticated,service_role;

alter function public.turnia_notifications_access() set schema propina_private;
create function public.turnia_notifications_access() returns boolean
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_notifications_access()
$$;
revoke all on function public.turnia_notifications_access() from public,anon,authenticated,service_role;
grant execute on function public.turnia_notifications_access() to authenticated,service_role;

alter function public.turnia_owner_support_notification_overview() set schema propina_private;
create function public.turnia_owner_support_notification_overview() returns jsonb
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_owner_support_notification_overview()
$$;
revoke all on function public.turnia_owner_support_notification_overview() from public,anon,authenticated,service_role;
grant execute on function public.turnia_owner_support_notification_overview() to authenticated,service_role;

alter function public.turnia_sandbox_checkout_available() set schema propina_private;
create function public.turnia_sandbox_checkout_available() returns boolean
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_sandbox_checkout_available()
$$;
revoke all on function public.turnia_sandbox_checkout_available() from public,anon,authenticated,service_role;
grant execute on function public.turnia_sandbox_checkout_available() to authenticated,service_role;

alter function public.turnia_sandbox_preflight_allowed() set schema propina_private;
create function public.turnia_sandbox_preflight_allowed() returns boolean
language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_sandbox_preflight_allowed()
$$;
revoke all on function public.turnia_sandbox_preflight_allowed() from public,anon,authenticated,service_role;
grant execute on function public.turnia_sandbox_preflight_allowed() to authenticated,service_role;

notify pgrst,'reload schema';
