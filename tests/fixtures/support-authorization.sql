-- Authorization definitions inspected in production on 2026-12-08.
-- Schema and identities below are synthetic; no customer records are included.
create role anon; create role authenticated;
create schema auth; create schema propina_private;
grant usage on schema public,auth to anon,authenticated;
grant usage on schema propina_private to authenticated;
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
create table auth.users(id uuid primary key,email_confirmed_at timestamptz);
create table public.propina_restaurants(id uuid primary key,owner_id uuid,active boolean default true,archived_at timestamptz);
create table public.propina_access(user_id uuid,restaurant_id uuid,role text,active boolean default true,worker_id uuid,read_scope text default 'shared');
create table propina_private.platform_admins(user_id uuid primary key,active boolean default true);
CREATE OR REPLACE FUNCTION propina_private.is_platform_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from propina_private.platform_admins where user_id=auth.uid() and active)
$function$
;
CREATE OR REPLACE FUNCTION propina_private.can_read_restaurant(rid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select propina_private.is_platform_admin() or exists(
  select 1 from public.propina_access a join public.propina_restaurants r on r.id=a.restaurant_id
  where a.user_id=auth.uid() and a.restaurant_id=rid and a.active and r.active
    and (a.role in ('owner','admin') or a.read_scope='shared'))
$function$
;
CREATE OR REPLACE FUNCTION propina_private.can_edit_restaurant(target_restaurant uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT (SELECT auth.uid()) IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.propina_restaurants r
      WHERE r.id = target_restaurant AND r.active
        AND (
          propina_private.is_platform_admin()
          OR EXISTS (
            SELECT 1 FROM public.propina_access a
            WHERE a.restaurant_id = r.id
              AND a.user_id = (SELECT auth.uid())
              AND a.active
              AND a.role IN ('owner', 'admin')
          )
        )
    )
$function$
;
alter table public.propina_restaurants enable row level security;
alter table public.propina_access enable row level security;
grant select on public.propina_restaurants,public.propina_access to authenticated;
create policy propina_restaurant_read on public.propina_restaurants for select to authenticated using(propina_private.can_read_restaurant(id));
create policy propina_access_read on public.propina_access for select to authenticated using((select auth.uid())=user_id or propina_private.is_platform_admin());
create table public.propina_day_settlements(restaurant_id uuid,worker_id uuid,calculated_clp bigint);
alter table public.propina_day_settlements enable row level security;
grant select on public.propina_day_settlements to authenticated;
create policy settlement_snapshot_read on public.propina_day_settlements for select to authenticated using(propina_private.can_read_restaurant(restaurant_id));

