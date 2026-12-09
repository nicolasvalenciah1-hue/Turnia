-- Relevant production schema snapshot, inspected 2026-12-08. No customer data.

-- Auth identity is simulated locally; this is not a full Supabase restoration.

create role anon; create role authenticated; create schema auth; create schema propina_private;

grant usage on schema public,auth to anon,authenticated; grant usage on schema propina_private to authenticated;

create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;

create table auth.users(id uuid primary key,email_confirmed_at timestamptz);

create table propina_private.day_settlement_history (
 id uuid default gen_random_uuid() not null,
 day_id uuid not null,
 restaurant_id uuid not null,
 recorded_at timestamp with time zone default now() not null,
 change_kind text not null,
 actor uuid,
 previous_amount_clp bigint not null,
 previous_total_clp bigint not null,
 previous_rows jsonb not null
);

create table propina_private.platform_admins (
 user_id uuid not null,
 active boolean default true not null
);

create table public.propina_access (
 user_id uuid not null,
 restaurant_id uuid not null,
 role text not null,
 active boolean default true not null,
 worker_id uuid,
 read_scope text default 'shared'::text not null
);

create table public.propina_areas (
 id uuid default gen_random_uuid() not null,
 restaurant_id uuid not null,
 name text not null,
 percentage numeric not null
);

create table public.propina_day_settlements (
 day_id uuid not null,
 restaurant_id uuid not null,
 work_date date not null,
 area_id uuid not null,
 area_name text not null,
 percentage numeric not null,
 worker_id uuid not null,
 worker_name text not null,
 hours numeric not null,
 calculated_clp bigint not null,
 fixed_at timestamp with time zone default now() not null
);

create table public.propina_days (
 id uuid default gen_random_uuid() not null,
 restaurant_id uuid not null,
 work_date date not null,
 amount_clp bigint not null,
 hours_per_shift numeric default 8 not null
);

create table public.propina_flex_shifts (
 id uuid default gen_random_uuid() not null,
 restaurant_id uuid not null,
 work_date date not null,
 shift_code text not null,
 amount_clp bigint not null,
 rules jsonb not null,
 entries jsonb not null,
 changed_by uuid not null,
 updated_at timestamp with time zone default now() not null
);

create table public.propina_restaurants (
 id uuid default gen_random_uuid() not null,
 owner_id uuid not null,
 name text not null,
 active boolean default true not null,
 created_at timestamp with time zone default now() not null,
 archived_at timestamp with time zone,
 archived_prior_active boolean
);

create table public.propina_shifts (
 id uuid default gen_random_uuid() not null,
 restaurant_id uuid not null,
 day_id uuid not null,
 worker_id uuid not null,
 hours numeric not null,
 participation numeric default 1 not null,
 note text default ''::text not null,
 agreed boolean default false not null
);

create table public.propina_workers (
 id uuid default gen_random_uuid() not null,
 restaurant_id uuid not null,
 area_id uuid not null,
 name text not null,
 active boolean default true not null
);

alter table public.propina_access add constraint propina_access_pkey PRIMARY KEY (user_id, restaurant_id);

alter table public.propina_access add constraint propina_access_read_scope_check CHECK ((read_scope = ANY (ARRAY['personal'::text, 'shared'::text])));

alter table public.propina_access add constraint propina_access_role_check CHECK ((role = ANY (ARRAY['owner'::text, 'admin'::text, 'viewer'::text])));

alter table public.propina_areas add constraint area_percentage_valid CHECK (((percentage >= (0)::numeric) AND (percentage <= (100)::numeric)));

alter table public.propina_areas add constraint areas_pair_unique UNIQUE (id, restaurant_id);

alter table public.propina_areas add constraint propina_areas_percentage_check CHECK (((percentage >= (0)::numeric) AND (percentage <= (100)::numeric)));

alter table public.propina_areas add constraint propina_areas_pkey PRIMARY KEY (id);

alter table public.propina_day_settlements add constraint propina_day_settlements_calculated_clp_check CHECK ((calculated_clp >= 0));

alter table public.propina_day_settlements add constraint propina_day_settlements_pkey PRIMARY KEY (day_id, worker_id);

alter table public.propina_days add constraint days_pair_unique UNIQUE (id, restaurant_id);

alter table public.propina_days add constraint propina_days_amount_clp_check CHECK ((amount_clp >= 0));

alter table public.propina_days add constraint propina_days_hours_per_shift_check CHECK ((hours_per_shift > (0)::numeric));

alter table public.propina_days add constraint propina_days_pkey PRIMARY KEY (id);

alter table public.propina_days add constraint propina_days_restaurant_id_work_date_key UNIQUE (restaurant_id, work_date);

alter table public.propina_flex_shifts add constraint propina_flex_shifts_amount_clp_check CHECK (((amount_clp >= 0) AND (amount_clp <= '1000000000000'::bigint)));

alter table public.propina_flex_shifts add constraint propina_flex_shifts_entries_check CHECK ((jsonb_typeof(entries) = 'array'::text));

alter table public.propina_flex_shifts add constraint propina_flex_shifts_pkey PRIMARY KEY (id);

alter table public.propina_flex_shifts add constraint propina_flex_shifts_restaurant_id_work_date_shift_code_key UNIQUE (restaurant_id, work_date, shift_code);

alter table public.propina_flex_shifts add constraint propina_flex_shifts_rules_check CHECK ((jsonb_typeof(rules) = 'array'::text));

alter table public.propina_flex_shifts add constraint propina_flex_shifts_shift_code_check CHECK ((shift_code = ANY (ARRAY['AM'::text, 'PM'::text])));

alter table public.propina_restaurants add constraint propina_restaurants_name_check CHECK (((length(TRIM(BOTH FROM name)) >= 1) AND (length(TRIM(BOTH FROM name)) <= 80)));

alter table public.propina_restaurants add constraint propina_restaurants_pkey PRIMARY KEY (id);

alter table public.propina_shifts add constraint propina_shifts_day_id_worker_id_key UNIQUE (day_id, worker_id);

alter table public.propina_shifts add constraint propina_shifts_hours_check CHECK ((hours > (0)::numeric));

alter table public.propina_shifts add constraint propina_shifts_participation_agreement CHECK ((((participation >= 0.01) AND (participation <= (2)::numeric)) AND (char_length(note) <= 300) AND ((participation = (1)::numeric) OR (agreed AND ((char_length(btrim(note)) >= 10) AND (char_length(btrim(note)) <= 300))))));

alter table public.propina_shifts add constraint propina_shifts_pkey PRIMARY KEY (id);

alter table public.propina_shifts add constraint shift_hours_valid CHECK ((hours <= (24)::numeric));

alter table public.propina_workers add constraint propina_workers_pkey PRIMARY KEY (id);

alter table public.propina_workers add constraint workers_pair_unique UNIQUE (id, restaurant_id);

alter table propina_private.day_settlement_history add constraint day_settlement_history_change_kind_check CHECK ((change_kind = ANY (ARRAY['rounding_normalization'::text, 'explicit_revision'::text])));

alter table propina_private.day_settlement_history add constraint day_settlement_history_pkey PRIMARY KEY (id);

alter table propina_private.platform_admins add constraint platform_admins_pkey PRIMARY KEY (user_id);

alter table public.propina_access add constraint access_worker_same_restaurant FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table public.propina_access add constraint propina_access_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_access add constraint propina_access_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id);

alter table public.propina_areas add constraint propina_areas_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_day_settlements add constraint propina_day_settlements_day_id_fkey FOREIGN KEY (day_id) REFERENCES propina_days(id) ON DELETE RESTRICT;

alter table public.propina_day_settlements add constraint propina_day_settlements_day_id_restaurant_id_fkey FOREIGN KEY (day_id, restaurant_id) REFERENCES propina_days(id, restaurant_id);

alter table public.propina_day_settlements add constraint propina_day_settlements_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table public.propina_days add constraint propina_days_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_flex_shifts add constraint propina_flex_shifts_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES auth.users(id);

alter table public.propina_flex_shifts add constraint propina_flex_shifts_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_restaurants add constraint propina_restaurants_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id);

alter table public.propina_shifts add constraint propina_shifts_day_id_fkey FOREIGN KEY (day_id) REFERENCES propina_days(id);

alter table public.propina_shifts add constraint propina_shifts_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_shifts add constraint propina_shifts_worker_id_fkey FOREIGN KEY (worker_id) REFERENCES propina_workers(id);

alter table public.propina_shifts add constraint shift_day_same_restaurant FOREIGN KEY (day_id, restaurant_id) REFERENCES propina_days(id, restaurant_id);

alter table public.propina_shifts add constraint shift_worker_same_restaurant FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table public.propina_workers add constraint propina_workers_area_id_fkey FOREIGN KEY (area_id) REFERENCES propina_areas(id);

alter table public.propina_workers add constraint propina_workers_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table public.propina_workers add constraint worker_area_same_restaurant FOREIGN KEY (area_id, restaurant_id) REFERENCES propina_areas(id, restaurant_id);

alter table propina_private.day_settlement_history add constraint day_settlement_history_day_id_fkey FOREIGN KEY (day_id) REFERENCES propina_days(id) ON DELETE RESTRICT;

alter table propina_private.day_settlement_history add constraint day_settlement_history_restaurant_id_fkey FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table propina_private.platform_admins add constraint platform_admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE OR REPLACE FUNCTION propina_private.is_platform_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from propina_private.platform_admins where user_id=auth.uid() and active)
$function$
;

CREATE OR REPLACE FUNCTION propina_private.is_restaurant_owner(rid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select auth.uid()) is not null and exists(select 1 from public.propina_restaurants r
 join public.propina_access a on a.restaurant_id=r.id where r.id=rid and r.active and a.active
 and a.user_id=(select auth.uid()) and a.role='owner' and r.owner_id=(select auth.uid()))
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

create view public.propina_daily_distribution_live with (security_invoker=true) as  WITH attendees AS (
         SELECT d.id AS day_id,
            d.restaurant_id,
            d.work_date,
            d.amount_clp,
            a.id AS area_id,
            a.name AS area_name,
            a.percentage,
            w.id AS worker_id,
            w.name AS worker_name,
            s.hours,
            s.hours * s.participation AS effective_weight,
            sum(s.hours * s.participation) OVER (PARTITION BY d.id, a.id) AS area_weight
           FROM propina_days d
             JOIN propina_shifts s ON s.day_id = d.id AND s.restaurant_id = d.restaurant_id
             JOIN propina_workers w ON w.id = s.worker_id AND w.restaurant_id = d.restaurant_id
             JOIN propina_areas a ON a.id = w.area_id AND a.restaurant_id = d.restaurant_id
        ), area_quotas AS (
         SELECT attendees.day_id,
            attendees.restaurant_id,
            attendees.work_date,
            attendees.amount_clp,
            attendees.area_id,
            attendees.area_name,
            attendees.percentage,
            attendees.amount_clp::numeric * attendees.percentage / 100::numeric AS exact_pool
           FROM attendees
          GROUP BY attendees.day_id, attendees.restaurant_id, attendees.work_date, attendees.amount_clp, attendees.area_id, attendees.area_name, attendees.percentage
        ), area_rank AS (
         SELECT q.day_id,
            q.restaurant_id,
            q.work_date,
            q.amount_clp,
            q.area_id,
            q.area_name,
            q.percentage,
            q.exact_pool,
            floor(q.exact_pool)::bigint AS base_pool,
            row_number() OVER (PARTITION BY q.day_id ORDER BY (q.exact_pool - floor(q.exact_pool)) DESC, q.area_id) AS area_rank,
            sum(floor(q.exact_pool)::bigint) OVER (PARTITION BY q.day_id) AS base_total
           FROM area_quotas q
        ), area_budgets AS (
         SELECT area_rank.day_id,
            area_rank.area_id,
            area_rank.base_pool +
                CASE
                    WHEN area_rank.area_rank::numeric <= (area_rank.amount_clp::numeric - area_rank.base_total) THEN 1
                    ELSE 0
                END AS pool_clp
           FROM area_rank
        ), worker_quotas AS (
         SELECT a.day_id,
            a.restaurant_id,
            a.work_date,
            a.area_id,
            a.area_name,
            a.percentage,
            a.worker_id,
            a.worker_name,
            a.hours,
            b.pool_clp::numeric * a.effective_weight / NULLIF(a.area_weight, 0::numeric) AS exact_share,
            b.pool_clp
           FROM attendees a
             JOIN area_budgets b ON b.day_id = a.day_id AND b.area_id = a.area_id
        ), worker_rank AS (
         SELECT q.day_id,
            q.restaurant_id,
            q.work_date,
            q.area_id,
            q.area_name,
            q.percentage,
            q.worker_id,
            q.worker_name,
            q.hours,
            q.exact_share,
            q.pool_clp,
            floor(q.exact_share)::bigint AS base_share,
            row_number() OVER (PARTITION BY q.day_id, q.area_id ORDER BY (q.exact_share - floor(q.exact_share)) DESC, q.worker_id) AS worker_rank,
            sum(floor(q.exact_share)::bigint) OVER (PARTITION BY q.day_id, q.area_id) AS base_total
           FROM worker_quotas q
        )
 SELECT day_id,
    restaurant_id,
    work_date,
    area_id,
    area_name,
    percentage,
    worker_id,
    worker_name,
    hours,
    (base_share +
        CASE
            WHEN worker_rank::numeric <= (pool_clp::numeric - base_total) THEN 1
            ELSE 0
        END)::numeric AS calculated_clp
   FROM worker_rank;

create view public.propina_daily_distribution with (security_invoker=true) as  SELECT s.day_id,
    s.restaurant_id,
    s.work_date,
    s.area_id,
    s.area_name,
    s.percentage,
    s.worker_id,
    s.worker_name,
    s.hours,
    s.calculated_clp::numeric AS calculated_clp
   FROM propina_day_settlements s
UNION ALL
 SELECT v.day_id,
    v.restaurant_id,
    v.work_date,
    v.area_id,
    v.area_name,
    v.percentage,
    v.worker_id,
    v.worker_name,
    v.hours,
    v.calculated_clp
   FROM propina_daily_distribution_live v
  WHERE NOT (EXISTS ( SELECT 1
           FROM propina_day_settlements s
          WHERE s.day_id = v.day_id));

create view public.propina_flex_payouts with (security_invoker=true) as  WITH area_quota AS (
         SELECT s.id AS shift_id,
            s.restaurant_id,
            s.work_date,
            s.shift_code,
            a.area_id,
            a.area_name,
            a.mode,
            s.amount_clp::numeric * a.percentage / 100::numeric AS exact_clp,
            s.amount_clp
           FROM propina_flex_shifts s
             CROSS JOIN LATERAL jsonb_to_recordset(s.rules) a(area_id uuid, area_name text, percentage numeric, mode text)
        ), area_ranked AS (
         SELECT q.shift_id,
            q.restaurant_id,
            q.work_date,
            q.shift_code,
            q.area_id,
            q.area_name,
            q.mode,
            q.exact_clp,
            q.amount_clp,
            floor(q.exact_clp)::bigint AS base_clp,
            row_number() OVER (PARTITION BY q.shift_id ORDER BY (q.exact_clp - floor(q.exact_clp)) DESC, q.area_id) AS rn,
            sum(floor(q.exact_clp)::bigint) OVER (PARTITION BY q.shift_id) AS base_total
           FROM area_quota q
        ), area_budget AS (
         SELECT a.shift_id,
            a.restaurant_id,
            a.work_date,
            a.shift_code,
            a.area_id,
            a.area_name,
            a.mode,
            a.exact_clp,
            a.amount_clp,
            a.base_clp,
            a.rn,
            a.base_total,
            a.base_clp +
                CASE
                    WHEN a.rn::numeric <= (a.amount_clp::numeric - a.base_total) THEN 1
                    ELSE 0
                END AS pool_clp,
                CASE
                    WHEN a.mode = 'daily_unique'::text THEN 'DIA'::text
                    ELSE a.shift_code
                END AS group_code
           FROM area_ranked a
        ), pools AS (
         SELECT area_budget.restaurant_id,
            area_budget.work_date,
            area_budget.area_id,
            max(area_budget.area_name) AS area_name,
            area_budget.group_code,
            sum(area_budget.pool_clp) AS amount_clp
           FROM area_budget
          GROUP BY area_budget.restaurant_id, area_budget.work_date, area_budget.area_id, area_budget.group_code
        ), attendees AS (
         SELECT s.restaurant_id,
            s.work_date,
            p.area_id,
            p.worker_id,
            max(p.worker_name) AS worker_name,
                CASE
                    WHEN a.mode = 'daily_unique'::text THEN 'DIA'::text
                    ELSE s.shift_code
                END AS group_code,
            max(p.weight) AS weight
           FROM propina_flex_shifts s
             CROSS JOIN LATERAL jsonb_to_recordset(s.rules) a(area_id uuid, area_name text, percentage numeric, mode text)
             CROSS JOIN LATERAL jsonb_to_recordset(s.entries) p(worker_id uuid, worker_name text, area_id uuid, weight numeric, note text)
          WHERE p.area_id = a.area_id
          GROUP BY s.restaurant_id, s.work_date, p.area_id, p.worker_id, (
                CASE
                    WHEN a.mode = 'daily_unique'::text THEN 'DIA'::text
                    ELSE s.shift_code
                END)
        ), exact_shares AS (
         SELECT p.restaurant_id,
            p.work_date,
            p.area_id,
            p.area_name,
            p.group_code,
            a.worker_id,
            a.worker_name,
            a.weight,
            p.amount_clp,
            p.amount_clp * a.weight / NULLIF(sum(a.weight) OVER (PARTITION BY p.restaurant_id, p.work_date, p.area_id, p.group_code), 0::numeric) AS exact_clp
           FROM pools p
             JOIN attendees a ON a.restaurant_id = p.restaurant_id AND a.work_date = p.work_date AND a.area_id = p.area_id AND a.group_code = p.group_code
        ), ranked AS (
         SELECT e.restaurant_id,
            e.work_date,
            e.area_id,
            e.area_name,
            e.group_code,
            e.worker_id,
            e.worker_name,
            e.weight,
            e.amount_clp,
            e.exact_clp,
            floor(e.exact_clp)::bigint AS base_clp,
            row_number() OVER (PARTITION BY e.restaurant_id, e.work_date, e.area_id, e.group_code ORDER BY (e.exact_clp - floor(e.exact_clp)) DESC, e.worker_id) AS rn,
            sum(floor(e.exact_clp)::bigint) OVER (PARTITION BY e.restaurant_id, e.work_date, e.area_id, e.group_code) AS base_total
           FROM exact_shares e
        )
 SELECT restaurant_id,
    work_date,
    group_code,
    area_id,
    area_name,
    worker_id,
    worker_name,
    weight,
    base_clp +
        CASE
            WHEN rn::numeric <= (amount_clp - base_total) THEN 1
            ELSE 0
        END AS calculated_clp
   FROM ranked;

CREATE OR REPLACE FUNCTION public.propina_save_day(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  d uuid;
  total numeric;
  worker_entry jsonb;
  wid uuid;
  h numeric;
  participation numeric;
  reason text;
  accepted boolean;
  missing_count integer;
  prior_day uuid;
  previous_rows jsonb;
  previous_total bigint;
  payout_total bigint;
  payout_count integer;
BEGIN
  IF auth.uid() IS NULL OR NOT propina_private.can_edit_restaurant(p_restaurant) THEN
    RAISE EXCEPTION 'No tienes permisos para guardar esta jornada.' USING ERRCODE='42501';
  END IF;

  IF p_amount IS NULL OR p_amount < 0 OR p_date IS NULL
     OR p_shift_hours IS NULL OR p_shift_hours <= 0 OR p_shift_hours > 24
  THEN
    RAISE EXCEPTION 'Jornada inválida';
  END IF;

  IF p_workers IS NULL OR jsonb_typeof(p_workers) <> 'array'
     OR jsonb_array_length(p_workers) = 0
  THEN
    RAISE EXCEPTION 'Selecciona trabajadores';
  END IF;

  -- Serialize all daily writes, including flexible shift saves, by restaurant.
  PERFORM 1 FROM public.propina_restaurants WHERE id=p_restaurant FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.propina_flex_shifts
     WHERE restaurant_id=p_restaurant AND work_date=p_date) THEN
    RAISE EXCEPTION 'Esta fecha ya tiene turnos AM/PM. No mezcles métodos de reparto.';
  END IF;
  SELECT coalesce(sum(a.percentage),0)
    INTO total
  FROM public.propina_areas AS a
  WHERE a.restaurant_id = p_restaurant;

  IF total <> 100 THEN
    RAISE EXCEPTION 'Los porcentajes deben sumar 100';
  END IF;

  IF (SELECT count(*) FROM jsonb_array_elements(p_workers))
     <> (SELECT count(DISTINCT selected_worker.value->>'worker_id')
         FROM jsonb_array_elements(p_workers) AS selected_worker(value))
  THEN
    RAISE EXCEPTION 'Trabajador duplicado';
  END IF;

  FOR worker_entry IN
    SELECT selected_worker.value
    FROM jsonb_array_elements(p_workers) AS selected_worker(value)
  LOOP
    wid := (worker_entry->>'worker_id')::uuid;
    h := (worker_entry->>'hours')::numeric;
    participation := coalesce((worker_entry->>'participation')::numeric,1);
    reason := btrim(coalesce(worker_entry->>'note',''));
    accepted := coalesce((worker_entry->>'agreed')::boolean,false);
    IF h IS NULL OR h <= 0 OR h > 24
       OR NOT EXISTS (
         SELECT 1 FROM public.propina_workers AS w
         WHERE w.id = wid AND w.restaurant_id = p_restaurant
       )
    THEN
      RAISE EXCEPTION 'Horas o trabajador inválido';
    END IF;
    IF participation < 0.01 OR participation > 2 OR length(reason) > 300 THEN
      RAISE EXCEPTION 'Participación inválida: usa un porcentaje entre 1 y 200.';
    END IF;
    IF h * participation / p_shift_hours > 2.000001 THEN
      RAISE EXCEPTION 'Máximo 2 puntos por trabajador. Para 16 horas con base de 8, se aplica 100 por ciento y no 200.';
    END IF;
    IF participation <> 1 AND (NOT accepted OR length(reason) < 10) THEN
      RAISE EXCEPTION 'Una participación distinta de 100%% requiere acuerdo confirmado y motivo de al menos 10 caracteres.';
    END IF;
  END LOOP;

  SELECT count(*) INTO missing_count
  FROM public.propina_areas AS a
  WHERE a.restaurant_id = p_restaurant
    AND a.percentage > 0
    AND NOT EXISTS (
      SELECT 1
      FROM public.propina_workers AS w
      JOIN jsonb_array_elements(p_workers) AS selected_worker(value)
        ON (selected_worker.value->>'worker_id')::uuid = w.id
      WHERE w.area_id = a.id AND w.restaurant_id = p_restaurant
    );

  IF missing_count > 0 THEN
    RAISE EXCEPTION 'Falta personal en un área con porcentaje';
  END IF;

  -- When deliberately replacing a day, retain the previous fixed settlement.
  SELECT id INTO prior_day FROM public.propina_days
   WHERE restaurant_id=p_restaurant AND work_date=p_date FOR UPDATE;
  IF prior_day IS NOT NULL AND EXISTS
    (SELECT 1 FROM public.propina_day_settlements WHERE day_id=prior_day) THEN
    SELECT jsonb_agg(to_jsonb(s) ORDER BY s.worker_id),coalesce(sum(s.calculated_clp),0)
      INTO previous_rows,previous_total
    FROM public.propina_day_settlements s WHERE s.day_id=prior_day;
    INSERT INTO propina_private.day_settlement_history
       (day_id,restaurant_id,change_kind,actor,previous_amount_clp,previous_total_clp,previous_rows)
    SELECT d.id,d.restaurant_id,'explicit_revision',auth.uid(),d.amount_clp,
           previous_total,previous_rows
    FROM public.propina_days d WHERE d.id=prior_day;
    DELETE FROM public.propina_day_settlements WHERE day_id=prior_day;
  END IF;

  INSERT INTO public.propina_days(restaurant_id,work_date,amount_clp,hours_per_shift)
  VALUES(p_restaurant,p_date,p_amount,p_shift_hours)
  ON CONFLICT(restaurant_id,work_date)
  DO UPDATE SET
    amount_clp = excluded.amount_clp,
    hours_per_shift = excluded.hours_per_shift
  RETURNING id INTO d;

  DELETE FROM public.propina_shifts
  WHERE day_id = d AND restaurant_id = p_restaurant;

  INSERT INTO public.propina_shifts(restaurant_id,day_id,worker_id,hours,participation,note,agreed)
  SELECT p_restaurant,d,
         (selected_worker.value->>'worker_id')::uuid,
         (selected_worker.value->>'hours')::numeric,
         coalesce((selected_worker.value->>'participation')::numeric,1),
         btrim(coalesce(selected_worker.value->>'note','')),
         coalesce((selected_worker.value->>'agreed')::boolean,false)
  FROM jsonb_array_elements(p_workers) AS selected_worker(value);

  INSERT INTO public.propina_day_settlements
    (day_id,restaurant_id,work_date,area_id,area_name,percentage,worker_id,worker_name,hours,calculated_clp)
  SELECT day_id,restaurant_id,work_date,area_id,area_name,percentage,worker_id,
         worker_name,hours,calculated_clp::bigint
  FROM public.propina_daily_distribution_live WHERE day_id=d;

  SELECT count(*),coalesce(sum(calculated_clp),0)
    INTO payout_count,payout_total
  FROM public.propina_day_settlements WHERE day_id=d;
  IF payout_count <> jsonb_array_length(p_workers) OR payout_total <> p_amount THEN
    RAISE EXCEPTION 'El reparto no cuadra con la propina ingresada. No se guardó ningún cambio.';
  END IF;
  RETURN d;
END
$function$
;

CREATE OR REPLACE FUNCTION public.propina_save_flex_shift(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
 v_id uuid; v_rules jsonb; v_count integer; v_area_count integer; v_total numeric;
 item jsonb; the_worker public.propina_workers%ROWTYPE; v_weight numeric;
 v_note text; v_agreed boolean; v_other public.propina_flex_shifts%ROWTYPE;
BEGIN
 IF auth.uid() IS NULL OR NOT propina_private.can_edit_restaurant(p_restaurant) THEN
  RAISE EXCEPTION 'No tienes permisos para registrar turnos.' USING ERRCODE='42501';
 END IF;
 IF p_date IS NULL OR p_shift NOT IN ('AM','PM') OR p_shift IS NULL
    OR p_amount IS NULL OR p_amount<0 OR p_amount>1000000000000 THEN
  RAISE EXCEPTION 'Revisa fecha, turno y monto.';
 END IF;
 PERFORM 1 FROM public.propina_restaurants WHERE id=p_restaurant FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.propina_days WHERE restaurant_id=p_restaurant AND work_date=p_date) THEN
  RAISE EXCEPTION 'Esta fecha ya tiene una jornada clásica. Usa otra fecha para evitar duplicar propinas.';
 END IF;
 IF p_modes IS NULL OR jsonb_typeof(p_modes)<>'array'
 OR p_entries IS NULL OR jsonb_typeof(p_entries)<>'array'
 OR jsonb_array_length(p_entries) NOT BETWEEN 1 AND 200 THEN
  RAISE EXCEPTION 'Selecciona reglas y participantes válidos.';
 END IF;
 SELECT count(*),coalesce(sum(percentage),0) INTO v_area_count,v_total
 FROM public.propina_areas WHERE restaurant_id=p_restaurant AND percentage>0;
 IF v_area_count=0 OR v_total<>100 THEN RAISE EXCEPTION 'Los porcentajes de áreas deben sumar 100.'; END IF;
 IF jsonb_array_length(p_modes)<>v_area_count OR
   (SELECT count(DISTINCT x.value->>'area_id') FROM jsonb_array_elements(p_modes) x)<>v_area_count THEN
   RAISE EXCEPTION 'Configura un método por cada área.';
 END IF;
 IF EXISTS (
  SELECT 1 FROM jsonb_array_elements(p_modes) x LEFT JOIN public.propina_areas a
  ON a.id=(x.value->>'area_id')::uuid AND a.restaurant_id=p_restaurant AND a.percentage>0
  WHERE a.id IS NULL OR (x.value->>'mode') NOT IN ('per_shift','daily_unique')
 ) THEN RAISE EXCEPTION 'Regla de área inválida.'; END IF;
 SELECT jsonb_agg(jsonb_build_object('area_id',a.id,'area_name',a.name,'percentage',a.percentage,'mode',m.value->>'mode') ORDER BY a.id)
 INTO v_rules
 FROM public.propina_areas a JOIN jsonb_array_elements(p_modes) m ON (m.value->>'area_id')::uuid=a.id
 WHERE a.restaurant_id=p_restaurant AND a.percentage>0;
 IF jsonb_array_length(v_rules)<>v_area_count THEN RAISE EXCEPTION 'Falta configurar alguna área.'; END IF;
 IF (SELECT count(DISTINCT x.value->>'worker_id') FROM jsonb_array_elements(p_entries) x)
      <>jsonb_array_length(p_entries) THEN RAISE EXCEPTION 'Hay trabajadores repetidos.'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(p_entries)
 LOOP
  SELECT * INTO the_worker FROM public.propina_workers WHERE id=(item->>'worker_id')::uuid
    AND restaurant_id=p_restaurant AND active;
  IF NOT FOUND THEN RAISE EXCEPTION 'Trabajador inválido o inactivo.'; END IF;
  v_weight:=(item->>'weight')::numeric;
  v_note:=btrim(coalesce(item->>'note',''));
  v_agreed:=coalesce((item->>'agreed')::boolean,false);
  IF v_weight IS NULL OR v_weight<0.01 OR v_weight>2 THEN
   RAISE EXCEPTION 'Las participaciones deben estar entre 0,01 y 2.';
  END IF;
  IF v_weight<>1 AND (NOT v_agreed OR length(v_note) NOT BETWEEN 10 AND 300) THEN
   RAISE EXCEPTION 'Una participación especial requiere acuerdo confirmado y una explicación de 10 a 300 caracteres.';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM jsonb_to_recordset(v_rules) AS a(area_id uuid,area_name text,percentage numeric,mode text)
                WHERE a.area_id=the_worker.area_id) THEN
   RAISE EXCEPTION 'El área del trabajador no participa en el turno.';
  END IF;
 END LOOP;
 IF EXISTS(
 SELECT 1 FROM jsonb_to_recordset(v_rules) a(area_id uuid,area_name text,percentage numeric,mode text)
 WHERE NOT EXISTS (
  SELECT 1 FROM jsonb_array_elements(p_entries) x JOIN public.propina_workers w
   ON w.id=(x.value->>'worker_id')::uuid AND w.restaurant_id=p_restaurant
  WHERE w.area_id=a.area_id
 )) THEN
  RAISE EXCEPTION 'Cada área con porcentaje necesita trabajadores en este turno.';
 END IF;
 -- Daily pool modes must match between AM and PM of the same date.
 SELECT * INTO v_other FROM public.propina_flex_shifts
 WHERE restaurant_id=p_restaurant AND work_date=p_date AND shift_code<>p_shift FOR UPDATE;
 IF FOUND AND EXISTS(
   SELECT 1 FROM jsonb_to_recordset(v_rules) new_rule(area_id uuid,area_name text,percentage numeric,mode text)
   JOIN jsonb_to_recordset(v_other.rules) previous_rule(area_id uuid,area_name text,percentage numeric,mode text)
   ON new_rule.area_id=previous_rule.area_id WHERE new_rule.mode<>previous_rule.mode
 ) THEN RAISE EXCEPTION 'AM y PM deben usar el mismo método de reparto por área.'; END IF;
 INSERT INTO public.propina_flex_shifts(restaurant_id,work_date,shift_code,amount_clp,rules,entries,changed_by)
 SELECT p_restaurant,p_date,p_shift,p_amount,v_rules,
    (SELECT jsonb_agg(jsonb_build_object(
      'worker_id',w.id,'worker_name',w.name,'area_id',w.area_id,
      'weight',(entry.value->>'weight')::numeric,'note',left(btrim(coalesce(entry.value->>'note','')),300),'agreed',coalesce((entry.value->>'agreed')::boolean,false)
     ) ORDER BY w.id) FROM jsonb_array_elements(p_entries) entry
     JOIN public.propina_workers w ON w.id=(entry.value->>'worker_id')::uuid AND w.restaurant_id=p_restaurant),
    auth.uid()
 ON CONFLICT (restaurant_id,work_date,shift_code) DO UPDATE
 SET amount_clp=excluded.amount_clp,rules=excluded.rules,entries=excluded.entries,
     changed_by=excluded.changed_by,updated_at=now()
 RETURNING id INTO v_id;
 RETURN v_id;
END $function$
;

CREATE OR REPLACE FUNCTION propina_private.propina_my_tips(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE wid uuid;
BEGIN
 SELECT a.worker_id INTO wid
 FROM public.propina_access a
 JOIN public.propina_restaurants r ON r.id=a.restaurant_id
 JOIN auth.users u ON u.id=a.user_id
 WHERE a.user_id=auth.uid() AND a.restaurant_id=rid AND a.active AND r.active
   AND u.email_confirmed_at IS NOT NULL;
 IF wid IS NULL THEN
  RAISE EXCEPTION 'No tienes una ficha de trabajador vinculada en este restaurante.'
    USING ERRCODE='42501';
 END IF;
 RETURN (
 SELECT coalesce(jsonb_agg(jsonb_build_object(
   'work_date',t.work_date,'hours',t.hours,
   'calculated_clp',t.calculated_clp,'kind',t.kind,
   'group_code',t.group_code,'weight',t.weight
 ) ORDER BY t.work_date DESC,t.group_code),'[]'::jsonb)
 FROM (
 SELECT d.work_date,d.hours,d.calculated_clp,
    'classic'::text AS kind,'CLASICO'::text AS group_code,s.participation AS weight
 FROM public.propina_daily_distribution d
 JOIN public.propina_shifts s ON s.day_id=d.day_id AND s.worker_id=d.worker_id AND s.restaurant_id=d.restaurant_id
 WHERE d.restaurant_id=rid AND d.worker_id=wid
 UNION ALL
 SELECT f.work_date,NULL::numeric AS hours,f.calculated_clp,
   'flex'::text AS kind,f.group_code,f.weight
 FROM public.propina_flex_payouts f
 WHERE f.restaurant_id=rid AND f.worker_id=wid
 ) t
 );
END $function$
;

CREATE OR REPLACE FUNCTION propina_private.propina_prevent_mixed_ledger()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
 IF EXISTS(
  SELECT 1 FROM public.propina_flex_shifts s
  WHERE s.restaurant_id=NEW.restaurant_id AND s.work_date=NEW.work_date
 ) THEN RAISE EXCEPTION 'La fecha ya tiene turnos AM/PM. No mezcles ambos métodos de reparto.';
 END IF;
 RETURN NEW;
END $function$
;

CREATE TRIGGER propina_prevent_mixed_ledger BEFORE INSERT OR UPDATE OF restaurant_id, work_date ON public.propina_days FOR EACH ROW EXECUTE FUNCTION propina_private.propina_prevent_mixed_ledger();

alter table propina_private.day_settlement_history enable row level security;

alter table propina_private.platform_admins enable row level security;

alter table public.propina_access enable row level security;

alter table public.propina_areas enable row level security;

alter table public.propina_day_settlements enable row level security;

alter table public.propina_days enable row level security;

alter table public.propina_flex_shifts enable row level security;

alter table public.propina_restaurants enable row level security;

alter table public.propina_shifts enable row level security;

alter table public.propina_workers enable row level security;

create policy propina_restaurant_read on public.propina_restaurants as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(id));

create policy propina_access_read on public.propina_access as PERMISSIVE for SELECT to authenticated using (((( SELECT auth.uid() AS uid) = user_id) OR propina_private.is_platform_admin()));

create policy platform_admins_self_read on propina_private.platform_admins as PERMISSIVE for SELECT to authenticated using ((user_id = ( SELECT auth.uid() AS uid)));

create policy areas_read on public.propina_areas as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

create policy workers_read on public.propina_workers as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

create policy days_read on public.propina_days as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

create policy shifts_read on public.propina_shifts as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

create policy areas_write on public.propina_areas as PERMISSIVE for ALL to authenticated using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy workers_write on public.propina_workers as PERMISSIVE for ALL to authenticated using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy days_write on public.propina_days as PERMISSIVE for ALL to authenticated using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy shifts_write on public.propina_shifts as PERMISSIVE for ALL to authenticated using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy flex_shifts_read on public.propina_flex_shifts as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

create policy settlement_snapshot_read on public.propina_day_settlements as PERMISSIVE for SELECT to authenticated using (propina_private.can_read_restaurant(restaurant_id));

grant SELECT on public.propina_day_settlements to authenticated;

grant SELECT on public.propina_restaurants to authenticated;

grant SELECT on public.propina_access to authenticated;

grant INSERT on public.propina_areas to authenticated;

grant SELECT on public.propina_areas to authenticated;

grant UPDATE on public.propina_areas to authenticated;

grant INSERT on public.propina_workers to authenticated;

grant SELECT on public.propina_workers to authenticated;

grant UPDATE on public.propina_workers to authenticated;

grant SELECT on public.propina_days to authenticated;

grant SELECT on public.propina_flex_shifts to authenticated;

grant SELECT on public.propina_shifts to authenticated;

grant select on public.propina_daily_distribution,public.propina_daily_distribution_live,public.propina_flex_payouts to authenticated;
