-- Keep API signatures and role grants. Move only the authorized implementations.
-- Existing dependencies remain bound to their original function OIDs.
set local lock_timeout = '3s';
do $secure$
declare
  fn record;
  target text;
  args text;
  sig text;
  old_id oid;
  targets constant text[] := array[
    'propina_create_restaurant_with_profile',
    'propina_membership_context',
    'propina_restaurant_business_profile',
    'propina_update_restaurant_business_profile',
    'turnia_create_worker_team',
    'turnia_delete_unused_area',
    'turnia_is_worker_team',
    'turnia_notifications_access',
    'turnia_owner_support_notification_overview',
    'turnia_sandbox_checkout_available',
    'turnia_sandbox_preflight_allowed'
  ];
begin
  if not has_schema_privilege('authenticated','propina_private','USAGE')
     or not has_schema_privilege('service_role','propina_private','USAGE')
     or has_schema_privilege('authenticated','propina_private','CREATE')
     or has_schema_privilege('anon','propina_private','CREATE') then
    raise exception 'Unexpected schema privileges';
  end if;
  foreach target in array targets loop
    select p.oid, p.pronargs, p.provolatile, p.prosecdef, p.proretset,
           pg_get_function_identity_arguments(p.oid) as ident,
           pg_get_function_arguments(p.oid) as params,
           pg_get_function_result(p.oid) as result
      into strict fn from pg_proc p
      where p.pronamespace='public'::regnamespace and p.proname=target and p.prokind='f';
    old_id:=fn.oid;
    if not fn.prosecdef or fn.proretset or fn.result not in ('boolean','uuid','jsonb')
       or fn.provolatile not in ('s','v') or has_function_privilege('anon',old_id,'EXECUTE')
       or not has_function_privilege('authenticated',old_id,'EXECUTE') then
      raise exception 'Unexpected API contract for %',target;
    end if;
    sig:=format('%I(%s)',target,fn.ident);
    select coalesce(string_agg('$'||i::text,', ' order by i),'') into args
      from generate_series(1,fn.pronargs) i;
    execute format('alter function public.%s set schema propina_private',sig);
    execute format('create function public.%I(%s) returns %s language sql %s security invoker set search_path = %L as %L',
      target,fn.params,fn.result,case fn.provolatile when 's' then 'stable' else 'volatile' end,'',
      format('select propina_private.%I(%s)',target,args));
    execute format('revoke all on function public.%s from public, anon, authenticated, service_role',sig);
    execute format('grant execute on function public.%s to authenticated',sig);
    if has_function_privilege('service_role',old_id,'EXECUTE') then
      execute format('grant execute on function public.%s to service_role',sig);
    end if;
    if not exists(select 1 from pg_proc p where p.pronamespace='public'::regnamespace
      and p.proname=target and not p.prosecdef and pg_get_function_arguments(p.oid)=fn.params
      and pg_get_function_result(p.oid)=fn.result and has_function_privilege('authenticated',p.oid,'EXECUTE')
      and not has_function_privilege('anon',p.oid,'EXECUTE')) then
      raise exception 'Failed contract check for %',target;
    end if;
  end loop;
end $secure$;
notify pgrst, 'reload schema';
