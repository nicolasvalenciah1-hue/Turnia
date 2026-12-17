-- Schema-only baseline inspected from existing Turnia on 2026-12-10. No rows, secrets or scheduled jobs.

-- ONLY for an empty isolated staging project. Auth/Storage must be provided by Supabase.

set local check_function_bodies=off;

do $$ begin if to_regclass('public.propina_restaurants') is not null then raise exception 'Staging bootstrap requires an empty application schema'; end if; end $$;

create schema if not exists propina_private;

create table "propina_private"."access_audit" (
 "id" bigint generated always as identity not null,
 "actor" uuid,
 "action" text not null,
 "target" uuid,
 "created_at" timestamp with time zone default now() not null,
 "details" jsonb default '{}'::jsonb not null
);

create table "propina_private"."day_settlement_history" (
 "id" uuid default gen_random_uuid() not null,
 "day_id" uuid not null,
 "restaurant_id" uuid not null,
 "recorded_at" timestamp with time zone default now() not null,
 "change_kind" text not null,
 "actor" uuid,
 "previous_amount_clp" bigint not null,
 "previous_total_clp" bigint not null,
 "previous_rows" jsonb not null
);

create table "propina_private"."invitations" (
 "id" uuid default gen_random_uuid() not null,
 "email" text not null,
 "token_hash" text not null,
 "access_role" text not null,
 "restaurant_id" uuid,
 "expires_at" timestamp with time zone not null,
 "revoked_at" timestamp with time zone,
 "reserved_user_id" uuid,
 "used_by" uuid,
 "used_at" timestamp with time zone,
 "created_by" uuid,
 "created_at" timestamp with time zone default now() not null,
 "membership_duration_days" integer default 30 not null,
 "membership_price_clp" bigint default 5000 not null,
 "membership_payment_status" text default 'pending'::text not null,
 "worker_id" uuid,
 "read_scope" text default 'shared'::text not null,
 "agreement_note" text,
 "email_attempts" integer default 0 not null,
 "email_last_attempt_at" timestamp with time zone,
 "email_sent_at" timestamp with time zone,
 "email_status" text default 'pending'::text not null
);

create table "propina_private"."membership_reminders" (
 "id" uuid default gen_random_uuid() not null,
 "membership_id" uuid not null,
 "reminder_kind" text not null,
 "channel" text default 'in_app'::text not null,
 "recipient_email" text,
 "scheduled_for" timestamp with time zone default now() not null,
 "sent_at" timestamp with time zone,
 "status" text default 'queued'::text not null,
 "created_at" timestamp with time zone default now() not null
);

create table "propina_private"."memberships" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "plan_code" text default 'monthly'::text not null,
 "duration_days" integer not null,
 "starts_at" timestamp with time zone default now() not null,
 "expires_at" timestamp with time zone not null,
 "price_clp" bigint default 5000 not null,
 "payment_status" text default 'trial'::text not null,
 "responsible_name" text,
 "responsible_email" text,
 "created_by" uuid,
 "created_at" timestamp with time zone default now() not null,
 "renewed_from" uuid,
 "mp_preapproval_id" text,
 "mp_external_reference" text,
 "mp_status" text,
 "mp_last_payment_id" text,
 "mp_last_event_id" text
);

create table "propina_private"."owner_approvals" (
 "user_id" uuid not null,
 "invitation_id" uuid not null,
 "restaurant_id" uuid,
 "approved_at" timestamp with time zone default now() not null,
 "active" boolean default true not null,
 "membership_duration_days" integer default 30 not null,
 "membership_price_clp" bigint default 5000 not null,
 "membership_payment_status" text default 'pending'::text not null
);

create table "propina_private"."platform_admins" (
 "user_id" uuid not null,
 "active" boolean default true not null
);

create table "propina_private"."restaurant_business_profiles" (
 "restaurant_id" uuid not null,
 "legal_name" text default ''::text not null,
 "tax_id" text default ''::text not null,
 "business_type" text default ''::text not null,
 "street_address" text default ''::text not null,
 "city" text default ''::text not null,
 "commune" text default ''::text not null,
 "region" text default ''::text not null,
 "phone" text default ''::text not null,
 "contact_email" text default ''::text not null,
 "manager_name" text default ''::text not null,
 "created_at" timestamp with time zone default now() not null,
 "updated_at" timestamp with time zone default now() not null
);

create table "propina_private"."special_closure_audit" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "scope" text not null,
 "actor" uuid not null,
 "recorded_at" timestamp with time zone default now() not null,
 "reason" text not null,
 "previous" jsonb not null,
 "replacement" jsonb not null
);

create table "propina_private"."turnia_checkout_attempts" (
 "id" uuid default gen_random_uuid() not null,
 "user_id" uuid not null,
 "external_reference" text not null,
 "provider_preapproval_id" text,
 "price_clp" bigint not null,
 "currency" text default 'CLP'::text not null,
 "mode" text default 'sandbox'::text not null,
 "status" text default 'pending'::text not null,
 "created_at" timestamp with time zone default now() not null
);

create table "propina_private"."turnia_menus" (
 "restaurant_id" uuid not null,
 "public_code" uuid default gen_random_uuid() not null,
 "revision" integer default 1 not null,
 "draft" jsonb not null,
 "published" jsonb,
 "published_at" timestamp with time zone,
 "updated_at" timestamp with time zone default now() not null,
 "updated_by" uuid not null
);

create table "propina_private"."turnia_notification_owner" (
 "user_id" uuid not null,
 "sole_account" boolean default true not null
);

create table "propina_private"."turnia_registrations" (
 "user_id" uuid not null,
 "first_name" text not null,
 "last_name" text not null,
 "phone" text not null,
 "restaurant_name" text not null,
 "business_type" text not null,
 "rut" text,
 "city" text not null,
 "commune" text not null,
 "street" text,
 "team_size" text,
 "plan_code" text default 'monthly'::text not null,
 "price_clp" bigint default 5000 not null,
 "status" text default 'pending_payment'::text not null,
 "restaurant_id" uuid,
 "created_at" timestamp with time zone default now() not null,
 "activated_at" timestamp with time zone
);

create table "propina_private"."turnia_runtime_flags" (
 "id" integer default 1 not null,
 "self_registration_enabled" boolean default false not null,
 "automatic_activation_enabled" boolean default false not null,
 "sandbox_checkout_enabled" boolean default false not null,
 "allow_sandbox_activations" boolean default false not null,
 "allow_live_activations" boolean default false not null,
 "sandbox_test_user_id" uuid,
 "sandbox_test_buyer_mp_user_id" bigint
);

create table "propina_private"."turnia_test_signup_tokens" (
 "token_hash" text not null,
 "email_hash" text not null,
 "expires_at" timestamp with time zone not null,
 "consumed_at" timestamp with time zone,
 "consumed_by" uuid,
 "created_at" timestamp with time zone default now() not null
);

create table "propina_private"."turnia_verified_payments" (
 "id" uuid default gen_random_uuid() not null,
 "user_id" uuid not null,
 "provider" text not null,
 "provider_payment_id" text not null,
 "provider_subscription_id" text,
 "external_reference" text not null,
 "currency" text not null,
 "amount_clp" bigint not null,
 "live_mode" boolean not null,
 "provider_status" text not null,
 "verified_at" timestamp with time zone default now() not null,
 "applied_at" timestamp with time zone,
 "restaurant_id" uuid
);

create table "propina_private"."turnia_worker_teams" (
 "restaurant_id" uuid not null,
 "created_by" uuid not null,
 "created_at" timestamp with time zone default now() not null
);

create table "public"."propina_access" (
 "user_id" uuid not null,
 "restaurant_id" uuid not null,
 "role" text not null,
 "active" boolean default true not null,
 "worker_id" uuid,
 "read_scope" text default 'shared'::text not null
);

create table "public"."propina_areas" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "name" text not null,
 "percentage" numeric not null
);

create table "public"."propina_day_settlements" (
 "day_id" uuid not null,
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "area_id" uuid not null,
 "area_name" text not null,
 "percentage" numeric not null,
 "worker_id" uuid not null,
 "worker_name" text not null,
 "hours" numeric not null,
 "calculated_clp" bigint not null,
 "fixed_at" timestamp with time zone default now() not null
);

create table "public"."propina_days" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "amount_clp" bigint not null,
 "hours_per_shift" numeric default 8 not null
);

create table "public"."propina_flex_shifts" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "shift_code" text not null,
 "amount_clp" bigint not null,
 "rules" jsonb not null,
 "entries" jsonb not null,
 "changed_by" uuid not null,
 "updated_at" timestamp with time zone default now() not null
);

create table "public"."propina_restaurants" (
 "id" uuid default gen_random_uuid() not null,
 "owner_id" uuid not null,
 "name" text not null,
 "active" boolean default true not null,
 "created_at" timestamp with time zone default now() not null,
 "archived_at" timestamp with time zone,
 "archived_prior_active" boolean
);

create table "public"."propina_shifts" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "day_id" uuid not null,
 "worker_id" uuid not null,
 "hours" numeric not null,
 "participation" numeric default 1 not null,
 "note" text default ''::text not null,
 "agreed" boolean default false not null
);

create table "public"."propina_workers" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "area_id" uuid not null,
 "name" text not null,
 "active" boolean default true not null
);

create table "public"."turnia_special_allocations" (
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "scope" text not null,
 "tip_id" uuid not null,
 "worker_id" uuid not null,
 "amount_clp" bigint not null,
 "worker_name" text not null,
 "area_id" uuid not null,
 "area_name" text not null,
 "payment_method" text not null
);

create table "public"."turnia_support_email_outbox" (
 "ticket_id" uuid not null,
 "status" text default 'pending'::text not null,
 "attempts" integer default 0 not null,
 "last_attempt_at" timestamp with time zone,
 "locked_until" timestamp with time zone,
 "sent_at" timestamp with time zone,
 "provider_message_id" text,
 "last_error" text,
 "created_at" timestamp with time zone default now() not null
);

create table "public"."turnia_support_messages" (
 "id" uuid default gen_random_uuid() not null,
 "ticket_id" uuid not null,
 "author_id" uuid default auth.uid() not null,
 "body" text not null,
 "created_at" timestamp with time zone default now() not null
);

create table "public"."turnia_support_tickets" (
 "id" uuid default gen_random_uuid() not null,
 "restaurant_id" uuid not null,
 "created_by" uuid default auth.uid() not null,
 "category" text not null,
 "subject" text not null,
 "description" text not null,
 "status" text default 'pendiente'::text not null,
 "created_at" timestamp with time zone default now() not null,
 "updated_at" timestamp with time zone default now() not null
);

create table "public"."turnia_tip_closures" (
 "restaurant_id" uuid not null,
 "work_date" date not null,
 "scope" text not null,
 "revision" integer not null,
 "gross_clp" bigint not null,
 "special_clp" bigint not null,
 "payload" jsonb not null,
 "request_id" uuid not null,
 "confirmed_by" uuid not null,
 "confirmed_at" timestamp with time zone default now() not null
);

CREATE OR REPLACE FUNCTION propina_private.activate_verified_registration(p_payment_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  verified propina_private.turnia_verified_payments;
  signup propina_private.turnia_registrations;
  flags propina_private.turnia_runtime_flags;
  customer auth.users;
  restaurant uuid;
BEGIN
  -- Service role only. Frontend and authenticated users cannot invoke this.
  IF COALESCE(auth.role(),'') <> 'service_role' THEN
    RAISE EXCEPTION 'Acceso restringido al verificador de pagos.' USING errcode='42501';
  END IF;
  SELECT * INTO flags FROM propina_private.turnia_runtime_flags WHERE id=1;
  IF NOT COALESCE(flags.automatic_activation_enabled,false) THEN
    RAISE EXCEPTION 'Activación automática desactivada.' USING errcode='42501';
  END IF;
  SELECT * INTO verified FROM propina_private.turnia_verified_payments
    WHERE provider_payment_id=p_payment_id FOR UPDATE;
  IF NOT FOUND OR verified.provider_status <> 'approved' THEN
    RAISE EXCEPTION 'Pago verificado no encontrado.';
  END IF;
  IF verified.live_mode AND NOT flags.allow_live_activations THEN
    RAISE EXCEPTION 'Activación con dinero real desactivada.' USING errcode='42501';
  END IF;
  IF NOT verified.live_mode AND NOT flags.allow_sandbox_activations THEN
    RAISE EXCEPTION 'Activación de pruebas desactivada.' USING errcode='42501';
  END IF;
  IF verified.applied_at IS NOT NULL THEN
    RETURN jsonb_build_object('status','already_active','restaurant_id',verified.restaurant_id);
  END IF;

  SELECT * INTO signup FROM propina_private.turnia_registrations
    WHERE user_id=verified.user_id FOR UPDATE;
  IF NOT FOUND OR signup.status <> 'pending_payment' OR signup.restaurant_id IS NOT NULL THEN
    RAISE EXCEPTION 'Registro no elegible para activación.';
  END IF;
  SELECT * INTO customer FROM auth.users WHERE id=verified.user_id;
  IF customer.email_confirmed_at IS NULL THEN
    RAISE EXCEPTION 'Debe confirmar el correo para activar.';
  END IF;
  IF verified.amount_clp <> signup.price_clp OR verified.currency <> 'CLP'
     OR verified.provider <> 'mercadopago' THEN
    RAISE EXCEPTION 'Importe, moneda o proveedor no coinciden.';
  END IF;
  IF NOT (verified.external_reference ~ ('^turnia:' || verified.user_id::text || ':[a-f0-9-]{36}$')) THEN
    RAISE EXCEPTION 'Referencia de compra incompatible con registro.';
  END IF;

  INSERT INTO public.propina_restaurants(owner_id,name)
    VALUES (verified.user_id,signup.restaurant_name)
    RETURNING id INTO restaurant;
  INSERT INTO public.propina_access(user_id,restaurant_id,role)
    VALUES(verified.user_id,restaurant,'owner');

  INSERT INTO propina_private.memberships
    (restaurant_id,plan_code,duration_days,starts_at,expires_at,
     price_clp,payment_status,responsible_name,responsible_email,created_by,
     mp_preapproval_id,mp_last_payment_id,mp_status)
  VALUES(restaurant,'monthly',30,now(),now()+interval '30 days',
    signup.price_clp,'paid',signup.first_name||' '||signup.last_name,
    customer.email,verified.user_id,verified.provider_subscription_id,
    verified.provider_payment_id,'approved');

  UPDATE propina_private.turnia_registrations SET
    status='active',restaurant_id=restaurant,activated_at=now()
    WHERE user_id=signup.user_id;
  UPDATE propina_private.turnia_verified_payments SET
    applied_at=now(),restaurant_id=restaurant
    WHERE id=verified.id;

  INSERT INTO propina_private.access_audit(actor,action,target,details)
    VALUES(verified.user_id,'self_registration_activated',restaurant,
      jsonb_build_object('provider','mercadopago','payment_id',verified.provider_payment_id));
  RETURN jsonb_build_object('status','active','restaurant_id',restaurant);
END $function$;

CREATE OR REPLACE FUNCTION propina_private.apply_mercadopago_event(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text DEFAULT NULL::text, p_raw jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  current_m propina_private.memberships;
  new_m propina_private.memberships;
  next_start timestamptz;
  new_expiry timestamptz;
begin
  if coalesce(auth.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Solo el backend puede aplicar eventos de pago.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_preapproval_id,0));
  if p_payment_id is not null and exists(
    select 1 from propina_private.memberships
    where mp_last_payment_id=p_payment_id and payment_status='paid'
  ) then
    return jsonb_build_object('ok',true,'duplicate',true);
  end if;

  select * into current_m
  from propina_private.memberships
  where mp_preapproval_id=p_preapproval_id
  order by expires_at desc, created_at desc
  limit 1;

  if not found then
    return jsonb_build_object('ok',false,'ignored',true,'reason','preapproval_not_found');
  end if;

  if p_event_type='subscription_preapproval' then
    update propina_private.memberships
    set mp_status=p_status,
        mp_last_event_id=p_event_id,
        payment_status=case
          when p_status in ('cancelled','paused','rejected') then 'cancelled'
          else payment_status
        end
    where id=current_m.id;

    return jsonb_build_object('ok',true,'updated','preapproval','membership_id',current_m.id);
  end if;

  if p_event_type='subscription_authorized_payment' then
    update propina_private.memberships
    set mp_status=p_status,
        mp_last_event_id=p_event_id,
        mp_last_payment_id=case when p_status='approved' then coalesce(p_payment_id,mp_last_payment_id) else mp_last_payment_id end,
        payment_status=case when p_status in ('approved') then payment_status else 'pending' end
    where id=current_m.id;

    if p_status not in ('approved') then
      return jsonb_build_object('ok',true,'updated','payment_status','status',p_status);
    end if;

    next_start := greatest(now(),current_m.expires_at);
    new_expiry := next_start + make_interval(days=>current_m.duration_days);

    insert into propina_private.memberships(
      restaurant_id,plan_code,duration_days,starts_at,expires_at,price_clp,
      payment_status,responsible_name,responsible_email,created_by,renewed_from,
      mp_preapproval_id,mp_external_reference,mp_status,mp_last_payment_id,mp_last_event_id
    )
    values(
      current_m.restaurant_id,current_m.plan_code,current_m.duration_days,next_start,new_expiry,
      current_m.price_clp,'paid',current_m.responsible_name,current_m.responsible_email,
      null,current_m.id,p_preapproval_id,current_m.mp_external_reference,p_status,
      p_payment_id,p_event_id
    )
    returning * into new_m;

    return jsonb_build_object('ok',true,'renewed',true,'membership_id',new_m.id,'expires_at',new_m.expires_at);
  end if;

  return jsonb_build_object('ok',true,'ignored',true,'reason','event_type_not_handled');
end
$function$;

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
$function$;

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
$function$;

CREATE OR REPLACE FUNCTION propina_private.capture_turnia_registration()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE m jsonb := new.raw_user_meta_data;
BEGIN
 IF COALESCE(m->>'turnia_registration','') <> 'v1' THEN RETURN new; END IF;
 IF NOT propina_private.valid_self_registration(m) OR new.email IS NULL THEN
   RAISE EXCEPTION 'Registro Turnia inválido' USING errcode='22023';
 END IF;
 IF NOT propina_private.self_signup_enabled() THEN
   UPDATE propina_private.turnia_test_signup_tokens
     SET consumed_at=now(), consumed_by=new.id
   WHERE token_hash=encode(extensions.digest(m->>'turnia_test_token','sha256'),'hex')
     AND email_hash=encode(extensions.digest(lower(btrim(new.email)),'sha256'),'hex')
     AND consumed_at IS NULL AND expires_at>now();
   IF NOT FOUND THEN
      RAISE EXCEPTION 'Código de prueba vencido o utilizado' USING errcode='42501';
   END IF;
 END IF;
 INSERT INTO propina_private.turnia_registrations
  (user_id,first_name,last_name,phone,restaurant_name,business_type,
   rut,city,commune,street,team_size)
 VALUES
  (new.id,btrim(m->>'first_name'),btrim(m->>'last_name'),
   btrim(m->>'phone'),btrim(m->>'restaurant_name'),
   m->>'business_type',nullif(btrim(m->>'rut'),''),
   btrim(m->>'city'),btrim(m->>'commune'),
   nullif(btrim(m->>'street'),''),nullif(m->>'staff',''));
 RETURN new;
END $function$;

CREATE OR REPLACE FUNCTION propina_private.close_special_day(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare old public.turnia_tip_closures%rowtype; existing public.turnia_tip_closures%rowtype;
 tip jsonb; allocation jsonb; worker public.propina_workers%rowtype;
 gross bigint; special bigint:=0; amount bigint; allocated bigint; n integer; i integer;
 entries jsonb; result_id uuid; ref text; rev integer;
begin
 if auth.uid() is null or not propina_private.can_edit_restaurant(p_restaurant) then raise exception 'Acceso denegado' using errcode='42501'; end if;
 if p_confirmed is distinct from true then raise exception 'Confirma la conciliación antes de cerrar.'; end if;
 if p_date is null or p_scope is null or p_scope not in ('DAY','AM','PM') or p_request_id is null or p_expected_revision is null or p_expected_revision<0 then raise exception 'Cierre inválido'; end if;
 if p_payload is null or jsonb_typeof(p_payload)<>'object' or coalesce(p_payload->>'gross','') !~ '^[0-9]+$' then raise exception 'Monto inválido'; end if;
 gross:=(p_payload->>'gross')::bigint;
 if gross<0 or gross>1000000000000 or jsonb_typeof(p_payload->'tips') is distinct from 'array' or jsonb_array_length(p_payload->'tips')>200 then raise exception 'Monto o propinas inválidos'; end if;
 perform 1 from public.propina_restaurants where id=p_restaurant for update;
 select * into existing from public.turnia_tip_closures where request_id=p_request_id;
 if found then
  if existing.restaurant_id<>p_restaurant or existing.work_date<>p_date or existing.scope<>p_scope or existing.payload<>p_payload then raise exception 'Solicitud duplicada con datos diferentes'; end if;
  return jsonb_build_object('revision',existing.revision,'shared',existing.gross_clp-existing.special_clp,'special',existing.special_clp);
 end if;
 select * into old from public.turnia_tip_closures where restaurant_id=p_restaurant and work_date=p_date and scope=p_scope;
 if coalesce(old.revision,0)<>p_expected_revision then raise exception 'Otra persona actualizó el cierre. Actualiza antes de corregir.'; end if;
 if old.revision is not null and length(btrim(coalesce(p_reason,''))) not between 10 and 500 then raise exception 'Una corrección requiere un motivo de 10 a 500 caracteres'; end if;
 -- Legacy dates stay immutable through this module, including the other flex shift.
 if exists(select 1 from public.propina_days d where d.restaurant_id=p_restaurant and d.work_date=p_date and not exists(select 1 from public.turnia_tip_closures c where c.restaurant_id=d.restaurant_id and c.work_date=d.work_date and c.scope='DAY'))
 or exists(select 1 from public.propina_flex_shifts s where s.restaurant_id=p_restaurant and s.work_date=p_date and not exists(select 1 from public.turnia_tip_closures c where c.restaurant_id=s.restaurant_id and c.work_date=s.work_date and c.scope=s.shift_code)) then raise exception 'El módulo no modifica repartos históricos.'; end if;
 entries:=p_payload->'workers';
 if jsonb_typeof(entries) is distinct from 'array' or jsonb_array_length(entries) not between 1 and 200 then raise exception 'Selecciona personal'; end if;
 if (select count(distinct value->>'id') from jsonb_array_elements(p_payload->'tips'))<>jsonb_array_length(p_payload->'tips') then raise exception 'Propina duplicada'; end if;
 if (select count(distinct lower(btrim(value->>'reference'))) from jsonb_array_elements(p_payload->'tips'))<>jsonb_array_length(p_payload->'tips') then raise exception 'Comprobante duplicado'; end if;
 for tip in select value from jsonb_array_elements(p_payload->'tips') loop
  perform (tip->>'id')::uuid;
  ref:=btrim(coalesce(tip->>'reference',''));
  if length(ref) not between 3 and 120 or coalesce(tip->>'amount','') !~ '^[0-9]+$' or coalesce(tip->>'method','') not in ('equal','custom') or coalesce(tip->>'payment','') not in ('debito','credito','efectivo','transferencia') then raise exception 'Propina inválida'; end if;
  -- Same receipt cannot occur in AM and PM or another day's closure.
  if exists(select 1 from public.turnia_tip_closures c,jsonb_array_elements(c.payload->'tips') x where c.restaurant_id=p_restaurant and (c.work_date<>p_date or c.scope<>p_scope) and (x->>'id'=tip->>'id' or lower(btrim(x->>'reference'))=lower(ref))) then raise exception 'Comprobante ya registrado'; end if;
  amount:=(tip->>'amount')::bigint;
  if amount<=0 or amount>gross or jsonb_typeof(tip->'allocations') is distinct from 'array' then raise exception 'Monto especial inválido'; end if;
  n:=jsonb_array_length(tip->'allocations');
  if n not between 1 and 200 or n>amount or (select count(distinct value->>'worker_id') from jsonb_array_elements(tip->'allocations'))<>n then raise exception 'Beneficiarios duplicados o inválidos'; end if;
  allocated:=0;i:=0;
  for allocation in select value from jsonb_array_elements(tip->'allocations') order by value->>'worker_id' loop
   select * into worker from public.propina_workers where id=(allocation->>'worker_id')::uuid and restaurant_id=p_restaurant and active;
   if not found or not exists(select 1 from jsonb_array_elements(entries) e where e->>'worker_id'=allocation->>'worker_id') then raise exception 'El beneficiario debe estar presente y pertenecer al local'; end if;
   if coalesce(allocation->>'amount','') !~ '^[0-9]+$' or (allocation->>'amount')::bigint<=0 then raise exception 'Asignación inválida'; end if;
   if tip->>'method'='equal' and (allocation->>'amount')::bigint<>(amount/n+case when i<amount%n then 1 else 0 end) then raise exception 'Reparto igualitario inválido'; end if;
   allocated:=allocated+(allocation->>'amount')::bigint;i:=i+1;
  end loop;
  if allocated<>amount then raise exception 'Las asignaciones no suman la propina'; end if;
  special:=special+amount;
 end loop;
 if special>gross then raise exception 'Las propinas especiales superan el total de caja'; end if;
 if p_scope='DAY' then
  result_id:=propina_private.propina_save_day(p_restaurant,p_date,gross-special,(p_payload->>'hours')::numeric,entries);
 else
  result_id:=propina_private.propina_save_flex_shift(p_restaurant,p_date,p_scope,gross-special,p_payload->'modes',entries);
 end if;
 rev:=coalesce(old.revision,0)+1;
 insert into propina_private.special_closure_audit(restaurant_id,work_date,scope,actor,reason,previous,replacement)
 values(p_restaurant,p_date,p_scope,auth.uid(),case when old.revision is null then 'Cierre inicial conciliado' else btrim(p_reason) end,coalesce(to_jsonb(old),'{}'),p_payload);
 insert into public.turnia_tip_closures(restaurant_id,work_date,scope,revision,gross_clp,special_clp,payload,request_id,confirmed_by)
 values(p_restaurant,p_date,p_scope,rev,gross,special,p_payload,p_request_id,auth.uid())
 on conflict(restaurant_id,work_date,scope) do update set revision=excluded.revision,gross_clp=excluded.gross_clp,special_clp=excluded.special_clp,payload=excluded.payload,request_id=excluded.request_id,confirmed_by=excluded.confirmed_by,confirmed_at=now();
 delete from public.turnia_special_allocations where restaurant_id=p_restaurant and work_date=p_date and scope=p_scope;
 for tip in select value from jsonb_array_elements(p_payload->'tips') loop
  insert into public.turnia_special_allocations
  select p_restaurant,p_date,p_scope,(tip->>'id')::uuid,w.id,(a->>'amount')::bigint,w.name,w.area_id,ar.name,tip->>'payment'
  from jsonb_array_elements(tip->'allocations') a join public.propina_workers w on w.id=(a->>'worker_id')::uuid and w.restaurant_id=p_restaurant
  join public.propina_areas ar on ar.id=w.area_id and ar.restaurant_id=p_restaurant;
 end loop;
 return jsonb_build_object('revision',rev,'shared',gross-special,'special',special);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.is_platform_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from propina_private.platform_admins where user_id=auth.uid() and active)
$function$;

CREATE OR REPLACE FUNCTION propina_private.is_restaurant_owner(rid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select (select auth.uid()) is not null and exists(select 1 from public.propina_restaurants r
 join public.propina_access a on a.restaurant_id=r.id where r.id=rid and r.active and a.active
 and a.user_id=(select auth.uid()) and a.role='owner' and r.owner_id=(select auth.uid()))
$function$;

CREATE OR REPLACE FUNCTION propina_private.is_turnia_notification_owner()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select auth.uid() is not null and propina_private.is_platform_admin()
  and exists(select 1 from propina_private.turnia_notification_owner p where p.user_id = auth.uid());
$function$;

CREATE OR REPLACE FUNCTION propina_private.membership_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform propina_private.queue_due_membership_reminders();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'restaurant_id',r.id,'restaurant_name',r.name,'membership_id',m.id,'plan_code',m.plan_code,
      'duration_days',m.duration_days,'starts_at',m.starts_at,'expires_at',m.expires_at,
      'days_remaining',greatest(0,ceil(extract(epoch from (m.expires_at-now()))/86400.0)::integer),
      'payment_status',m.payment_status,
      'responsible_email',m.responsible_email,
      'status',case when m.payment_status not in ('trial','paid') then 'payment_pending'
                    when m.expires_at<=now() then 'expired'
                    when m.expires_at<=now()+interval '7 days' then 'expiring' else 'active' end,
      'reminders',(select coalesce(jsonb_agg(jsonb_build_object('id',mr.id,'kind',mr.reminder_kind,'channel',mr.channel,'status',mr.status,'scheduled_for',mr.scheduled_for) order by mr.scheduled_for desc),'[]'::jsonb) from propina_private.membership_reminders mr where mr.membership_id=m.id)
    ) order by r.name)
    from public.propina_restaurants r
    join lateral (select m.* from propina_private.memberships m where m.restaurant_id=r.id order by m.expires_at desc limit 1) m on true
    where r.active and propina_private.can_read_restaurant(r.id)
  ),'[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.normalize_restaurant_profile(data jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
DECLARE result jsonb; k text; value text; max_len integer;
BEGIN
 IF data IS NULL OR jsonb_typeof(data)<>'object' THEN RAISE EXCEPTION 'Revisa los datos del restaurante.'; END IF;
 result:='{}'::jsonb;
 FOR k IN SELECT unnest(ARRAY['legal_name','tax_id','business_type','street_address','city','commune','region','phone','contact_email','manager_name'])
 LOOP
   value:=btrim(coalesce(data->>k,''));
   max_len:=70;
   IF k IN ('street_address','legal_name') THEN max_len:=120; END IF;
   IF k='contact_email' THEN max_len:=254; END IF;
   IF k='manager_name' THEN max_len:=100; END IF;
   IF length(value)>max_len THEN RAISE EXCEPTION 'Uno de los datos del restaurante es demasiado largo.'; END IF;
   IF k='contact_email' AND value<>'' AND value !~* '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
     THEN RAISE EXCEPTION 'Correo de contacto inválido.'; END IF;
   IF k='phone' AND value<>'' AND value !~ '^[+0-9 ()-]{7,30}$'
     THEN RAISE EXCEPTION 'Número de teléfono inválido.'; END IF;
   result:=result||jsonb_build_object(k,value);
 END LOOP;
 RETURN result;
END; $function$;

CREATE OR REPLACE FUNCTION propina_private.owns_special_allocation(rid uuid, wid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select auth.uid() is not null and exists(select 1 from public.propina_access a
 join public.propina_restaurants r on r.id=a.restaurant_id
 where a.user_id=auth.uid() and a.restaurant_id=rid and a.worker_id=wid and a.active and r.active)
$function$;

CREATE OR REPLACE FUNCTION propina_private.payment_context(p_restaurant_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  uid uuid := auth.uid();
  m propina_private.memberships;
  r public.propina_restaurants;
begin
  if uid is null then
    raise exception 'Inicia sesión para continuar.';
  end if;

  if not (
    propina_private.is_platform_admin()
    or exists(
      select 1 from public.propina_access a
      where a.restaurant_id=p_restaurant_id
        and a.user_id=uid
        and a.role='owner'
        and a.active
    )
  ) then
    raise exception 'No tienes permiso para gestionar esta membresía.';
  end if;

  select * into r from public.propina_restaurants where id=p_restaurant_id and active;
  if not found then raise exception 'Restaurante no encontrado.'; end if;

  select * into m
  from propina_private.memberships
  where restaurant_id=p_restaurant_id
  order by expires_at desc
  limit 1;

  if not found then raise exception 'El restaurante no tiene una membresía.'; end if;

  return jsonb_build_object(
    'restaurant_id', r.id,
    'restaurant_name', r.name,
    'membership_id', m.id,
    'duration_days', m.duration_days,
    'price_clp', m.price_clp,
    'payment_status', m.payment_status,
    'expires_at', m.expires_at,
    'responsible_email', m.responsible_email
  );
end
$function$;

CREATE OR REPLACE FUNCTION propina_private.propina_accept_invitation(token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare inv propina_private.invitations; mail text; confirmed timestamptz; uid uuid;
begin
 uid:=(select auth.uid());
 select lower(email),email_confirmed_at into mail,confirmed from auth.users where id=uid;
 if uid is null or confirmed is null then raise exception 'Verifica tu correo antes de activar la cuenta.'; end if;
 select * into inv from propina_private.invitations where token_hash=encode(extensions.digest(token,'sha256'),'hex') and email=mail for update;
 if not found then raise exception 'Invitación no disponible.'; end if;
 if inv.used_at is not null or inv.used_by is not null then raise exception 'Invitación ya utilizada. Cada código se activa una sola vez.'; end if;
 if inv.revoked_at is not null or inv.expires_at<=now() then raise exception 'Invitación no disponible.'; end if;
 if inv.used_at is not null or (inv.reserved_user_id is not null and inv.reserved_user_id<>uid) then raise exception 'Invitación ya utilizada.'; end if;
 if inv.access_role='platform_owner' then
  insert into propina_private.platform_admins(user_id) values(uid);
 elsif inv.access_role='restaurant_owner' then
  insert into propina_private.owner_approvals(user_id,invitation_id,membership_duration_days,membership_price_clp,membership_payment_status)
  values(uid,inv.id,inv.membership_duration_days,inv.membership_price_clp,inv.membership_payment_status)
  on conflict(user_id) do update set invitation_id=excluded.invitation_id,restaurant_id=null,active=true,approved_at=now(),
    membership_duration_days=excluded.membership_duration_days,membership_price_clp=excluded.membership_price_clp,
    membership_payment_status=excluded.membership_payment_status
  where propina_private.owner_approvals.restaurant_id is not null or not propina_private.owner_approvals.active;
  if not found then raise exception 'Ya tienes una autorización pendiente para crear un restaurante.'; end if;
 else
  if not exists(select 1 from public.propina_restaurants where id=inv.restaurant_id and active) then raise exception 'Restaurante no disponible.'; end if;
  perform 1 from public.propina_restaurants where id=inv.restaurant_id for update;
  if inv.worker_id is not null and exists(select 1 from public.propina_access where restaurant_id=inv.restaurant_id and active
    and (user_id=uid or worker_id=inv.worker_id)) then
   raise exception 'La cuenta o el trabajador ya tienen una vinculación activa. Pide al propietario que la revise.';
  end if;
  insert into public.propina_access(user_id,restaurant_id,role,worker_id,read_scope) values(uid,inv.restaurant_id,inv.access_role,inv.worker_id,inv.read_scope)
  on conflict(user_id,restaurant_id) do update set role=excluded.role,active=true,
   worker_id=case when inv.worker_id is not null then inv.worker_id else public.propina_access.worker_id end,
   read_scope=case when inv.worker_id is not null then inv.read_scope else public.propina_access.read_scope end where public.propina_access.role<>'owner';
  if not found then raise exception 'El propietario ya tiene acceso y no puede cambiar de rol por una invitación.'; end if;
  if inv.worker_id is not null then
   update public.propina_access set worker_id=inv.worker_id,read_scope=inv.read_scope where user_id=uid and restaurant_id=inv.restaurant_id;
   insert into propina_private.access_audit(actor,action,target,details) values(uid,'accept_worker_link',inv.id,
    jsonb_build_object('worker_id',inv.worker_id,'visibility',inv.read_scope));
  end if;
 end if;
 update propina_private.invitations set used_by=uid,used_at=now() where id=inv.id;
 insert into propina_private.access_audit(actor,action,target) values(uid,'accept_invitation',inv.id);
 return jsonb_build_object('role',inv.access_role,'restaurant_id',inv.restaurant_id);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_account_context()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=(select auth.uid()); platform boolean;
begin
 if uid is null or not exists(select 1 from auth.users where id=uid and email_confirmed_at is not null) then raise exception 'Inicia sesión y confirma tu correo.'; end if;
 platform:=propina_private.is_platform_admin();
 return jsonb_build_object('display_name',(select coalesce(nullif(raw_user_meta_data->>'display_name',''),nullif(raw_user_meta_data->>'full_name',''),email) from auth.users where id=uid),'platform_admin',platform,'can_create',platform or exists(select 1 from propina_private.owner_approvals where user_id=uid and active and restaurant_id is null),
 'registered_ids',case when platform then coalesce((select jsonb_agg(id) from public.propina_restaurants where owner_id=uid),'[]'::jsonb) else '[]'::jsonb end,
 'restaurants',coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'name',r.name,'role',a.role,'owner_id',r.owner_id,'worker_id',a.worker_id,'worker_name',w.name,'read_scope',case when platform or a.role in ('owner','admin') then 'shared' else a.read_scope end) order by r.created_at)
 from public.propina_restaurants r join public.propina_access a on a.restaurant_id=r.id left join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=r.id where a.user_id=uid and a.active and r.active),'[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_attach_existing_restaurant(restaurant_name text, legacy_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=(select auth.uid()); existing_owner uuid; enabled boolean;
begin
 if uid is null or not propina_private.is_platform_admin() then raise exception 'Solo el dueño de Propina puede conectar los registros anteriores.'; end if;
 if legacy_id is null or length(trim(coalesce(restaurant_name,''))) not between 1 and 80 then raise exception 'Restaurante inválido.'; end if;
 insert into public.propina_restaurants(id,owner_id,name) values(legacy_id,uid,trim(restaurant_name)) on conflict(id) do nothing;
 select owner_id,active into existing_owner,enabled from public.propina_restaurants where id=legacy_id for update;
 if existing_owner<>uid or not enabled then raise exception 'El restaurante ya está registrado o está suspendido.'; end if;
 insert into public.propina_access(user_id,restaurant_id,role) values(uid,legacy_id,'owner') on conflict(user_id,restaurant_id) do update set role='owner',active=true;
 insert into propina_private.access_audit(actor,action,target) values(uid,'attach_existing_restaurant',legacy_id);
 return legacy_id;
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_create_restaurant(restaurant_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare approval propina_private.owner_approvals; rid uuid; platform boolean;
  duration integer := 30; price bigint := 5000; pay_status text := 'trial'; email text;
begin
 platform:=propina_private.is_platform_admin();
 select lower(u.email) into email from auth.users u where u.id=auth.uid();
 if not platform then
  select * into approval from propina_private.owner_approvals where user_id=(select auth.uid()) and active and restaurant_id is null for update;
  if not found then raise exception 'Necesitas autorización para crear un restaurante.'; end if;
  duration:=approval.membership_duration_days; price:=approval.membership_price_clp; pay_status:=approval.membership_payment_status;
 end if;
 insert into public.propina_restaurants(owner_id,name) values((select auth.uid()),trim(restaurant_name)) returning id into rid;
 insert into public.propina_access(user_id,restaurant_id,role) values((select auth.uid()),rid,'owner');
 insert into propina_private.memberships(restaurant_id,plan_code,duration_days,starts_at,expires_at,price_clp,payment_status,responsible_name,responsible_email,created_by)
 values(rid,case when duration=30 then 'monthly' else 'custom' end,duration,now(),now()+(duration||' days')::interval,price,pay_status,coalesce((select coalesce(nullif(u.raw_user_meta_data->>'display_name',''),nullif(u.raw_user_meta_data->>'full_name','')) from auth.users u where u.id=auth.uid()),email),email,auth.uid());
 if not platform then update propina_private.owner_approvals set restaurant_id=rid where user_id=auth.uid(); end if;
 insert into propina_private.access_audit(actor,action,target) values(auth.uid(),'create_restaurant',rid);
 return rid;
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_issue_invitation(invitee_email text, invitee_role text DEFAULT 'restaurant_owner'::text, rid uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare token text; iid uuid; mail text; expiry timestamptz;
begin
 if not propina_private.is_platform_admin() then raise exception 'Solo Nicolás, como dueño de la plataforma, puede autorizar accesos.'; end if;
 mail:=lower(trim(invitee_email));
 if mail !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or length(mail)>254 then raise exception 'Correo inválido.'; end if;
 if invitee_role not in ('restaurant_owner','admin','viewer') then raise exception 'Rol inválido.'; end if;
 if invitee_role in ('admin','viewer') and not exists(select 1 from public.propina_restaurants where id=rid and active) then raise exception 'Restaurante no disponible.'; end if;
 token:=encode(extensions.gen_random_bytes(32),'hex');expiry:=now()+interval '7 days';
 insert into propina_private.invitations(email,token_hash,access_role,restaurant_id,expires_at,created_by)
 values(mail,encode(extensions.digest(token,'sha256'),'hex'),invitee_role,rid,expiry,auth.uid()) returning id into iid;
 insert into propina_private.access_audit(actor,action,target) values(auth.uid(),'issue_invitation',iid);
 return jsonb_build_object('id',iid,'email',mail,'token',token,'expires_at',expiry);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_issue_membership_invitation(invitee_email text, duration_days integer DEFAULT 30, price_clp bigint DEFAULT 5000)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ DECLARE token text; iid uuid; mail text; expiry timestamptz; BEGIN IF auth.uid() IS NULL OR NOT propina_private.is_platform_admin() THEN RAISE EXCEPTION 'Solo el propietario de Propina puede autorizar accesos.' USING ERRCODE='42501'; END IF; mail:=lower(trim(invitee_email)); IF mail IS NULL OR mail !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' OR length(mail)>254 THEN RAISE EXCEPTION 'Correo inválido.'; END IF; IF duration_days IS NULL OR duration_days NOT IN (14,30,90,365) THEN RAISE EXCEPTION 'Duración inválida.'; END IF; IF price_clp IS NULL OR price_clp<0 THEN RAISE EXCEPTION 'Precio inválido.'; END IF; token:=encode(extensions.gen_random_bytes(32),'hex'); expiry:=now()+interval '7 days'; INSERT INTO propina_private.invitations(email,token_hash,access_role,restaurant_id,expires_at,created_by,membership_duration_days,membership_price_clp,membership_payment_status) VALUES(mail,encode(extensions.digest(token,'sha256'),'hex'),'restaurant_owner',null,expiry,auth.uid(),duration_days,price_clp,'pending') RETURNING id INTO iid; INSERT INTO propina_private.access_audit(actor,action,target) VALUES(auth.uid(),'issue_membership_invitation',iid); RETURN jsonb_build_object('id',iid,'email',mail,'token',token,'expires_at',expiry,'duration_days',duration_days,'price_clp',price_clp,'payment_status','pending'); END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_issue_staff_invitation(invitee_email text, invitee_role text, rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare token text; iid uuid; mail text; expiry timestamptz; allowed boolean;
begin
 mail:=lower(trim(invitee_email));
 allowed:=propina_private.is_platform_admin() or exists(select 1 from public.propina_access where user_id=(select auth.uid()) and restaurant_id=rid and role='owner' and active);
 if not allowed then raise exception 'Solo el equipo autorizado puede invitar personas a este restaurante.'; end if;
 if mail !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' or length(mail)>254 then raise exception 'Correo inválido.'; end if;
 if invitee_role not in ('admin','viewer') then raise exception 'Rol inválido.'; end if;
 if not exists(select 1 from public.propina_restaurants where id=rid and active) then raise exception 'Restaurante no disponible.'; end if;
 token:=encode(extensions.gen_random_bytes(32),'hex');expiry:=now()+interval '7 days';
 insert into propina_private.invitations(email,token_hash,access_role,restaurant_id,expires_at,created_by)
 values(mail,encode(extensions.digest(token,'sha256'),'hex'),invitee_role,rid,expiry,(select auth.uid())) returning id into iid;
 insert into propina_private.access_audit(actor,action,target) values((select auth.uid()),'issue_staff_invitation',iid);
 return jsonb_build_object('id',iid,'email',mail,'token',token,'expires_at',expiry);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_issue_worker_invitation(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare mail text:=lower(btrim(coalesce(invitee_email,''))); token text; iid uuid; expiry timestamptz;
begin
 if not propina_private.is_restaurant_owner(rid) then
  raise exception 'Solo el propietario puede invitar una cuenta personal.' using errcode='42501';
 end if;
 if agreement_confirmed is distinct from true or length(btrim(coalesce(agreement_note,''))) not between 10 and 500 then
  raise exception 'Confirma el acuerdo de todos los trabajadores y deja una nota de 10 a 500 caracteres.';
 end if;
 if visibility is null or visibility not in ('personal','shared') then raise exception 'Visibilidad inválida.'; end if;
 if mail !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' or length(mail)>254 then raise exception 'Correo inválido.'; end if;
 perform 1 from public.propina_restaurants where id=rid for update;
 if not exists(select 1 from public.propina_workers where id=target_worker and restaurant_id=rid) then
  raise exception 'El trabajador no pertenece a este restaurante.';
 end if;
 if exists(select 1 from public.propina_access a join auth.users u on u.id=a.user_id
  where a.restaurant_id=rid and a.active and (a.worker_id=target_worker or lower(u.email)=mail)) then
  raise exception 'Ya existe una cuenta activa. Usa Vincular una cuenta existente.';
 end if;
 if exists(select 1 from propina_private.invitations where restaurant_id=rid and worker_id=target_worker
  and email<>mail and used_at is null and revoked_at is null and expires_at>now()) then
  raise exception 'Revoca primero la invitación pendiente de este trabajador.';
 end if;
 update propina_private.invitations set revoked_at=now() where restaurant_id=rid and email=mail
  and used_at is null and revoked_at is null;
 token:=encode(extensions.gen_random_bytes(32),'hex'); expiry:=now()+interval '7 days';
 insert into propina_private.invitations(email,token_hash,access_role,restaurant_id,expires_at,created_by,worker_id,read_scope,agreement_note)
 values(mail,encode(extensions.digest(token,'sha256'),'hex'),'viewer',rid,expiry,auth.uid(),target_worker,visibility,btrim(agreement_note)) returning id into iid;
 insert into propina_private.access_audit(actor,action,target,details)
 values(auth.uid(),'issue_worker_invitation',iid,jsonb_build_object('restaurant_id',rid,'worker_id',target_worker,
  'visibility',visibility,'agreement_note',btrim(agreement_note),'agreement_declared',true));
 return jsonb_build_object('id',iid,'email',mail,'token',token,'expires_at',expiry);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_link_worker(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid; previous jsonb; mail text:=lower(btrim(coalesce(member_email,'')));
begin
 if not propina_private.is_restaurant_owner(rid) then
  raise exception 'Solo el propietario puede vincular cuentas.' using errcode='42501';
 end if;
 if agreement_confirmed is distinct from true or length(btrim(coalesce(agreement_note,''))) not between 10 and 500 then
  raise exception 'Confirma el acuerdo de todos los trabajadores y deja una nota de 10 a 500 caracteres.';
 end if;
 if visibility is null or visibility not in ('personal','shared') then raise exception 'Visibilidad inválida.'; end if;
 -- Lock the restaurant to serialize links and invitations for the same local.
 perform 1 from public.propina_restaurants where id=rid for update;
 select id into uid from auth.users where lower(email)=mail and email_confirmed_at is not null;
 select to_jsonb(a) into previous from public.propina_access a
  where a.user_id=uid and a.restaurant_id=rid and a.active for update;
 if not found then raise exception 'Selecciona una cuenta confirmada con acceso activo.'; end if;
 if previous->>'role'<>'viewer' then raise exception 'La vinculación personal requiere una cuenta de solo consulta.'; end if;
 if not exists(select 1 from public.propina_workers where id=target_worker and restaurant_id=rid) then
  raise exception 'El trabajador no pertenece a este restaurante.';
 end if;
 if exists(select 1 from public.propina_access where restaurant_id=rid and worker_id=target_worker and active and user_id<>uid) then
  raise exception 'Este trabajador ya tiene otra cuenta vinculada.';
 end if;
 if exists(select 1 from propina_private.invitations where restaurant_id=rid and worker_id=target_worker
  and email<>mail and used_at is null and revoked_at is null and expires_at>now()) then
  raise exception 'Revoca primero la invitación pendiente de este trabajador.';
 end if;
 update public.propina_access set worker_id=target_worker,read_scope=visibility where user_id=uid and restaurant_id=rid;
 -- Old invitation codes must not restore broader access after linking.
 update propina_private.invitations set revoked_at=now() where restaurant_id=rid and email=mail
  and used_at is null and revoked_at is null;
 insert into propina_private.access_audit(actor,action,target,details)
 values(auth.uid(),'link_worker',rid,jsonb_build_object('user_id',uid,'worker_id',target_worker,'visibility',visibility,
  'previous_worker_id',previous->'worker_id','previous_visibility',previous->'read_scope',
  'agreement_note',btrim(agreement_note),'agreement_declared',true));
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_list_invitations()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not propina_private.is_platform_admin() then raise exception 'Acceso denegado.'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',id,'email',email,'role',access_role,'expires_at',expires_at,'revoked_at',revoked_at,'used_at',used_at) order by created_at desc) from propina_private.invitations),'[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_manage_member(rid uuid, member_email text, new_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  uid uuid;
  previous text;
  mail text := lower(btrim(coalesce(member_email,'')));
begin
  if not propina_private.is_restaurant_owner(rid) then
    raise exception 'Solo el propietario puede administrar accesos.' using errcode='42501';
  end if;
  if new_role is not null and new_role not in ('admin','viewer') then raise exception 'Rol inválido.'; end if;
  select id into uid from auth.users where lower(email)=mail;
  select role into previous from public.propina_access
  where user_id=uid and restaurant_id=rid and active for update;
  if not found then raise exception 'Esta persona ya no tiene acceso activo. Actualiza la lista.'; end if;
  if previous='owner' then raise exception 'No se puede retirar ni cambiar el rol del propietario.'; end if;
  if new_role is null then
    update public.propina_access set active=false where user_id=uid and restaurant_id=rid;
  else
    update public.propina_access set role=new_role where user_id=uid and restaurant_id=rid;
  end if;
  update propina_private.invitations set revoked_at=now()
  where restaurant_id=rid and email=mail and used_at is null and revoked_at is null;
  insert into propina_private.access_audit(actor,action,target,details)
  values((select auth.uid()),'member_access',rid,jsonb_build_object('email',mail,'before',previous,'after',new_role));
end $function$;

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
END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_platform_snapshot()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF NOT propina_private.is_platform_admin() THEN
    RAISE EXCEPTION 'Este panel es solo para el propietario de Turnia.' USING errcode='42501';
  END IF;
  RETURN jsonb_build_object(
    'invitations',propina_private.propina_list_invitations(),
    'restaurants',coalesce((
      SELECT jsonb_agg(jsonb_build_object(
        'id',r.id,'name',r.name,'email',u.email,'active',r.active,
        'archived_at',r.archived_at,
        'members',(SELECT count(*) FROM public.propina_access a WHERE a.restaurant_id=r.id AND a.active)
      ) ORDER BY r.created_at DESC)
      FROM public.propina_restaurants r JOIN auth.users u ON u.id=r.owner_id
    ),'[]'::jsonb)
  );
END $function$;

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
END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_restaurant_team(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not propina_private.is_restaurant_owner(rid) then raise exception 'Solo el propietario puede consultar los accesos.'; end if;
 return jsonb_build_object('members',coalesce((select jsonb_agg(jsonb_build_object('email',u.email,'role',a.role,'worker_id',a.worker_id,'worker_name',w.name,'read_scope',a.read_scope) order by u.email)
 from public.propina_access a join auth.users u on u.id=a.user_id left join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id where a.restaurant_id=rid and a.active and a.role<>'owner'),'[]'::jsonb),
 'invitations',coalesce((select jsonb_agg(jsonb_build_object('id',id,'email',email,'role',access_role,'worker_id',worker_id,'read_scope',read_scope,'expires_at',expires_at,'used_at',used_at,'revoked_at',revoked_at) order by created_at desc)
 from propina_private.invitations where restaurant_id=rid),'[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_revoke_invitation(iid uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not propina_private.is_platform_admin() then raise exception 'Acceso denegado.'; end if;
 update propina_private.invitations set revoked_at=now() where id=iid;
 insert into propina_private.access_audit(actor,action,target) values(auth.uid(),'revoke_invitation',iid);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_revoke_staff_invitation(rid uuid, iid uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not propina_private.is_restaurant_owner(rid) then raise exception 'Solo el propietario puede revocar invitaciones.'; end if;
 update propina_private.invitations set revoked_at=now() where id=iid and restaurant_id=rid and used_at is null and revoked_at is null;
 if not found then raise exception 'Invitación no disponible.'; end if;
 insert into propina_private.access_audit(actor,action,target) values((select auth.uid()),'revoke_staff_invitation',iid);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_save_day(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb)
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
$function$;

CREATE OR REPLACE FUNCTION propina_private.propina_save_flex_shift(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb)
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
END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_set_restaurant_archive(rid uuid, should_archive boolean, change_reason text, expected_name text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  previous public.propina_restaurants%ROWTYPE;
  reason text := btrim(coalesce(change_reason,''));
BEGIN
  IF NOT propina_private.is_platform_admin() THEN
    RAISE EXCEPTION 'Solo el propietario de Turnia puede archivar restaurantes.' USING errcode='42501';
  END IF;
  IF should_archive IS NULL OR char_length(reason) NOT BETWEEN 3 AND 500 THEN
    RAISE EXCEPTION 'Indica un motivo de entre 3 y 500 caracteres.';
  END IF;
  SELECT * INTO previous FROM public.propina_restaurants WHERE id=rid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Restaurante no encontrado.'; END IF;
  IF btrim(coalesce(expected_name,'')) <> previous.name THEN
    RAISE EXCEPTION 'El nombre de confirmación no coincide con el restaurante.';
  END IF;
  IF should_archive THEN
    IF previous.archived_at IS NOT NULL THEN RAISE EXCEPTION 'El restaurante ya está archivado.'; END IF;
    UPDATE public.propina_restaurants
      SET active=false, archived_at=now(), archived_prior_active=previous.active
      WHERE id=rid;
  ELSE
    IF previous.archived_at IS NULL THEN RAISE EXCEPTION 'El restaurante no está archivado.'; END IF;
    UPDATE public.propina_restaurants
      SET active=coalesce(previous.archived_prior_active,true),
          archived_at=NULL, archived_prior_active=NULL
      WHERE id=rid;
  END IF;
  INSERT INTO propina_private.access_audit(actor,action,target,details)
  VALUES ((select auth.uid()),case when should_archive then 'archive_restaurant' else 'restore_restaurant' end,
    rid,jsonb_build_object('name',previous.name,'reason',reason,
      'previous_active',previous.active,'archived_at_before',previous.archived_at));
END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_set_restaurant_status(rid uuid, enabled boolean, change_reason text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE previous public.propina_restaurants%ROWTYPE;
BEGIN
  IF NOT propina_private.is_platform_admin() THEN
    RAISE EXCEPTION 'Solo el propietario de Turnia puede cambiar el estado de un restaurante.' USING errcode='42501';
  END IF;
  IF enabled IS NULL OR length(trim(coalesce(change_reason,''))) NOT BETWEEN 3 AND 500 THEN
    RAISE EXCEPTION 'Indica un motivo de entre 3 y 500 caracteres.';
  END IF;
  SELECT * INTO previous FROM public.propina_restaurants WHERE id=rid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Restaurante no encontrado.'; END IF;
  IF previous.archived_at IS NOT NULL THEN
    RAISE EXCEPTION 'Este restaurante está archivado. Usa Restaurar.';
  END IF;
  UPDATE public.propina_restaurants SET active=enabled WHERE id=rid;
  INSERT INTO propina_private.access_audit(actor,action,target,details)
  VALUES ((select auth.uid()),'restaurant_status',rid,jsonb_build_object(
    'before',previous.active,'after',enabled,'reason',trim(change_reason)));
END $function$;

CREATE OR REPLACE FUNCTION propina_private.propina_update_restaurant_name(p_restaurant_id uuid, p_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  uid uuid := (select auth.uid());
  clean_name text := btrim(regexp_replace(coalesce(p_name,''), '\s+', ' ', 'g'));
  previous_name text;
begin
  if uid is null or not exists(select 1 from auth.users where id=uid and email_confirmed_at is not null) then
    raise exception 'Debes iniciar sesión con el correo confirmado.' using errcode='42501';
  end if;
  if p_restaurant_id is null or char_length(clean_name) not between 2 and 80 then
    raise exception 'El nombre del restaurante debe tener entre 2 y 80 caracteres.';
  end if;
  select r.name into previous_name from public.propina_restaurants r
  join public.propina_access a on a.restaurant_id=r.id
  where r.id=p_restaurant_id and r.active and r.owner_id=uid
    and a.user_id=uid and a.active and a.role='owner'
  for update of r, a;
  if not found then
    raise exception 'Solo el propietario autorizado puede editar este restaurante.' using errcode='42501';
  end if;
  if previous_name is distinct from clean_name then
    update public.propina_restaurants set name=clean_name where id=p_restaurant_id;
    insert into propina_private.access_audit(actor,action,target,details)
    values(uid,'rename_restaurant',p_restaurant_id,jsonb_build_object('previous_name',previous_name,'new_name',clean_name));
  end if;
  return jsonb_build_object('id',p_restaurant_id,'name',clean_name);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.queue_due_membership_reminders()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare inserted_count integer;
begin
  with due as (
    select m.id, m.responsible_email,
      case when m.expires_at <= now() then 'expired'
           when m.expires_at <= now() + interval '1 day' then '1_day'
           when m.expires_at <= now() + interval '3 days' then '3_days'
           when m.expires_at <= now() + interval '7 days' then '7_days' end as kind
    from propina_private.memberships m
    where m.payment_status in ('trial','paid') and m.expires_at <= now() + interval '7 days'
  )
  insert into propina_private.membership_reminders(membership_id,reminder_kind,channel,recipient_email)
  select id,kind,channel,responsible_email
  from due cross join (values ('in_app'),('email')) as channels(channel)
  where kind is not null
  on conflict (membership_id,reminder_kind,channel) do nothing;
  get diagnostics inserted_count = row_count;
  return inserted_count;
end $function$;

CREATE OR REPLACE FUNCTION propina_private.register_mp_subscription(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  m propina_private.memberships;
begin
  if coalesce(auth.jwt() ->> 'role', '') <> 'service_role' then
    raise exception 'Solo el backend puede registrar suscripciones.';
  end if;

  select * into m
  from propina_private.memberships
  where restaurant_id=p_restaurant_id
  order by expires_at desc
  limit 1;

  if not found then raise exception 'Membresía no encontrada.'; end if;

  update propina_private.memberships
  set mp_preapproval_id=p_preapproval_id,
      mp_external_reference=p_external_reference,
      mp_status=p_status,
      payment_status=case when p_status in ('authorized','active') then 'pending' else 'pending' end
  where id=m.id;

  return jsonb_build_object('membership_id',m.id,'preapproval_id',p_preapproval_id,'status',p_status);
end
$function$;

CREATE OR REPLACE FUNCTION propina_private.renew_membership(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint DEFAULT 5000, p_payment_status text DEFAULT 'pending'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ DECLARE current_m propina_private.memberships; new_m propina_private.memberships; BEGIN IF auth.uid() IS NULL OR NOT propina_private.is_platform_admin() THEN RAISE EXCEPTION 'Solo el propietario de Propina puede gestionar renovaciones manuales.' USING ERRCODE='42501'; END IF; IF p_payment_status IS DISTINCT FROM 'pending' THEN RAISE EXCEPTION 'El pago debe ser verificado por el backend; la renovación manual solo admite pendiente.' USING ERRCODE='42501'; END IF; IF p_duration_days IS NULL OR p_duration_days NOT IN (14,30,90,365) OR p_price_clp IS NULL OR p_price_clp<0 THEN RAISE EXCEPTION 'Duración o precio inválido.'; END IF; PERFORM 1 FROM public.propina_restaurants WHERE id=p_restaurant_id AND active FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Restaurante no disponible.'; END IF; SELECT * INTO current_m FROM propina_private.memberships WHERE restaurant_id=p_restaurant_id ORDER BY expires_at DESC LIMIT 1; IF NOT FOUND THEN RAISE EXCEPTION 'Membresía no encontrada.'; END IF; INSERT INTO propina_private.memberships(restaurant_id,plan_code,duration_days,starts_at,expires_at,price_clp,payment_status,responsible_email,renewed_from,created_by) VALUES(p_restaurant_id,CASE WHEN p_duration_days=14 THEN 'biweekly' WHEN p_duration_days=30 THEN 'monthly' WHEN p_duration_days=90 THEN 'quarterly' ELSE 'annual' END,p_duration_days,greatest(now(),current_m.expires_at),greatest(now(),current_m.expires_at)+make_interval(days=>p_duration_days),p_price_clp,'pending',current_m.responsible_email,current_m.id,auth.uid()) RETURNING * INTO new_m; RETURN jsonb_build_object('membership_id',new_m.id,'starts_at',new_m.starts_at,'expires_at',new_m.expires_at,'payment_status',new_m.payment_status); END $function$;

CREATE OR REPLACE FUNCTION propina_private.self_signup_enabled()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE((SELECT self_registration_enabled
                   FROM propina_private.turnia_runtime_flags WHERE id=1),FALSE)
$function$;

CREATE OR REPLACE FUNCTION propina_private.test_signup_allowed(p_email text, p_meta jsonb)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 SELECT COALESCE(
   p_meta->>'turnia_test_token' ~ '^[0-9a-f]{64}$'
   AND propina_private.valid_self_registration(p_meta)
   AND EXISTS (
     SELECT 1 FROM propina_private.turnia_test_signup_tokens t
     WHERE t.token_hash = encode(extensions.digest(p_meta->>'turnia_test_token','sha256'),'hex')
       AND t.email_hash = encode(extensions.digest(lower(btrim(p_email)),'sha256'),'hex')
       AND t.expires_at>now() AND t.consumed_at IS NULL
   ),FALSE)
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_can_manage_menu(rid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select auth.uid() is not null
 and exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null)
 and propina_private.can_edit_restaurant(rid)
 and exists(select 1 from public.propina_restaurants where id=rid and active and archived_at is null)
 and not exists(select 1 from propina_private.turnia_worker_teams where restaurant_id=rid);
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_can_open_support(rid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select auth.uid() is not null and exists (
  select 1 from public.propina_access a
  join public.propina_restaurants r on r.id=a.restaurant_id
  join auth.users u on u.id=a.user_id
  where a.user_id=auth.uid() and a.restaurant_id=rid and a.active
    and r.active and r.archived_at is null and u.email_confirmed_at is not null
 );
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_claim_invitation_email(token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE inv propina_private.invitations; uid uuid := auth.uid();
BEGIN
 IF uid IS NULL OR NOT EXISTS(SELECT 1 FROM auth.users WHERE id=uid AND email_confirmed_at IS NOT NULL)
 THEN RAISE EXCEPTION 'Inicia sesión y confirma tu correo.' USING ERRCODE='42501'; END IF;
 IF token IS NULL OR token !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Código inválido.'; END IF;
 SELECT * INTO inv FROM propina_private.invitations
 WHERE token_hash=encode(extensions.digest(token,'sha256'),'hex') FOR UPDATE;
 IF NOT FOUND OR inv.used_at IS NOT NULL OR inv.revoked_at IS NOT NULL OR inv.expires_at<=now()
 THEN RAISE EXCEPTION 'Invitación no disponible.' USING ERRCODE='42501'; END IF;
 IF NOT propina_private.is_platform_admin() AND NOT (
   inv.created_by=uid AND EXISTS(SELECT 1 FROM public.propina_access a JOIN public.propina_restaurants r ON r.id=a.restaurant_id
     WHERE a.user_id=uid AND a.restaurant_id=inv.restaurant_id AND a.role='owner' AND a.active AND r.active)
 ) THEN RAISE EXCEPTION 'No puedes enviar esta invitación.' USING ERRCODE='42501'; END IF;
 IF inv.email_last_attempt_at > now()-interval '60 seconds' THEN RAISE EXCEPTION 'Espera un minuto antes de reenviar.'; END IF;
 UPDATE propina_private.invitations SET email_attempts=email_attempts+1,email_last_attempt_at=now(),email_status='sending' WHERE id=inv.id;
 RETURN jsonb_build_object('id',inv.id,'email',inv.email,'attempt',inv.email_attempts+1,
   'existing_account',EXISTS(SELECT 1 FROM auth.users WHERE lower(email)=inv.email));
END; $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_complete_verified_payment(p_reference text, p_provider_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE attempt propina_private.turnia_checkout_attempts; payment_id text;
BEGIN
 IF COALESCE(auth.role(),'') <> 'service_role' THEN
   RAISE EXCEPTION 'Solo servidor' USING ERRCODE='42501';
 END IF;
 SELECT * INTO attempt FROM propina_private.turnia_checkout_attempts
 WHERE external_reference=p_reference FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Orden no registrada'; END IF;
 IF p_live_mode IS DISTINCT FROM false OR attempt.mode<>'sandbox'
    OR p_currency IS DISTINCT FROM 'CLP'
    OR p_amount IS DISTINCT FROM attempt.price_clp
    OR p_provider_payment_id IS NULL OR length(p_provider_payment_id)<1
    OR attempt.provider_preapproval_id IS DISTINCT FROM p_subscription THEN
   RAISE EXCEPTION 'Pago de prueba no verificable';
 END IF;
 -- Mercado Pago may retry the same signed notification. Repeated successful
 -- notifications must not create a second restaurant or return an error.
 IF attempt.status='completed' THEN
   IF EXISTS (
      SELECT 1 FROM propina_private.turnia_verified_payments vp
      WHERE vp.provider_payment_id=p_provider_payment_id
        AND vp.external_reference=p_reference
        AND vp.user_id=attempt.user_id
        AND vp.applied_at IS NOT NULL
   ) THEN
     RETURN jsonb_build_object(
       'status','already_active',
       'restaurant_id',(
         SELECT vp.restaurant_id FROM propina_private.turnia_verified_payments vp
         WHERE vp.provider_payment_id=p_provider_payment_id
           AND vp.external_reference=p_reference
       ));
   END IF;
   RAISE EXCEPTION 'Orden completada con una transacción diferente';
 END IF;
 IF attempt.status <> 'pending' THEN
   RAISE EXCEPTION 'Orden no disponible para pago';
 END IF;
 INSERT INTO propina_private.turnia_verified_payments
  (user_id,provider,provider_payment_id,provider_subscription_id,external_reference,
   currency,amount_clp,live_mode,provider_status)
 VALUES(attempt.user_id,'mercadopago',p_provider_payment_id,p_subscription,
    p_reference,p_currency,p_amount,false,'approved')
 ON CONFLICT(provider_payment_id) DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM propina_private.turnia_verified_payments p
   WHERE p.provider_payment_id=p_provider_payment_id AND p.external_reference=p_reference
     AND p.user_id=attempt.user_id) THEN
  RAISE EXCEPTION 'Pago duplicado o referencia inconsistente';
 END IF;
 UPDATE propina_private.turnia_checkout_attempts SET status='completed'
 WHERE id=attempt.id;
 -- Activation remains blocked until separately authorized with runtime flags.
 RETURN propina_private.activate_verified_registration(p_provider_payment_id);
END $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_enqueue_support_email()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  insert into public.turnia_support_email_outbox (ticket_id)
  values (new.id) on conflict (ticket_id) do nothing;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_finish_invitation_email(invitation_id uuid, attempt integer, delivered_to_smtp boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF (auth.jwt()->>'role') IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Solo el servidor puede registrar el envío.' USING ERRCODE='42501'; END IF;
 UPDATE propina_private.invitations SET email_status=CASE WHEN delivered_to_smtp THEN 'sent' ELSE 'failed' END,
 email_sent_at=CASE WHEN delivered_to_smtp THEN now() ELSE email_sent_at END
 WHERE id=invitation_id AND email_attempts=attempt AND email_status='sending';
 IF NOT FOUND THEN RAISE EXCEPTION 'Estado de envío cambiado.'; END IF;
END; $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_menu_admin(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m propina_private.turnia_menus%rowtype;
begin
 if not propina_private.turnia_can_manage_menu(rid) then raise exception 'No tienes permiso para administrar esta carta.' using errcode='42501'; end if;
 select * into m from propina_private.turnia_menus where restaurant_id=rid;
 if not found then return jsonb_build_object('revision',0,'public_code',null,'published',false,'draft',null); end if;
 return jsonb_build_object('revision',m.revision,'public_code',m.public_code,'published',m.published is not null,
 'published_at',m.published_at,'draft',m.draft,'has_draft_changes',m.draft is distinct from m.published);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_menu_image_ok(url text, rid uuid)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
 select url='' or url ~ ('^https://nyqbftnnbdqiiipvkixo[.]supabase[.]co/storage/v1/object/public/turnia-menu-images/' || rid::text || '/[a-f0-9-]{36}[.](jpg|png|webp)$');
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_menu_save(rid uuid, doc jsonb, expected_revision integer, action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m propina_private.turnia_menus%rowtype; clean jsonb;
begin
 if not propina_private.turnia_can_manage_menu(rid) then raise exception 'No tienes permiso para administrar esta carta.' using errcode='42501'; end if;
 if action is null or action not in ('draft','publish','unpublish') or expected_revision is null or expected_revision<0 then raise exception 'Acción inválida.'; end if;
 perform 1 from public.propina_restaurants where id=rid for update;
 -- Recheck after lock; a concurrent revocation/suspension must not permit a stale save.
 if not propina_private.turnia_can_manage_menu(rid) then raise exception 'El acceso al restaurante cambió.' using errcode='42501'; end if;
 select * into m from propina_private.turnia_menus where restaurant_id=rid for update;
 if coalesce(m.revision,0)<>expected_revision then raise exception 'La carta cambió en otra sesión. Recarga antes de guardar.' using errcode='40001'; end if;
 if action='unpublish' then
  if m.restaurant_id is null then raise exception 'No hay una carta guardada.'; end if;
  update propina_private.turnia_menus set published=null,published_at=null,revision=revision+1,updated_by=auth.uid(),updated_at=now() where restaurant_id=rid;
 else
  clean:=propina_private.turnia_validate_menu(doc,rid);
  if action='publish' and not exists(select 1 from jsonb_array_elements(clean->'categories') c,
   jsonb_array_elements(c->'items') i where (c->>'visible')::boolean and (i->>'visible')::boolean) then
   raise exception 'Agrega al menos un producto visible antes de publicar.';
  end if;
  insert into propina_private.turnia_menus(restaurant_id,draft,published,published_at,updated_by)
  values(rid,clean,case when action='publish' then clean end,case when action='publish' then now() end,auth.uid())
  on conflict(restaurant_id) do update set draft=excluded.draft,
   published=case when action='publish' then clean else turnia_menus.published end,
   published_at=case when action='publish' then now() else turnia_menus.published_at end,
   revision=turnia_menus.revision+1,updated_by=auth.uid(),updated_at=now();
 end if;
 return propina_private.turnia_menu_admin(rid);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_menu_upload_allowed(object_name text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare rid uuid;
begin
 if object_name !~ '^[a-f0-9-]{36}/[a-f0-9-]{36}[.](jpg|png|webp)$' then return false; end if;
 begin rid:=split_part(object_name,'/',1)::uuid; exception when invalid_text_representation then return false; end;
 return propina_private.turnia_can_manage_menu(rid);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_register_checkout(p_user_id uuid, p_reference text, p_price bigint)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE result_id uuid;
BEGIN
 IF COALESCE(auth.role(),'') <> 'service_role' THEN
  RAISE EXCEPTION 'Solo servidor' USING ERRCODE='42501';
 END IF;
 IF NOT COALESCE((SELECT sandbox_checkout_enabled AND sandbox_test_user_id=p_user_id
  FROM propina_private.turnia_runtime_flags WHERE id=1),false) THEN
  RAISE EXCEPTION 'Checkout de pruebas no autorizado' USING ERRCODE='42501';
 END IF;
 IF p_reference !~ ('^turnia:' || p_user_id::text || ':[a-f0-9-]{36}$')
    OR p_price <> 5000 THEN RAISE EXCEPTION 'Orden inválida'; END IF;
 IF NOT EXISTS(SELECT 1 FROM propina_private.turnia_registrations r
   JOIN auth.users u ON u.id=r.user_id WHERE r.user_id=p_user_id
   AND r.status='pending_payment' AND u.email_confirmed_at IS NOT NULL)
 THEN RAISE EXCEPTION 'Cliente no elegible'; END IF;
 INSERT INTO propina_private.turnia_checkout_attempts(user_id,external_reference,price_clp)
 VALUES(p_user_id,p_reference,p_price) RETURNING id INTO result_id;
 RETURN result_id;
END $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_registration_status()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT (SELECT jsonb_build_object(
    'status',r.status,'restaurant_name',r.restaurant_name,
    'plan_code',r.plan_code,'price_clp',r.price_clp)
    FROM propina_private.turnia_registrations r
    WHERE r.user_id = (SELECT auth.uid()))
$function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_validate_invitation_account(token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE inv propina_private.invitations; mail text; confirmed timestamptz; password_empty boolean; uid uuid := auth.uid();
BEGIN
 SELECT lower(email),email_confirmed_at,coalesce(encrypted_password,'')='' INTO mail,confirmed,password_empty FROM auth.users WHERE id=uid;
 IF uid IS NULL OR confirmed IS NULL THEN RAISE EXCEPTION 'Primero confirma tu correo.' USING ERRCODE='42501'; END IF;
 IF token IS NULL OR token !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Código inválido.'; END IF;
 SELECT * INTO inv FROM propina_private.invitations WHERE email=mail AND token_hash=encode(extensions.digest(token,'sha256'),'hex')
 AND used_at IS NULL AND revoked_at IS NULL AND expires_at>now()
 AND (reserved_user_id IS NULL OR reserved_user_id=uid);
 IF NOT FOUND THEN RAISE EXCEPTION 'Invitación vencida, revocada, utilizada o de otro correo.' USING ERRCODE='42501'; END IF;
 RETURN jsonb_build_object('needs_password',password_empty);
END; $function$;

CREATE OR REPLACE FUNCTION propina_private.turnia_validate_menu(doc jsonb, rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare cat jsonb; item jsonb; cats jsonb:='[]'; items jsonb; ids text[]:='{}'; ident text; total integer:=0;
begin
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>262144 then raise exception 'Carta inválida o demasiado grande.'; end if;
 if jsonb_typeof(doc->'name') is distinct from 'string' or length(btrim(doc->>'name')) not between 2 and 80
 or jsonb_typeof(doc->'intro') is distinct from 'string' or length(doc->>'intro')>500
 or jsonb_typeof(doc->'footer') is distinct from 'string' or length(doc->>'footer')>300
 or jsonb_typeof(doc->'accent') is distinct from 'string' or doc->>'accent' !~ '^#[a-fA-F0-9]{6}$'
 or jsonb_typeof(doc->'logo') is distinct from 'string' or not propina_private.turnia_menu_image_ok(doc->>'logo',rid)
 or jsonb_typeof(doc->'categories') is distinct from 'array' then raise exception 'Revisa el nombre, los textos, el color y el logo de la carta.'; end if;
 if jsonb_array_length(doc->'categories')>30 then raise exception 'Máximo 30 categorías.'; end if;
 for cat in select value from jsonb_array_elements(doc->'categories') loop
  if jsonb_typeof(cat)<>'object' or jsonb_typeof(cat->'name') is distinct from 'string' or length(btrim(cat->>'name')) not between 1 and 70
  or jsonb_typeof(cat->'visible') is distinct from 'boolean' or jsonb_typeof(cat->'items') is distinct from 'array'
  or cat->>'id' is null then raise exception 'Categoría inválida.'; end if;
  ident:=((cat->>'id')::uuid)::text;
  if ident=any(ids) then raise exception 'Identificador repetido.'; end if; ids:=array_append(ids,ident);
  items:='[]';
  for item in select value from jsonb_array_elements(cat->'items') loop
   total:=total+1;
   if total>300 then raise exception 'Máximo 300 productos.'; end if;
   if jsonb_typeof(item)<>'object' or item->>'id' is null
   or jsonb_typeof(item->'name') is distinct from 'string' or length(btrim(item->>'name')) not between 1 and 100
   or jsonb_typeof(item->'description') is distinct from 'string' or length(item->>'description')>500
   or jsonb_typeof(item->'price') is distinct from 'number' or item->>'price' !~ '^[0-9]+$'
   or (item->>'price')::numeric>100000000
   or jsonb_typeof(item->'available') is distinct from 'boolean' or jsonb_typeof(item->'visible') is distinct from 'boolean'
   or jsonb_typeof(item->'image') is distinct from 'string' or not propina_private.turnia_menu_image_ok(item->>'image',rid)
   then raise exception 'Revisa nombre, precio entero, descripción y fotografía del producto.'; end if;
   ident:=((item->>'id')::uuid)::text;
   if ident=any(ids) then raise exception 'Identificador repetido.'; end if; ids:=array_append(ids,ident);
   -- Explicit allowlist: private fields/extra keys can never enter the public document.
   items:=items||jsonb_build_array(jsonb_build_object('id',ident,'name',btrim(item->>'name'),
    'description',btrim(item->>'description'),'price',(item->>'price')::bigint,
    'available',(item->>'available')::boolean,'visible',(item->>'visible')::boolean,'image',item->>'image'));
  end loop;
  cats:=cats||jsonb_build_array(jsonb_build_object('id',cat->>'id','name',btrim(cat->>'name'),'visible',(cat->>'visible')::boolean,'items',items));
 end loop;
 return jsonb_build_object('name',btrim(doc->>'name'),'intro',btrim(doc->>'intro'),'footer',btrim(doc->>'footer'),
 'accent',lower(doc->>'accent'),'logo',doc->>'logo','categories',cats);
end $function$;

CREATE OR REPLACE FUNCTION propina_private.valid_self_registration(meta jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT COALESCE(meta->>'turnia_registration' = 'v1'
    AND meta->>'plan_code' = 'monthly'
    AND meta->>'accept_terms' = 'true'
    AND length(btrim(meta->>'first_name')) BETWEEN 2 AND 70
    AND length(btrim(meta->>'last_name')) BETWEEN 2 AND 90
    AND length(btrim(meta->>'phone')) BETWEEN 8 AND 25
    AND length(btrim(meta->>'restaurant_name')) BETWEEN 2 AND 80
    AND meta->>'business_type' IN ('Restaurante','Cafetería','Bar','Hotel','Otro')
    AND length(btrim(meta->>'city')) BETWEEN 2 AND 100
    AND length(btrim(meta->>'commune')) BETWEEN 2 AND 100
    AND length(COALESCE(meta->>'rut','')) <= 12
    AND length(COALESCE(meta->>'street','')) <= 180
    AND COALESCE(meta->>'staff','') IN ('','1 a 5 personas','6 a 15 personas','16 a 30 personas','Más de 30')
  , FALSE)
$function$;

CREATE OR REPLACE FUNCTION propina_private.valid_worker_team_signup(meta jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    jsonb_typeof(meta) = 'object'
    AND meta->>'turnia_team_setup' = 'v1'
    AND meta->>'turnia_registration' IS NULL
    AND meta->>'propina_invitation' IS NULL
    AND meta->>'turnia_test_token' IS NULL
    AND length(btrim(meta->>'display_name')) BETWEEN 2 AND 80
    AND length(btrim(meta->>'turnia_team_name')) BETWEEN 2 AND 80
  , FALSE)
$function$;

CREATE OR REPLACE FUNCTION propina_private.validate_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE inv propina_private.invitations; credential text;
BEGIN
 IF new.email IS NOT NULL AND new.raw_user_meta_data->>'propina_invitation' IS NULL
   AND (
        propina_private.valid_worker_team_signup(new.raw_user_meta_data)
       OR (propina_private.self_signup_enabled()
            AND propina_private.valid_self_registration(new.raw_user_meta_data))
       OR propina_private.test_signup_allowed(new.email,new.raw_user_meta_data)
   ) THEN
   RETURN new;
 END IF;
 credential := new.raw_user_meta_data->>'propina_invitation';
 IF new.email IS NULL OR credential IS NULL OR credential !~ '^[a-f0-9]{64}$' THEN
   RAISE EXCEPTION 'Necesitas una invitación o un registro de equipo válido.'
     USING errcode='42501';
 END IF;
 SELECT * INTO inv FROM propina_private.invitations
 WHERE email=lower(btrim(new.email))
   AND token_hash=encode(extensions.digest(credential,'sha256'),'hex')
   AND revoked_at IS NULL AND used_at IS NULL AND expires_at>now()
   AND (reserved_user_id IS NULL OR reserved_user_id=new.id) FOR UPDATE;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Invitación no disponible para este correo.' USING errcode='42501';
 END IF;
 UPDATE propina_private.invitations SET reserved_user_id=new.id WHERE id=inv.id;
 RETURN new;
END $function$;

CREATE OR REPLACE FUNCTION public.propina_accept_invitation(token text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_accept_invitation(token) $function$;

CREATE OR REPLACE FUNCTION public.propina_account_context()
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_account_context() $function$;

CREATE OR REPLACE FUNCTION public.propina_apply_mercadopago_event(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text DEFAULT NULL::text, p_raw jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select propina_private.apply_mercadopago_event(p_preapproval_id,p_event_type,p_event_id,p_status,p_payment_id,p_raw)
$function$;

CREATE OR REPLACE FUNCTION public.propina_attach_existing_restaurant(restaurant_name text, legacy_id uuid)
 RETURNS uuid
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_attach_existing_restaurant(restaurant_name,legacy_id) $function$;

CREATE OR REPLACE FUNCTION public.propina_before_user_created(event jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE inv propina_private.invitations;
        mail text; token text; meta jsonb;
BEGIN
 mail := lower(btrim(event->'user'->>'email'));
 meta := event->'user'->'user_metadata';
 token := meta->>'propina_invitation';
 IF token IS NULL OR token !~ '^[a-f0-9]{64}$' THEN
   IF mail IS NOT NULL AND
      (propina_private.valid_worker_team_signup(meta)
       OR (propina_private.self_signup_enabled()
            AND propina_private.valid_self_registration(meta))
       OR propina_private.test_signup_allowed(mail,meta)) THEN
     RETURN '{}'::jsonb;
   END IF;
   RETURN jsonb_build_object('error',jsonb_build_object('http_code',403,
     'message','Necesitas una invitación válida o un registro de equipo válido.'));
 END IF;
 SELECT * INTO inv FROM propina_private.invitations
 WHERE email=mail AND token_hash=encode(extensions.digest(token,'sha256'),'hex')
   AND revoked_at IS NULL AND used_at IS NULL AND expires_at>now()
   AND reserved_user_id IS NULL FOR UPDATE;
 IF NOT FOUND THEN
   RETURN jsonb_build_object('error',jsonb_build_object('http_code',403,
     'message','La invitación no es válida, venció o ya fue utilizada.'));
 END IF;
 UPDATE propina_private.invitations
 SET reserved_user_id=(event->'user'->>'id')::uuid WHERE id=inv.id;
 RETURN '{}'::jsonb;
END $function$;

CREATE OR REPLACE FUNCTION public.propina_create_restaurant(restaurant_name text)
 RETURNS uuid
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_create_restaurant(restaurant_name) $function$;

CREATE OR REPLACE FUNCTION public.propina_create_restaurant_with_profile(restaurant_name text, profile jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE rid uuid; payload jsonb; cleaned text;
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM auth.users WHERE id=auth.uid() AND email_confirmed_at IS NOT NULL)
 THEN RAISE EXCEPTION 'Primero confirma tu correo.' USING ERRCODE='42501'; END IF;
 cleaned:=btrim(regexp_replace(coalesce(restaurant_name,''),'\s+',' ','g'));
 IF char_length(cleaned) NOT BETWEEN 2 AND 80 THEN RAISE EXCEPTION 'El nombre del restaurante debe tener entre 2 y 80 caracteres.'; END IF;
 payload:=propina_private.normalize_restaurant_profile(profile);
 IF payload->>'city'='' OR payload->>'region'='' OR payload->>'phone'='' THEN
   RAISE EXCEPTION 'Completa ciudad, región y teléfono del restaurante.';
 END IF;
 rid:=propina_private.propina_create_restaurant(cleaned);
 INSERT INTO propina_private.restaurant_business_profiles(
 restaurant_id,legal_name,tax_id,business_type,street_address,city,commune,region,phone,contact_email,manager_name)
 SELECT rid,legal_name,tax_id,business_type,street_address,city,commune,region,phone,contact_email,manager_name
 FROM jsonb_to_record(payload) AS x(legal_name text,tax_id text,business_type text,street_address text,city text,commune text,region text,phone text,contact_email text,manager_name text);
 RETURN rid;
END; $function$;

CREATE OR REPLACE FUNCTION public.propina_issue_invitation(invitee_email text, invitee_role text DEFAULT 'restaurant_owner'::text, rid uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_issue_invitation(invitee_email,invitee_role,rid) $function$;

CREATE OR REPLACE FUNCTION public.propina_issue_membership_invitation(invitee_email text, duration_days integer DEFAULT 30, price_clp bigint DEFAULT 5000)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_issue_membership_invitation(invitee_email,duration_days,price_clp) $function$;

CREATE OR REPLACE FUNCTION public.propina_issue_staff_invitation(invitee_email text, invitee_role text, rid uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_issue_staff_invitation(invitee_email,invitee_role,rid) $function$;

CREATE OR REPLACE FUNCTION public.propina_issue_worker_invitation(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_issue_worker_invitation(rid,invitee_email,target_worker,visibility,agreement_confirmed,agreement_note) $function$;

CREATE OR REPLACE FUNCTION public.propina_link_worker(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_link_worker(rid,member_email,target_worker,visibility,agreement_confirmed,agreement_note) $function$;

CREATE OR REPLACE FUNCTION public.propina_list_invitations()
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_list_invitations() $function$;

CREATE OR REPLACE FUNCTION public.propina_manage_member(rid uuid, member_email text, new_role text)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_manage_member(rid,member_email,new_role) $function$;

CREATE OR REPLACE FUNCTION public.propina_membership_context()
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ select propina_private.membership_context() $function$;

CREATE OR REPLACE FUNCTION public.propina_my_tips(rid uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_my_tips(rid) $function$;

CREATE OR REPLACE FUNCTION public.propina_payment_context(p_restaurant_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select propina_private.payment_context(p_restaurant_id)
$function$;

CREATE OR REPLACE FUNCTION public.propina_platform_snapshot()
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_platform_snapshot() $function$;

CREATE OR REPLACE FUNCTION public.propina_register_mp_subscription(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select propina_private.register_mp_subscription(p_restaurant_id,p_preapproval_id,p_external_reference,p_status)
$function$;

CREATE OR REPLACE FUNCTION public.propina_renew_membership(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint DEFAULT 5000, p_payment_status text DEFAULT 'pending'::text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.renew_membership(p_restaurant_id,p_duration_days,p_price_clp,p_payment_status) $function$;

CREATE OR REPLACE FUNCTION public.propina_restaurant_business_profile(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(
 SELECT 1 FROM public.propina_access a JOIN public.propina_restaurants r ON r.id=a.restaurant_id
 WHERE a.restaurant_id=rid AND a.user_id=auth.uid() AND a.role='owner' AND a.active AND r.active
 ) THEN RAISE EXCEPTION 'Solo el propietario puede consultar estos datos.' USING ERRCODE='42501'; END IF;
 RETURN coalesce(
  (SELECT to_jsonb(p)-'restaurant_id'-'created_at'-'updated_at'
    FROM propina_private.restaurant_business_profiles p WHERE p.restaurant_id=rid),
  '{}'::jsonb
 );
END; $function$;

CREATE OR REPLACE FUNCTION public.propina_restaurant_team(rid uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_restaurant_team(rid) $function$;

CREATE OR REPLACE FUNCTION public.propina_revoke_invitation(iid uuid)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_revoke_invitation(iid) $function$;

CREATE OR REPLACE FUNCTION public.propina_revoke_staff_invitation(rid uuid, iid uuid)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_revoke_staff_invitation(rid,iid) $function$;

CREATE OR REPLACE FUNCTION public.propina_save_day(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$ begin raise exception 'Actualiza Turnia y confirma la conciliación del cierre.'; end $function$;

CREATE OR REPLACE FUNCTION public.propina_save_flex_shift(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$ begin raise exception 'Actualiza Turnia y confirma la conciliación del cierre.'; end $function$;

CREATE OR REPLACE FUNCTION public.propina_set_restaurant_archive(rid uuid, should_archive boolean, change_reason text, expected_name text)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  SELECT propina_private.propina_set_restaurant_archive(rid,should_archive,change_reason,expected_name)
$function$;

CREATE OR REPLACE FUNCTION public.propina_set_restaurant_status(rid uuid, enabled boolean, change_reason text)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.propina_set_restaurant_status(rid,enabled,change_reason) $function$;

CREATE OR REPLACE FUNCTION public.propina_update_restaurant_business_profile(rid uuid, restaurant_name text, profile jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE cleaned text; payload jsonb;
BEGIN
 IF auth.uid() IS NULL OR NOT EXISTS(
 SELECT 1 FROM public.propina_access a JOIN public.propina_restaurants r ON r.id=a.restaurant_id
 WHERE a.restaurant_id=rid AND a.user_id=auth.uid() AND a.role='owner' AND a.active AND r.active
 ) THEN RAISE EXCEPTION 'Solo el propietario puede modificar estos datos.' USING ERRCODE='42501'; END IF;
 cleaned:=btrim(regexp_replace(coalesce(restaurant_name,''),'\s+',' ','g'));
 IF char_length(cleaned) NOT BETWEEN 2 AND 80 THEN RAISE EXCEPTION 'El nombre del restaurante debe tener entre 2 y 80 caracteres.'; END IF;
 payload:=propina_private.normalize_restaurant_profile(profile);
 -- Legacy restaurants may have blank profile fields. Make edits incremental for them.
 PERFORM public.propina_update_restaurant_name(rid,cleaned);
 INSERT INTO propina_private.restaurant_business_profiles(
 restaurant_id,legal_name,tax_id,business_type,street_address,city,commune,region,phone,contact_email,manager_name)
 SELECT rid,legal_name,tax_id,business_type,street_address,city,commune,region,phone,contact_email,manager_name
 FROM jsonb_to_record(payload) AS x(legal_name text,tax_id text,business_type text,street_address text,city text,commune text,region text,phone text,contact_email text,manager_name text)
 ON CONFLICT(restaurant_id) DO UPDATE
 SET legal_name=excluded.legal_name,tax_id=excluded.tax_id,business_type=excluded.business_type,
 street_address=excluded.street_address,city=excluded.city,commune=excluded.commune,
 region=excluded.region,phone=excluded.phone,contact_email=excluded.contact_email,
 manager_name=excluded.manager_name,updated_at=now();
 RETURN jsonb_build_object('name',cleaned,'id',rid);
END; $function$;

CREATE OR REPLACE FUNCTION public.propina_update_restaurant_name(p_restaurant_id uuid, p_name text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select propina_private.propina_update_restaurant_name(p_restaurant_id,p_name)
$function$;

CREATE OR REPLACE FUNCTION public.turnia_attach_sandbox_preapproval(p_reference text, p_preapproval_id text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF COALESCE(auth.role(),'') <> 'service_role' THEN
  RAISE EXCEPTION 'Only payment backend may attach checkout' USING ERRCODE='42501';
 END IF;
 UPDATE propina_private.turnia_checkout_attempts
  SET provider_preapproval_id=p_preapproval_id
  WHERE external_reference=p_reference AND status='pending'
   AND provider_preapproval_id IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Pending checkout not found'; END IF;
END $function$;

CREATE OR REPLACE FUNCTION public.turnia_cancel_failed_sandbox_checkout(p_reference text, p_user_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 IF COALESCE(auth.role(),'') <> 'service_role' THEN
   RAISE EXCEPTION 'Solo servidor' USING ERRCODE='42501';
 END IF;
 UPDATE propina_private.turnia_checkout_attempts
 SET status='cancelled'
 WHERE external_reference=p_reference
   AND user_id=p_user_id
   AND status='pending'
   AND provider_preapproval_id IS NULL;
 RETURN FOUND;
END $function$;

CREATE OR REPLACE FUNCTION public.turnia_claim_invitation_email(token text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ SELECT propina_private.turnia_claim_invitation_email(token) $function$;

CREATE OR REPLACE FUNCTION public.turnia_close_day(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.close_special_day(p_restaurant,p_date,p_scope,p_payload,p_expected_revision,p_request_id,p_confirmed,p_reason) $function$;

CREATE OR REPLACE FUNCTION public.turnia_complete_sandbox_payment(p_reference text, p_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
 SELECT propina_private.turnia_complete_verified_payment(
  p_reference,p_payment_id,p_subscription,p_amount,p_currency,p_live_mode)
$function$;

CREATE OR REPLACE FUNCTION public.turnia_create_worker_team(team_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  creator uuid := (select auth.uid());
  account_email text;
  person_name text;
  cleaned_name text := trim(regexp_replace(coalesce(team_name,''), '[[:space:]]+', ' ', 'g'));
  existing uuid;
  team_id uuid;
  area_id uuid;
  worker_id uuid;
begin
  if creator is null then
    raise exception 'Inicia sesión para crear tu equipo.' using errcode='42501';
  end if;
  select lower(email),
         left(coalesce(nullif(trim(raw_user_meta_data->>'display_name'),''), split_part(email,'@',1)),80)
    into account_email,person_name
    from auth.users where id=creator and email_confirmed_at is not null;
  if account_email is null then
    raise exception 'Confirma tu correo electrónico antes de crear el equipo.' using errcode='42501';
  end if;
  if length(cleaned_name)<2 or length(cleaned_name)>80 then
    raise exception 'El nombre del equipo debe tener entre 2 y 80 caracteres.';
  end if;
  -- Serialized creation per Auth user prevents double-click races and orphan workspaces.
  perform pg_advisory_xact_lock(hashtextextended(creator::text, 20261013));
  select restaurant_id into existing from propina_private.turnia_worker_teams where created_by=creator;
  if existing is not null then
    return existing; -- safe retry; do not create additional teams or paid memberships
  end if;
  if exists(select 1 from auth.users where id=creator
            and raw_user_meta_data->>'turnia_registration'='v1') then
    raise exception 'Esta cuenta tiene un registro comercial en curso. Usa otra cuenta para gestionar tu equipo.';
  end if;

  insert into public.propina_restaurants(owner_id,name)
    values(creator,cleaned_name) returning id into team_id;
  insert into public.propina_areas(restaurant_id,name,percentage)
    values(team_id,'Garzones',100) returning id into area_id;
  insert into public.propina_workers(restaurant_id,area_id,name)
    values(team_id,area_id,person_name) returning id into worker_id;
  insert into public.propina_access(user_id,restaurant_id,role,worker_id,read_scope)
    values(creator,team_id,'owner',worker_id,'shared');
  insert into propina_private.memberships(restaurant_id,plan_code,duration_days,starts_at,expires_at,
                                          price_clp,payment_status,responsible_name,responsible_email,created_by)
    values(team_id,'custom',90,now(),now()+interval '90 days',
           0,'trial',person_name,account_email,creator);
  insert into propina_private.turnia_worker_teams(restaurant_id,created_by)
    values(team_id,creator);
  insert into propina_private.access_audit(actor,action,target,details)
    values(creator,'create_worker_team',team_id,
      jsonb_build_object('beta',true,'member_role','owner','payment_status','trial'));
  return team_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.turnia_delete_unused_area(p_area_id uuid, p_destination_area_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  old_area public.propina_areas%ROWTYPE;
  next_area public.propina_areas%ROWTYPE;
  member_count integer := 0;
BEGIN
  IF (select auth.uid()) IS NULL OR p_area_id IS NULL THEN
    RAISE EXCEPTION 'Inicia sesión y selecciona un área válida.' USING errcode='42501';
  END IF;
  SELECT * INTO old_area FROM public.propina_areas
    WHERE id=p_area_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'El área ya no existe. Actualiza la pantalla.'; END IF;
  IF NOT propina_private.can_edit_restaurant(old_area.restaurant_id) THEN
    RAISE EXCEPTION 'No tienes permisos para eliminar áreas de este equipo.' USING errcode='42501';
  END IF;
  -- Serialize deletes in this workspace and avoid removing the final area.
  PERFORM 1 FROM public.propina_restaurants r WHERE r.id=old_area.restaurant_id FOR UPDATE;
  IF (SELECT count(*) FROM public.propina_areas WHERE restaurant_id=old_area.restaurant_id) <= 1 THEN
    RAISE EXCEPTION 'Conserva al menos un área en el equipo.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.propina_shifts s
      JOIN public.propina_workers w ON w.id=s.worker_id
    WHERE s.restaurant_id=old_area.restaurant_id AND w.area_id=p_area_id
  ) THEN
    RAISE EXCEPTION 'No puedes eliminar un área con jornadas registradas. Su eliminación alteraría repartos anteriores.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.propina_flex_shifts f
    WHERE f.restaurant_id=old_area.restaurant_id
      AND (f.rules @> jsonb_build_array(jsonb_build_object('area_id',p_area_id::text))
           OR f.entries @> jsonb_build_array(jsonb_build_object('area_id',p_area_id::text)))
  ) THEN
    RAISE EXCEPTION 'No puedes eliminar un área utilizada en turnos AM/PM. Conserva el historial.';
  END IF;

  -- Ensure a deleted area doesn't accidentally reduce valid existing distributions.
  IF old_area.percentage <> 0 THEN
    RAISE EXCEPTION 'Primero deja el área en 0%% y distribuye el porcentaje entre las demás áreas.';
  END IF;

  PERFORM 1 FROM public.propina_workers WHERE area_id=p_area_id FOR UPDATE;
  SELECT count(*) INTO member_count FROM public.propina_workers WHERE area_id=p_area_id;
  IF member_count > 0 THEN
    IF p_destination_area_id IS NULL OR p_destination_area_id=p_area_id THEN
      RAISE EXCEPTION 'Elige otra área para trasladar las personas antes de eliminar.';
    END IF;
    SELECT * INTO next_area FROM public.propina_areas
      WHERE id=p_destination_area_id AND restaurant_id=old_area.restaurant_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'El área de destino no pertenece a este equipo.'; END IF;
    UPDATE public.propina_workers SET area_id=next_area.id
      WHERE restaurant_id=old_area.restaurant_id AND area_id=p_area_id;
  END IF;
  DELETE FROM public.propina_areas
   WHERE id=p_area_id AND restaurant_id=old_area.restaurant_id;
  INSERT INTO propina_private.access_audit(actor,action,target,details)
  VALUES ((select auth.uid()),'delete_unused_area',p_area_id,
    jsonb_build_object('restaurant_id',old_area.restaurant_id,
       'name',old_area.name,'percentage',old_area.percentage,
       'transferred_workers',member_count,'target_area_id',p_destination_area_id));
  RETURN jsonb_build_object('removed',true,'name',old_area.name,'moved_workers',member_count);
END;
$function$;

CREATE OR REPLACE FUNCTION public.turnia_finish_invitation_email(invitation_id uuid, attempt integer, delivered_to_smtp boolean)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$ SELECT propina_private.turnia_finish_invitation_email(invitation_id,attempt,delivered_to_smtp) $function$;

CREATE OR REPLACE FUNCTION public.turnia_is_worker_team(p_workspace_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select p_workspace_id is not null and
         propina_private.can_read_restaurant(p_workspace_id) and
         exists(select 1 from propina_private.turnia_worker_teams
                where restaurant_id=p_workspace_id);
$function$;

CREATE OR REPLACE FUNCTION public.turnia_menu_admin(p_restaurant uuid)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.turnia_menu_admin(p_restaurant) $function$;

CREATE OR REPLACE FUNCTION public.turnia_menu_save(p_restaurant uuid, p_document jsonb, p_revision integer, p_action text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select propina_private.turnia_menu_save(p_restaurant,p_document,p_revision,p_action) $function$;

CREATE OR REPLACE FUNCTION public.turnia_notifications_access()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(propina_private.is_turnia_notification_owner(),false);
$function$;

CREATE OR REPLACE FUNCTION public.turnia_owner_support_notification_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_totals jsonb;
  v_recent jsonb;
begin
  if auth.uid() is null
     or not coalesce(propina_private.is_turnia_notification_owner(), false) then
    raise exception 'Not authorized for Turnia owner notifications'
      using errcode = '42501';
  end if;

  select jsonb_build_object(
    'sent', count(*) filter (where status = 'sent'),
    'pending', count(*) filter (where status in ('pending','sending')),
    'failed', count(*) filter (where status = 'failed'),
    'total', count(*)
  ) into v_totals
  from public.turnia_support_email_outbox;

  select coalesce(jsonb_agg(to_jsonb(item) order by item.created_at desc), '[]'::jsonb)
    into v_recent
  from (
    select o.ticket_id, o.status, o.attempts, o.created_at,
           o.last_attempt_at, o.sent_at,
           t.subject, t.category,
           coalesce(r.name, 'Restaurante') as restaurant_name
    from public.turnia_support_email_outbox o
    join public.turnia_support_tickets t on t.id = o.ticket_id
    left join public.propina_restaurants r on r.id = t.restaurant_id
    order by o.created_at desc
    limit 50
  ) item;

  return jsonb_build_object('totals', v_totals, 'recent', v_recent, 'limit', 50);
end
$function$;

CREATE OR REPLACE FUNCTION public.turnia_prepare_sandbox_checkout(p_user_id uuid, p_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE r propina_private.turnia_registrations; amount bigint;
BEGIN
 IF COALESCE(auth.role(),'') <> 'service_role' THEN
  RAISE EXCEPTION 'Only payment backend may create checkout' USING ERRCODE='42501';
 END IF;
 SELECT * INTO r FROM propina_private.turnia_registrations
  WHERE user_id=p_user_id AND status='pending_payment';
 IF NOT FOUND THEN RAISE EXCEPTION 'Registration not found'; END IF;
 PERFORM propina_private.turnia_register_checkout(p_user_id,p_reference,r.price_clp);
 RETURN jsonb_build_object('restaurant_name',r.restaurant_name,'price_clp',r.price_clp);
END $function$;

CREATE OR REPLACE FUNCTION public.turnia_public_menu(p_code uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$ select turnia_menu_public.read_menu(p_code) $function$;

CREATE OR REPLACE FUNCTION public.turnia_registration_status()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  SELECT propina_private.turnia_registration_status()
$function$;

CREATE OR REPLACE FUNCTION public.turnia_sandbox_checkout_available()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 SELECT COALESCE((
  SELECT sandbox_checkout_enabled AND sandbox_test_user_id=auth.uid()
  FROM propina_private.turnia_runtime_flags WHERE id=1),false)
$function$;

CREATE OR REPLACE FUNCTION public.turnia_sandbox_preflight_allowed()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COALESCE(
    (SELECT f.sandbox_test_user_id=auth.uid()
            AND EXISTS (SELECT 1 FROM propina_private.turnia_registrations r
              JOIN auth.users u ON u.id=r.user_id
              WHERE r.user_id=auth.uid()
                AND r.status='pending_payment'
                AND u.email_confirmed_at IS NOT NULL)
     FROM propina_private.turnia_runtime_flags f WHERE f.id=1),false)
$function$;

CREATE OR REPLACE FUNCTION public.turnia_subscription_inspection_target(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE a propina_private.turnia_checkout_attempts;
BEGIN
  IF COALESCE(auth.role(),'') <> 'service_role' THEN
    RAISE EXCEPTION 'Solo servidor' USING errcode='42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM propina_private.turnia_runtime_flags f
    WHERE f.id=1 AND f.sandbox_test_user_id=p_user_id
  ) THEN RAISE EXCEPTION 'Cuenta no autorizada'; END IF;
  SELECT * INTO a
  FROM propina_private.turnia_checkout_attempts
  WHERE user_id=p_user_id AND provider_preapproval_id IS NOT NULL
  ORDER BY created_at DESC LIMIT 1;
  IF NOT FOUND THEN RETURN jsonb_build_object('found',false); END IF;
  RETURN jsonb_build_object(
    'found',true,
    'preapproval_id',a.provider_preapproval_id,
    'external_reference',a.external_reference,
    'local_status',a.status,
    'price_clp',a.price_clp,
    'currency',a.currency
  );
END $function$;

CREATE OR REPLACE FUNCTION public.turnia_support_cron_authorized(p_token text)
 RETURNS boolean
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select length(coalesce(p_token, '')) = 64
     and exists (
       select 1 from vault.decrypted_secrets
       where name = 'turnia_support_cron_token'
         and decrypted_secret = p_token
     );
$function$;

CREATE OR REPLACE FUNCTION public.turnia_validate_invitation_account(token text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$ SELECT propina_private.turnia_validate_invitation_account(token) $function$;

CREATE OR REPLACE FUNCTION public.turnia_verify_test_buyer_mp_id(p_turnia_user_id uuid, p_provider_payer_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE expected_id bigint;
BEGIN
  IF COALESCE(auth.role(),'') <> 'service_role' THEN
    RAISE EXCEPTION 'Solo verificador de pagos' USING errcode='42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM propina_private.turnia_runtime_flags f
    WHERE f.id=1 AND f.sandbox_test_user_id=p_turnia_user_id
  ) THEN
    RAISE EXCEPTION 'Cuenta Turnia no autorizada' USING errcode='42501';
  END IF;
  SELECT sandbox_test_buyer_mp_user_id INTO expected_id
    FROM propina_private.turnia_runtime_flags WHERE id=1;
  IF expected_id IS NULL THEN
    RETURN jsonb_build_object('configured',false,'matches',NULL);
  END IF;
  RETURN jsonb_build_object(
    'configured',true,
    'matches',CASE
      WHEN COALESCE(p_provider_payer_id,'') ~ '^[0-9]{1,18}$'
      THEN expected_id::text=p_provider_payer_id
      ELSE false
    END
  );
END $function$;

create view "public"."propina_daily_distribution_live" with (security_invoker=true) as  WITH attendees AS (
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

create view "public"."propina_flex_payouts" with (security_invoker=true) as  WITH area_quota AS (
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

create view "public"."propina_daily_distribution" with (security_invoker=true) as  SELECT s.day_id,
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

alter table propina_private.access_audit add constraint "access_audit_pkey" PRIMARY KEY (id);

alter table propina_areas add constraint "area_percentage_valid" CHECK (((percentage >= (0)::numeric) AND (percentage <= (100)::numeric)));

alter table propina_areas add constraint "areas_pair_unique" UNIQUE (id, restaurant_id);

alter table propina_private.day_settlement_history add constraint "day_settlement_history_change_kind_check" CHECK ((change_kind = ANY (ARRAY['rounding_normalization'::text, 'explicit_revision'::text])));

alter table propina_private.day_settlement_history add constraint "day_settlement_history_pkey" PRIMARY KEY (id);

alter table propina_days add constraint "days_pair_unique" UNIQUE (id, restaurant_id);

alter table propina_private.invitations add constraint "invitations_access_role_check" CHECK ((access_role = ANY (ARRAY['platform_owner'::text, 'restaurant_owner'::text, 'admin'::text, 'viewer'::text])));

alter table propina_private.invitations add constraint "invitations_check" CHECK (((access_role = ANY (ARRAY['platform_owner'::text, 'restaurant_owner'::text])) OR (restaurant_id IS NOT NULL)));

alter table propina_private.invitations add constraint "invitations_email_check" CHECK ((email = lower(TRIM(BOTH FROM email))));

alter table propina_private.invitations add constraint "invitations_membership_payment_status_check" CHECK ((membership_payment_status = ANY (ARRAY['pending'::text, 'paid'::text, 'trial'::text, 'cancelled'::text])));

alter table propina_private.invitations add constraint "invitations_pkey" PRIMARY KEY (id);

alter table propina_private.invitations add constraint "invitations_read_scope_check" CHECK ((read_scope = ANY (ARRAY['personal'::text, 'shared'::text])));

alter table propina_private.invitations add constraint "invitations_token_hash_key" UNIQUE (token_hash);

alter table propina_private.memberships add constraint "membership_dates_valid" CHECK ((expires_at > starts_at));

alter table propina_private.membership_reminders add constraint "membership_reminders_channel_check" CHECK ((channel = ANY (ARRAY['in_app'::text, 'email'::text])));

alter table propina_private.membership_reminders add constraint "membership_reminders_membership_id_reminder_kind_channel_key" UNIQUE (membership_id, reminder_kind, channel);

alter table propina_private.membership_reminders add constraint "membership_reminders_pkey" PRIMARY KEY (id);

alter table propina_private.membership_reminders add constraint "membership_reminders_reminder_kind_check" CHECK ((reminder_kind = ANY (ARRAY['7_days'::text, '3_days'::text, '1_day'::text, 'expired'::text])));

alter table propina_private.membership_reminders add constraint "membership_reminders_status_check" CHECK ((status = ANY (ARRAY['queued'::text, 'sent'::text, 'failed'::text, 'read'::text])));

alter table propina_private.memberships add constraint "memberships_duration_days_check" CHECK ((duration_days = ANY (ARRAY[14, 30, 90, 365])));

alter table propina_private.memberships add constraint "memberships_payment_status_check" CHECK ((payment_status = ANY (ARRAY['pending'::text, 'paid'::text, 'trial'::text, 'cancelled'::text])));

alter table propina_private.memberships add constraint "memberships_pkey" PRIMARY KEY (id);

alter table propina_private.memberships add constraint "memberships_price_clp_check" CHECK ((price_clp >= 0));

alter table propina_private.owner_approvals add constraint "owner_approvals_invitation_id_key" UNIQUE (invitation_id);

alter table propina_private.owner_approvals add constraint "owner_approvals_pkey" PRIMARY KEY (user_id);

alter table propina_private.platform_admins add constraint "platform_admins_pkey" PRIMARY KEY (user_id);

alter table propina_access add constraint "propina_access_pkey" PRIMARY KEY (user_id, restaurant_id);

alter table propina_access add constraint "propina_access_read_scope_check" CHECK ((read_scope = ANY (ARRAY['personal'::text, 'shared'::text])));

alter table propina_access add constraint "propina_access_role_check" CHECK ((role = ANY (ARRAY['owner'::text, 'admin'::text, 'viewer'::text])));

alter table propina_areas add constraint "propina_areas_percentage_check" CHECK (((percentage >= (0)::numeric) AND (percentage <= (100)::numeric)));

alter table propina_areas add constraint "propina_areas_pkey" PRIMARY KEY (id);

alter table propina_day_settlements add constraint "propina_day_settlements_calculated_clp_check" CHECK ((calculated_clp >= 0));

alter table propina_day_settlements add constraint "propina_day_settlements_pkey" PRIMARY KEY (day_id, worker_id);

alter table propina_days add constraint "propina_days_amount_clp_check" CHECK ((amount_clp >= 0));

alter table propina_days add constraint "propina_days_hours_per_shift_check" CHECK ((hours_per_shift > (0)::numeric));

alter table propina_days add constraint "propina_days_pkey" PRIMARY KEY (id);

alter table propina_days add constraint "propina_days_restaurant_id_work_date_key" UNIQUE (restaurant_id, work_date);

alter table propina_flex_shifts add constraint "propina_flex_shifts_amount_clp_check" CHECK (((amount_clp >= 0) AND (amount_clp <= '1000000000000'::bigint)));

alter table propina_flex_shifts add constraint "propina_flex_shifts_entries_check" CHECK ((jsonb_typeof(entries) = 'array'::text));

alter table propina_flex_shifts add constraint "propina_flex_shifts_pkey" PRIMARY KEY (id);

alter table propina_flex_shifts add constraint "propina_flex_shifts_restaurant_id_work_date_shift_code_key" UNIQUE (restaurant_id, work_date, shift_code);

alter table propina_flex_shifts add constraint "propina_flex_shifts_rules_check" CHECK ((jsonb_typeof(rules) = 'array'::text));

alter table propina_flex_shifts add constraint "propina_flex_shifts_shift_code_check" CHECK ((shift_code = ANY (ARRAY['AM'::text, 'PM'::text])));

alter table propina_restaurants add constraint "propina_restaurants_name_check" CHECK (((length(TRIM(BOTH FROM name)) >= 1) AND (length(TRIM(BOTH FROM name)) <= 80)));

alter table propina_restaurants add constraint "propina_restaurants_pkey" PRIMARY KEY (id);

alter table propina_shifts add constraint "propina_shifts_day_id_worker_id_key" UNIQUE (day_id, worker_id);

alter table propina_shifts add constraint "propina_shifts_hours_check" CHECK ((hours > (0)::numeric));

alter table propina_shifts add constraint "propina_shifts_participation_agreement" CHECK ((((participation >= 0.01) AND (participation <= (2)::numeric)) AND (char_length(note) <= 300) AND ((participation = (1)::numeric) OR (agreed AND ((char_length(btrim(note)) >= 10) AND (char_length(btrim(note)) <= 300))))));

alter table propina_shifts add constraint "propina_shifts_pkey" PRIMARY KEY (id);

alter table propina_workers add constraint "propina_workers_pkey" PRIMARY KEY (id);

alter table propina_private.restaurant_business_profiles add constraint "restaurant_business_profiles_pkey" PRIMARY KEY (restaurant_id);

alter table propina_shifts add constraint "shift_hours_valid" CHECK ((hours <= (24)::numeric));

alter table propina_private.special_closure_audit add constraint "special_closure_audit_pkey" PRIMARY KEY (id);

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_currency_check" CHECK ((currency = 'CLP'::text));

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_external_reference_key" UNIQUE (external_reference);

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_mode_check" CHECK ((mode = 'sandbox'::text));

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_pkey" PRIMARY KEY (id);

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_price_clp_check" CHECK ((price_clp = 5000));

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_provider_preapproval_id_key" UNIQUE (provider_preapproval_id);

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'cancelled'::text, 'completed'::text])));

alter table propina_private.turnia_menus add constraint "turnia_menus_pkey" PRIMARY KEY (restaurant_id);

alter table propina_private.turnia_menus add constraint "turnia_menus_public_code_key" UNIQUE (public_code);

alter table propina_private.turnia_menus add constraint "turnia_menus_revision_check" CHECK ((revision > 0));

alter table propina_private.turnia_notification_owner add constraint "turnia_notification_owner_pkey" PRIMARY KEY (user_id);

alter table propina_private.turnia_notification_owner add constraint "turnia_notification_owner_sole_account_check" CHECK (sole_account);

alter table propina_private.turnia_notification_owner add constraint "turnia_notification_owner_sole_account_key" UNIQUE (sole_account);

alter table propina_private.turnia_registrations add constraint "turnia_registrations_check" CHECK (((status <> 'active'::text) OR ((restaurant_id IS NOT NULL) AND (activated_at IS NOT NULL))));

alter table propina_private.turnia_registrations add constraint "turnia_registrations_pkey" PRIMARY KEY (user_id);

alter table propina_private.turnia_registrations add constraint "turnia_registrations_plan_code_check" CHECK ((plan_code = 'monthly'::text));

alter table propina_private.turnia_registrations add constraint "turnia_registrations_price_clp_check" CHECK ((price_clp = 5000));

alter table propina_private.turnia_registrations add constraint "turnia_registrations_restaurant_id_key" UNIQUE (restaurant_id);

alter table propina_private.turnia_registrations add constraint "turnia_registrations_status_check" CHECK ((status = ANY (ARRAY['pending_payment'::text, 'active'::text, 'cancelled'::text])));

alter table propina_private.turnia_runtime_flags add constraint "turnia_runtime_flags_id_check" CHECK ((id = 1));

alter table propina_private.turnia_runtime_flags add constraint "turnia_runtime_flags_pkey" PRIMARY KEY (id);

alter table turnia_special_allocations add constraint "turnia_special_allocations_amount_clp_check" CHECK ((amount_clp > 0));

alter table turnia_special_allocations add constraint "turnia_special_allocations_payment_method_check" CHECK ((payment_method = ANY (ARRAY['debito'::text, 'credito'::text, 'efectivo'::text, 'transferencia'::text])));

alter table turnia_special_allocations add constraint "turnia_special_allocations_pkey" PRIMARY KEY (restaurant_id, work_date, scope, tip_id, worker_id);

alter table turnia_support_email_outbox add constraint "turnia_support_email_outbox_attempts_check" CHECK ((attempts >= 0));

alter table turnia_support_email_outbox add constraint "turnia_support_email_outbox_pkey" PRIMARY KEY (ticket_id);

alter table turnia_support_email_outbox add constraint "turnia_support_email_outbox_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'sending'::text, 'sent'::text, 'failed'::text])));

alter table turnia_support_messages add constraint "turnia_support_messages_body_check" CHECK (((char_length(TRIM(BOTH FROM body)) >= 1) AND (char_length(TRIM(BOTH FROM body)) <= 5000)));

alter table turnia_support_messages add constraint "turnia_support_messages_pkey" PRIMARY KEY (id);

alter table turnia_support_tickets add constraint "turnia_support_tickets_category_check" CHECK ((category = ANY (ARRAY['consulta'::text, 'error'::text, 'mejora'::text, 'otro'::text])));

alter table turnia_support_tickets add constraint "turnia_support_tickets_description_check" CHECK (((char_length(TRIM(BOTH FROM description)) >= 10) AND (char_length(TRIM(BOTH FROM description)) <= 5000)));

alter table turnia_support_tickets add constraint "turnia_support_tickets_pkey" PRIMARY KEY (id);

alter table turnia_support_tickets add constraint "turnia_support_tickets_status_check" CHECK ((status = ANY (ARRAY['pendiente'::text, 'en_revision'::text, 'resuelto'::text])));

alter table turnia_support_tickets add constraint "turnia_support_tickets_subject_check" CHECK (((char_length(TRIM(BOTH FROM subject)) >= 4) AND (char_length(TRIM(BOTH FROM subject)) <= 150)));

alter table propina_private.turnia_test_signup_tokens add constraint "turnia_test_signup_tokens_check" CHECK (((consumed_at IS NULL) = (consumed_by IS NULL)));

alter table propina_private.turnia_test_signup_tokens add constraint "turnia_test_signup_tokens_email_hash_check" CHECK ((email_hash ~ '^[0-9a-f]{64}$'::text));

alter table propina_private.turnia_test_signup_tokens add constraint "turnia_test_signup_tokens_pkey" PRIMARY KEY (token_hash);

alter table propina_private.turnia_test_signup_tokens add constraint "turnia_test_signup_tokens_token_hash_check" CHECK ((token_hash ~ '^[0-9a-f]{64}$'::text));

alter table turnia_tip_closures add constraint "turnia_tip_closures_check" CHECK (((special_clp >= 0) AND (special_clp <= gross_clp)));

alter table turnia_tip_closures add constraint "turnia_tip_closures_gross_clp_check" CHECK (((gross_clp >= 0) AND (gross_clp <= '1000000000000'::bigint)));

alter table turnia_tip_closures add constraint "turnia_tip_closures_pkey" PRIMARY KEY (restaurant_id, work_date, scope);

alter table turnia_tip_closures add constraint "turnia_tip_closures_request_id_key" UNIQUE (request_id);

alter table turnia_tip_closures add constraint "turnia_tip_closures_revision_check" CHECK ((revision > 0));

alter table turnia_tip_closures add constraint "turnia_tip_closures_scope_check" CHECK ((scope = ANY (ARRAY['DAY'::text, 'AM'::text, 'PM'::text])));

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_amount_clp_check" CHECK ((amount_clp > 0));

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_currency_check" CHECK ((currency = 'CLP'::text));

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_external_reference_key" UNIQUE (external_reference);

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_pkey" PRIMARY KEY (id);

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_provider_check" CHECK ((provider = 'mercadopago'::text));

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_provider_payment_id_key" UNIQUE (provider_payment_id);

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_provider_status_check" CHECK ((provider_status = 'approved'::text));

alter table propina_private.turnia_worker_teams add constraint "turnia_worker_teams_created_by_key" UNIQUE (created_by);

alter table propina_private.turnia_worker_teams add constraint "turnia_worker_teams_pkey" PRIMARY KEY (restaurant_id);

alter table propina_workers add constraint "workers_pair_unique" UNIQUE (id, restaurant_id);

alter table propina_access add constraint "access_worker_same_restaurant" FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table propina_private.day_settlement_history add constraint "day_settlement_history_day_id_fkey" FOREIGN KEY (day_id) REFERENCES propina_days(id) ON DELETE RESTRICT;

alter table propina_private.day_settlement_history add constraint "day_settlement_history_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table propina_private.invitations add constraint "invitation_worker_same_restaurant" FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table propina_private.invitations add constraint "invitations_created_by_fkey" FOREIGN KEY (created_by) REFERENCES auth.users(id);

alter table propina_private.invitations add constraint "invitations_restaurant_fk" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.invitations add constraint "invitations_used_by_fkey" FOREIGN KEY (used_by) REFERENCES auth.users(id);

alter table propina_private.membership_reminders add constraint "membership_reminders_membership_id_fkey" FOREIGN KEY (membership_id) REFERENCES propina_private.memberships(id) ON DELETE CASCADE;

alter table propina_private.memberships add constraint "memberships_renewed_from_fkey" FOREIGN KEY (renewed_from) REFERENCES propina_private.memberships(id);

alter table propina_private.memberships add constraint "memberships_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE CASCADE;

alter table propina_private.owner_approvals add constraint "owner_approvals_invitation_id_fkey" FOREIGN KEY (invitation_id) REFERENCES propina_private.invitations(id);

alter table propina_private.owner_approvals add constraint "owner_approvals_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.owner_approvals add constraint "owner_approvals_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id);

alter table propina_private.platform_admins add constraint "platform_admins_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table propina_access add constraint "propina_access_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_access add constraint "propina_access_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id);

alter table propina_areas add constraint "propina_areas_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_day_settlements add constraint "propina_day_settlements_day_id_fkey" FOREIGN KEY (day_id) REFERENCES propina_days(id) ON DELETE RESTRICT;

alter table propina_day_settlements add constraint "propina_day_settlements_day_id_restaurant_id_fkey" FOREIGN KEY (day_id, restaurant_id) REFERENCES propina_days(id, restaurant_id);

alter table propina_day_settlements add constraint "propina_day_settlements_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table propina_days add constraint "propina_days_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_flex_shifts add constraint "propina_flex_shifts_changed_by_fkey" FOREIGN KEY (changed_by) REFERENCES auth.users(id);

alter table propina_flex_shifts add constraint "propina_flex_shifts_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_restaurants add constraint "propina_restaurants_owner_id_fkey" FOREIGN KEY (owner_id) REFERENCES auth.users(id);

alter table propina_shifts add constraint "propina_shifts_day_id_fkey" FOREIGN KEY (day_id) REFERENCES propina_days(id);

alter table propina_shifts add constraint "propina_shifts_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_shifts add constraint "propina_shifts_worker_id_fkey" FOREIGN KEY (worker_id) REFERENCES propina_workers(id);

alter table propina_workers add constraint "propina_workers_area_id_fkey" FOREIGN KEY (area_id) REFERENCES propina_areas(id);

alter table propina_workers add constraint "propina_workers_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.restaurant_business_profiles add constraint "restaurant_business_profiles_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_shifts add constraint "shift_day_same_restaurant" FOREIGN KEY (day_id, restaurant_id) REFERENCES propina_days(id, restaurant_id);

alter table propina_shifts add constraint "shift_worker_same_restaurant" FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table propina_private.turnia_checkout_attempts add constraint "turnia_checkout_attempts_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id);

alter table propina_private.turnia_menus add constraint "turnia_menus_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table propina_private.turnia_menus add constraint "turnia_menus_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES auth.users(id);

alter table propina_private.turnia_registrations add constraint "turnia_registrations_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.turnia_registrations add constraint "turnia_registrations_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table turnia_special_allocations add constraint "turnia_special_allocations_restaurant_id_work_date_scope_fkey" FOREIGN KEY (restaurant_id, work_date, scope) REFERENCES turnia_tip_closures(restaurant_id, work_date, scope);

alter table turnia_special_allocations add constraint "turnia_special_allocations_worker_id_restaurant_id_fkey" FOREIGN KEY (worker_id, restaurant_id) REFERENCES propina_workers(id, restaurant_id);

alter table turnia_support_email_outbox add constraint "turnia_support_email_outbox_ticket_id_fkey" FOREIGN KEY (ticket_id) REFERENCES turnia_support_tickets(id) ON DELETE RESTRICT;

alter table turnia_support_messages add constraint "turnia_support_messages_author_id_fkey" FOREIGN KEY (author_id) REFERENCES auth.users(id) ON DELETE RESTRICT;

alter table turnia_support_messages add constraint "turnia_support_messages_ticket_id_fkey" FOREIGN KEY (ticket_id) REFERENCES turnia_support_tickets(id) ON DELETE RESTRICT;

alter table turnia_support_tickets add constraint "turnia_support_tickets_created_by_fkey" FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE RESTRICT;

alter table turnia_support_tickets add constraint "turnia_support_tickets_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table turnia_tip_closures add constraint "turnia_tip_closures_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id);

alter table propina_private.turnia_verified_payments add constraint "turnia_verified_payments_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id);

alter table propina_private.turnia_worker_teams add constraint "turnia_worker_teams_created_by_fkey" FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE RESTRICT;

alter table propina_private.turnia_worker_teams add constraint "turnia_worker_teams_restaurant_id_fkey" FOREIGN KEY (restaurant_id) REFERENCES propina_restaurants(id) ON DELETE RESTRICT;

alter table propina_workers add constraint "worker_area_same_restaurant" FOREIGN KEY (area_id, restaurant_id) REFERENCES propina_areas(id, restaurant_id);

CREATE UNIQUE INDEX access_one_active_account_per_worker ON public.propina_access USING btree (restaurant_id, worker_id) WHERE (active AND (worker_id IS NOT NULL));

CREATE INDEX day_settlement_history_day_idx ON propina_private.day_settlement_history USING btree (day_id, recorded_at DESC);

CREATE INDEX invitations_created_by_idx ON propina_private.invitations USING btree (created_by);

CREATE INDEX invitations_restaurant_idx ON propina_private.invitations USING btree (restaurant_id);

CREATE INDEX invitations_used_by_idx ON propina_private.invitations USING btree (used_by);

CREATE INDEX invitations_worker_pending ON propina_private.invitations USING btree (restaurant_id, worker_id) WHERE ((used_at IS NULL) AND (revoked_at IS NULL));

CREATE INDEX memberships_mp_payment_idx ON propina_private.memberships USING btree (mp_last_payment_id);

CREATE INDEX memberships_mp_preapproval_idx ON propina_private.memberships USING btree (mp_preapproval_id);

CREATE INDEX memberships_restaurant_expires_idx ON propina_private.memberships USING btree (restaurant_id, expires_at DESC);

CREATE INDEX owner_approvals_restaurant_idx ON propina_private.owner_approvals USING btree (restaurant_id);

CREATE INDEX propina_access_restaurant_idx ON public.propina_access USING btree (restaurant_id);

CREATE INDEX propina_access_worker_restaurant_idx ON public.propina_access USING btree (worker_id, restaurant_id) WHERE (worker_id IS NOT NULL);

CREATE INDEX propina_areas_restaurant_idx ON public.propina_areas USING btree (restaurant_id);

CREATE INDEX propina_day_settlements_restaurant_day_idx ON public.propina_day_settlements USING btree (restaurant_id, work_date);

CREATE INDEX propina_day_settlements_worker_idx ON public.propina_day_settlements USING btree (restaurant_id, worker_id);

CREATE INDEX propina_flex_shifts_restaurant_date_idx ON public.propina_flex_shifts USING btree (restaurant_id, work_date DESC);

CREATE INDEX propina_restaurants_owner_idx ON public.propina_restaurants USING btree (owner_id);

CREATE INDEX propina_shifts_restaurant_day_idx ON public.propina_shifts USING btree (restaurant_id, day_id);

CREATE INDEX propina_shifts_worker_restaurant_idx ON public.propina_shifts USING btree (worker_id, restaurant_id);

CREATE INDEX propina_workers_restaurant_area_idx ON public.propina_workers USING btree (restaurant_id, area_id);

CREATE UNIQUE INDEX turnia_one_pending_checkout_per_user ON propina_private.turnia_checkout_attempts USING btree (user_id) WHERE (status = 'pending'::text);

CREATE INDEX turnia_special_allocations_worker ON public.turnia_special_allocations USING btree (restaurant_id, worker_id, work_date);

CREATE INDEX turnia_support_email_outbox_pending_idx ON public.turnia_support_email_outbox USING btree (status, created_at);

CREATE INDEX turnia_support_messages_ticket_date_idx ON public.turnia_support_messages USING btree (ticket_id, created_at);

CREATE INDEX turnia_support_tickets_restaurant_date_idx ON public.turnia_support_tickets USING btree (restaurant_id, created_at DESC);

CREATE INDEX turnia_support_tickets_status_date_idx ON public.turnia_support_tickets USING btree (status, created_at DESC);

alter table "propina_private"."access_audit" enable row level security;

alter table "propina_private"."day_settlement_history" enable row level security;

alter table "propina_private"."invitations" enable row level security;

alter table "propina_private"."owner_approvals" enable row level security;

alter table "propina_private"."platform_admins" enable row level security;

alter table "propina_private"."restaurant_business_profiles" enable row level security;

alter table "propina_private"."special_closure_audit" enable row level security;

alter table "propina_private"."turnia_checkout_attempts" enable row level security;

alter table "propina_private"."turnia_menus" enable row level security;

alter table "propina_private"."turnia_registrations" enable row level security;

alter table "propina_private"."turnia_runtime_flags" enable row level security;

alter table "propina_private"."turnia_test_signup_tokens" enable row level security;

alter table "propina_private"."turnia_verified_payments" enable row level security;

alter table "propina_private"."turnia_worker_teams" enable row level security;

alter table "public"."propina_access" enable row level security;

alter table "public"."propina_areas" enable row level security;

alter table "public"."propina_day_settlements" enable row level security;

alter table "public"."propina_days" enable row level security;

alter table "public"."propina_flex_shifts" enable row level security;

alter table "public"."propina_restaurants" enable row level security;

alter table "public"."propina_shifts" enable row level security;

alter table "public"."propina_workers" enable row level security;

alter table "public"."turnia_special_allocations" enable row level security;

alter table "public"."turnia_support_email_outbox" enable row level security;

alter table "public"."turnia_support_messages" enable row level security;

alter table "public"."turnia_support_tickets" enable row level security;

alter table "public"."turnia_tip_closures" enable row level security;

create policy "propina_restaurant_read" on "public"."propina_restaurants" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(id));

create policy "propina_access_read" on "public"."propina_access" as PERMISSIVE for SELECT to "authenticated" using (((( SELECT auth.uid() AS uid) = user_id) OR propina_private.is_platform_admin()));

create policy "platform_admins_self_read" on "propina_private"."platform_admins" as PERMISSIVE for SELECT to "authenticated" using ((user_id = ( SELECT auth.uid() AS uid)));

create policy "invitations_admin_read" on "propina_private"."invitations" as PERMISSIVE for SELECT to "authenticated" using (propina_private.is_platform_admin());

create policy "owner_approvals_self_read" on "propina_private"."owner_approvals" as PERMISSIVE for SELECT to "authenticated" using (((user_id = ( SELECT auth.uid() AS uid)) OR propina_private.is_platform_admin()));

create policy "access_audit_admin_read" on "propina_private"."access_audit" as PERMISSIVE for SELECT to "authenticated" using (((actor = ( SELECT auth.uid() AS uid)) OR propina_private.is_platform_admin()));

create policy "areas_read" on "public"."propina_areas" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "workers_read" on "public"."propina_workers" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "days_read" on "public"."propina_days" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "shifts_read" on "public"."propina_shifts" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "areas_write" on "public"."propina_areas" as PERMISSIVE for ALL to "authenticated" using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy "workers_write" on "public"."propina_workers" as PERMISSIVE for ALL to "authenticated" using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy "days_write" on "public"."propina_days" as PERMISSIVE for ALL to "authenticated" using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy "shifts_write" on "public"."propina_shifts" as PERMISSIVE for ALL to "authenticated" using (propina_private.can_edit_restaurant(restaurant_id)) with check (propina_private.can_edit_restaurant(restaurant_id));

create policy "flex_shifts_read" on "public"."propina_flex_shifts" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "turnia_support_tickets_read" on "public"."turnia_support_tickets" as PERMISSIVE for SELECT to "authenticated" using ((( SELECT propina_private.is_platform_admin() AS is_platform_admin) OR (EXISTS ( SELECT 1
   FROM propina_access a
  WHERE ((a.user_id = ( SELECT auth.uid() AS uid)) AND (a.restaurant_id = turnia_support_tickets.restaurant_id) AND a.active AND ((a.role = ANY (ARRAY['owner'::text, 'admin'::text])) OR (turnia_support_tickets.created_by = ( SELECT auth.uid() AS uid))))))));

create policy "turnia_support_tickets_owner_status" on "public"."turnia_support_tickets" as PERMISSIVE for UPDATE to "authenticated" using (( SELECT propina_private.is_platform_admin() AS is_platform_admin)) with check (( SELECT propina_private.is_platform_admin() AS is_platform_admin));

create policy "turnia_support_messages_read" on "public"."turnia_support_messages" as PERMISSIVE for SELECT to "authenticated" using ((EXISTS ( SELECT 1
   FROM turnia_support_tickets t
  WHERE (t.id = turnia_support_messages.ticket_id))));

create policy "turnia_support_messages_create" on "public"."turnia_support_messages" as PERMISSIVE for INSERT to "authenticated" with check (((author_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM turnia_support_tickets t
  WHERE (t.id = turnia_support_messages.ticket_id)))));

create policy "settlement_snapshot_read" on "public"."propina_day_settlements" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_read_restaurant(restaurant_id));

create policy "turnia_support_tickets_create" on "public"."turnia_support_tickets" as PERMISSIVE for INSERT to "authenticated" with check (((created_by = ( SELECT auth.uid() AS uid)) AND (status = 'pendiente'::text) AND propina_private.turnia_can_open_support(restaurant_id)));

create policy "closure_managers" on "public"."turnia_tip_closures" as PERMISSIVE for SELECT to "authenticated" using (propina_private.can_edit_restaurant(restaurant_id));

create policy "special_own_or_manager" on "public"."turnia_special_allocations" as PERMISSIVE for SELECT to "authenticated" using ((propina_private.can_edit_restaurant(restaurant_id) OR propina_private.owns_special_allocation(restaurant_id, worker_id)));

CREATE TRIGGER propina_prevent_mixed_ledger BEFORE INSERT OR UPDATE OF restaurant_id, work_date ON propina_days FOR EACH ROW EXECUTE FUNCTION propina_private.propina_prevent_mixed_ledger();

CREATE TRIGGER propina_require_invitation BEFORE INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION propina_private.validate_new_user();

CREATE TRIGGER turnia_capture_signup AFTER INSERT ON auth.users FOR EACH ROW WHEN ((new.raw_user_meta_data ->> 'turnia_registration'::text) = 'v1'::text) EXECUTE FUNCTION propina_private.capture_turnia_registration();

CREATE TRIGGER turnia_support_email_enqueue AFTER INSERT ON turnia_support_tickets FOR EACH ROW EXECUTE FUNCTION propina_private.turnia_enqueue_support_email();

revoke all on all tables in schema "public" from public,anon,authenticated,service_role;

revoke all on all sequences in schema "public" from public,anon,authenticated,service_role;

revoke all on all tables in schema "propina_private" from public,anon,authenticated,service_role;

revoke all on all sequences in schema "propina_private" from public,anon,authenticated,service_role;

revoke all on function "propina_private"."activate_verified_registration"(p_payment_id text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."apply_mercadopago_event"(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text, p_raw jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."can_edit_restaurant"(target_restaurant uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."can_read_restaurant"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."capture_turnia_registration"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."close_special_day"(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."is_platform_admin"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."is_restaurant_owner"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."is_turnia_notification_owner"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."membership_context"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."normalize_restaurant_profile"(data jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."owns_special_allocation"(rid uuid, wid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."payment_context"(p_restaurant_id uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_accept_invitation"(token text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_account_context"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_attach_existing_restaurant"(restaurant_name text, legacy_id uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_create_restaurant"(restaurant_name text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_issue_invitation"(invitee_email text, invitee_role text, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_issue_membership_invitation"(invitee_email text, duration_days integer, price_clp bigint) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_issue_staff_invitation"(invitee_email text, invitee_role text, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_issue_worker_invitation"(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_link_worker"(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_list_invitations"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_manage_member"(rid uuid, member_email text, new_role text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_my_tips"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_platform_snapshot"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_prevent_mixed_ledger"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_restaurant_team"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_revoke_invitation"(iid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_revoke_staff_invitation"(rid uuid, iid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_save_day"(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_save_flex_shift"(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_set_restaurant_archive"(rid uuid, should_archive boolean, change_reason text, expected_name text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_set_restaurant_status"(rid uuid, enabled boolean, change_reason text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."propina_update_restaurant_name"(p_restaurant_id uuid, p_name text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."queue_due_membership_reminders"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."register_mp_subscription"(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."renew_membership"(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint, p_payment_status text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."self_signup_enabled"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."test_signup_allowed"(p_email text, p_meta jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_can_manage_menu"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_can_open_support"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_claim_invitation_email"(token text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_complete_verified_payment"(p_reference text, p_provider_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_enqueue_support_email"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_finish_invitation_email"(invitation_id uuid, attempt integer, delivered_to_smtp boolean) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_menu_admin"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_menu_image_ok"(url text, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_menu_save"(rid uuid, doc jsonb, expected_revision integer, action text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_menu_upload_allowed"(object_name text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_register_checkout"(p_user_id uuid, p_reference text, p_price bigint) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_registration_status"() from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_validate_invitation_account"(token text) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."turnia_validate_menu"(doc jsonb, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."valid_self_registration"(meta jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."valid_worker_team_signup"(meta jsonb) from public,anon,authenticated,service_role;

revoke all on function "propina_private"."validate_new_user"() from public,anon,authenticated,service_role;

revoke all on function "public"."propina_accept_invitation"(token text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_account_context"() from public,anon,authenticated,service_role;

revoke all on function "public"."propina_apply_mercadopago_event"(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text, p_raw jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_attach_existing_restaurant"(restaurant_name text, legacy_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_before_user_created"(event jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_create_restaurant"(restaurant_name text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_create_restaurant_with_profile"(restaurant_name text, profile jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_issue_invitation"(invitee_email text, invitee_role text, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_issue_membership_invitation"(invitee_email text, duration_days integer, price_clp bigint) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_issue_staff_invitation"(invitee_email text, invitee_role text, rid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_issue_worker_invitation"(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_link_worker"(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_list_invitations"() from public,anon,authenticated,service_role;

revoke all on function "public"."propina_manage_member"(rid uuid, member_email text, new_role text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_membership_context"() from public,anon,authenticated,service_role;

revoke all on function "public"."propina_my_tips"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_payment_context"(p_restaurant_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_platform_snapshot"() from public,anon,authenticated,service_role;

revoke all on function "public"."propina_register_mp_subscription"(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_renew_membership"(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint, p_payment_status text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_restaurant_business_profile"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_restaurant_team"(rid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_revoke_invitation"(iid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_revoke_staff_invitation"(rid uuid, iid uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_save_day"(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_save_flex_shift"(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_set_restaurant_archive"(rid uuid, should_archive boolean, change_reason text, expected_name text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_set_restaurant_status"(rid uuid, enabled boolean, change_reason text) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_update_restaurant_business_profile"(rid uuid, restaurant_name text, profile jsonb) from public,anon,authenticated,service_role;

revoke all on function "public"."propina_update_restaurant_name"(p_restaurant_id uuid, p_name text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_attach_sandbox_preapproval"(p_reference text, p_preapproval_id text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_cancel_failed_sandbox_checkout"(p_reference text, p_user_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_claim_invitation_email"(token text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_close_day"(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_complete_sandbox_payment"(p_reference text, p_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_create_worker_team"(team_name text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_delete_unused_area"(p_area_id uuid, p_destination_area_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_finish_invitation_email"(invitation_id uuid, attempt integer, delivered_to_smtp boolean) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_is_worker_team"(p_workspace_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_menu_admin"(p_restaurant uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_menu_save"(p_restaurant uuid, p_document jsonb, p_revision integer, p_action text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_notifications_access"() from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_owner_support_notification_overview"() from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_prepare_sandbox_checkout"(p_user_id uuid, p_reference text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_public_menu"(p_code uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_registration_status"() from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_sandbox_checkout_available"() from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_sandbox_preflight_allowed"() from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_subscription_inspection_target"(p_user_id uuid) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_support_cron_authorized"(p_token text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_validate_invitation_account"(token text) from public,anon,authenticated,service_role;

revoke all on function "public"."turnia_verify_test_buyer_mp_id"(p_turnia_user_id uuid, p_provider_payer_id text) from public,anon,authenticated,service_role;

revoke all on schema propina_private from public,anon,authenticated,service_role;

grant INSERT on table "public"."propina_day_settlements" to "service_role";

grant SELECT on table "public"."propina_day_settlements" to "service_role";

grant UPDATE on table "public"."propina_day_settlements" to "service_role";

grant DELETE on table "public"."propina_day_settlements" to "service_role";

grant TRUNCATE on table "public"."propina_day_settlements" to "service_role";

grant REFERENCES on table "public"."propina_day_settlements" to "service_role";

grant TRIGGER on table "public"."propina_day_settlements" to "service_role";

grant SELECT on table "public"."propina_day_settlements" to "authenticated";

grant INSERT on table "public"."propina_daily_distribution_live" to "anon";

grant SELECT on table "public"."propina_daily_distribution_live" to "anon";

grant UPDATE on table "public"."propina_daily_distribution_live" to "anon";

grant DELETE on table "public"."propina_daily_distribution_live" to "anon";

grant TRUNCATE on table "public"."propina_daily_distribution_live" to "anon";

grant REFERENCES on table "public"."propina_daily_distribution_live" to "anon";

grant TRIGGER on table "public"."propina_daily_distribution_live" to "anon";

grant INSERT on table "public"."propina_daily_distribution_live" to "authenticated";

grant SELECT on table "public"."propina_daily_distribution_live" to "authenticated";

grant UPDATE on table "public"."propina_daily_distribution_live" to "authenticated";

grant DELETE on table "public"."propina_daily_distribution_live" to "authenticated";

grant TRUNCATE on table "public"."propina_daily_distribution_live" to "authenticated";

grant REFERENCES on table "public"."propina_daily_distribution_live" to "authenticated";

grant TRIGGER on table "public"."propina_daily_distribution_live" to "authenticated";

grant INSERT on table "public"."propina_daily_distribution_live" to "service_role";

grant SELECT on table "public"."propina_daily_distribution_live" to "service_role";

grant UPDATE on table "public"."propina_daily_distribution_live" to "service_role";

grant DELETE on table "public"."propina_daily_distribution_live" to "service_role";

grant TRUNCATE on table "public"."propina_daily_distribution_live" to "service_role";

grant REFERENCES on table "public"."propina_daily_distribution_live" to "service_role";

grant TRIGGER on table "public"."propina_daily_distribution_live" to "service_role";

grant INSERT on table "public"."turnia_tip_closures" to "service_role";

grant SELECT on table "public"."turnia_tip_closures" to "service_role";

grant UPDATE on table "public"."turnia_tip_closures" to "service_role";

grant DELETE on table "public"."turnia_tip_closures" to "service_role";

grant TRUNCATE on table "public"."turnia_tip_closures" to "service_role";

grant REFERENCES on table "public"."turnia_tip_closures" to "service_role";

grant TRIGGER on table "public"."turnia_tip_closures" to "service_role";

grant SELECT on table "public"."turnia_tip_closures" to "authenticated";

grant INSERT on table "public"."turnia_special_allocations" to "service_role";

grant SELECT on table "public"."turnia_special_allocations" to "service_role";

grant UPDATE on table "public"."turnia_special_allocations" to "service_role";

grant DELETE on table "public"."turnia_special_allocations" to "service_role";

grant TRUNCATE on table "public"."turnia_special_allocations" to "service_role";

grant REFERENCES on table "public"."turnia_special_allocations" to "service_role";

grant TRIGGER on table "public"."turnia_special_allocations" to "service_role";

grant SELECT on table "public"."turnia_special_allocations" to "authenticated";

grant INSERT on table "public"."propina_restaurants" to "service_role";

grant SELECT on table "public"."propina_restaurants" to "service_role";

grant UPDATE on table "public"."propina_restaurants" to "service_role";

grant DELETE on table "public"."propina_restaurants" to "service_role";

grant TRUNCATE on table "public"."propina_restaurants" to "service_role";

grant REFERENCES on table "public"."propina_restaurants" to "service_role";

grant TRIGGER on table "public"."propina_restaurants" to "service_role";

grant SELECT on table "public"."propina_restaurants" to "authenticated";

grant INSERT on table "public"."propina_access" to "service_role";

grant SELECT on table "public"."propina_access" to "service_role";

grant UPDATE on table "public"."propina_access" to "service_role";

grant DELETE on table "public"."propina_access" to "service_role";

grant TRUNCATE on table "public"."propina_access" to "service_role";

grant REFERENCES on table "public"."propina_access" to "service_role";

grant TRIGGER on table "public"."propina_access" to "service_role";

grant SELECT on table "public"."propina_access" to "authenticated";

grant INSERT on table "public"."propina_areas" to "authenticated";

grant SELECT on table "public"."propina_areas" to "authenticated";

grant UPDATE on table "public"."propina_areas" to "authenticated";

grant INSERT on table "public"."propina_areas" to "service_role";

grant SELECT on table "public"."propina_areas" to "service_role";

grant UPDATE on table "public"."propina_areas" to "service_role";

grant DELETE on table "public"."propina_areas" to "service_role";

grant TRUNCATE on table "public"."propina_areas" to "service_role";

grant REFERENCES on table "public"."propina_areas" to "service_role";

grant TRIGGER on table "public"."propina_areas" to "service_role";

grant SELECT on table "public"."propina_days" to "authenticated";

grant INSERT on table "public"."propina_days" to "service_role";

grant SELECT on table "public"."propina_days" to "service_role";

grant UPDATE on table "public"."propina_days" to "service_role";

grant DELETE on table "public"."propina_days" to "service_role";

grant TRUNCATE on table "public"."propina_days" to "service_role";

grant REFERENCES on table "public"."propina_days" to "service_role";

grant TRIGGER on table "public"."propina_days" to "service_role";

grant INSERT on table "public"."propina_workers" to "authenticated";

grant SELECT on table "public"."propina_workers" to "authenticated";

grant UPDATE on table "public"."propina_workers" to "authenticated";

grant INSERT on table "public"."propina_workers" to "service_role";

grant SELECT on table "public"."propina_workers" to "service_role";

grant UPDATE on table "public"."propina_workers" to "service_role";

grant DELETE on table "public"."propina_workers" to "service_role";

grant TRUNCATE on table "public"."propina_workers" to "service_role";

grant REFERENCES on table "public"."propina_workers" to "service_role";

grant TRIGGER on table "public"."propina_workers" to "service_role";

grant INSERT on table "public"."propina_flex_payouts" to "authenticated";

grant SELECT on table "public"."propina_flex_payouts" to "authenticated";

grant UPDATE on table "public"."propina_flex_payouts" to "authenticated";

grant DELETE on table "public"."propina_flex_payouts" to "authenticated";

grant TRUNCATE on table "public"."propina_flex_payouts" to "authenticated";

grant REFERENCES on table "public"."propina_flex_payouts" to "authenticated";

grant TRIGGER on table "public"."propina_flex_payouts" to "authenticated";

grant INSERT on table "public"."propina_flex_payouts" to "service_role";

grant SELECT on table "public"."propina_flex_payouts" to "service_role";

grant UPDATE on table "public"."propina_flex_payouts" to "service_role";

grant DELETE on table "public"."propina_flex_payouts" to "service_role";

grant TRUNCATE on table "public"."propina_flex_payouts" to "service_role";

grant REFERENCES on table "public"."propina_flex_payouts" to "service_role";

grant TRIGGER on table "public"."propina_flex_payouts" to "service_role";

grant INSERT on table "public"."propina_flex_shifts" to "service_role";

grant SELECT on table "public"."propina_flex_shifts" to "service_role";

grant UPDATE on table "public"."propina_flex_shifts" to "service_role";

grant DELETE on table "public"."propina_flex_shifts" to "service_role";

grant TRUNCATE on table "public"."propina_flex_shifts" to "service_role";

grant REFERENCES on table "public"."propina_flex_shifts" to "service_role";

grant TRIGGER on table "public"."propina_flex_shifts" to "service_role";

grant SELECT on table "public"."propina_flex_shifts" to "authenticated";

grant SELECT on table "public"."propina_daily_distribution" to "authenticated";

grant INSERT on table "public"."propina_daily_distribution" to "service_role";

grant SELECT on table "public"."propina_daily_distribution" to "service_role";

grant UPDATE on table "public"."propina_daily_distribution" to "service_role";

grant DELETE on table "public"."propina_daily_distribution" to "service_role";

grant TRUNCATE on table "public"."propina_daily_distribution" to "service_role";

grant REFERENCES on table "public"."propina_daily_distribution" to "service_role";

grant TRIGGER on table "public"."propina_daily_distribution" to "service_role";

grant INSERT on table "public"."turnia_support_tickets" to "service_role";

grant SELECT on table "public"."turnia_support_tickets" to "service_role";

grant UPDATE on table "public"."turnia_support_tickets" to "service_role";

grant DELETE on table "public"."turnia_support_tickets" to "service_role";

grant TRUNCATE on table "public"."turnia_support_tickets" to "service_role";

grant REFERENCES on table "public"."turnia_support_tickets" to "service_role";

grant TRIGGER on table "public"."turnia_support_tickets" to "service_role";

grant INSERT on table "public"."turnia_support_tickets" to "authenticated";

grant SELECT on table "public"."turnia_support_tickets" to "authenticated";

grant INSERT on table "public"."turnia_support_messages" to "service_role";

grant SELECT on table "public"."turnia_support_messages" to "service_role";

grant UPDATE on table "public"."turnia_support_messages" to "service_role";

grant DELETE on table "public"."turnia_support_messages" to "service_role";

grant TRUNCATE on table "public"."turnia_support_messages" to "service_role";

grant REFERENCES on table "public"."turnia_support_messages" to "service_role";

grant TRIGGER on table "public"."turnia_support_messages" to "service_role";

grant INSERT on table "public"."turnia_support_messages" to "authenticated";

grant SELECT on table "public"."turnia_support_messages" to "authenticated";

grant SELECT on table "public"."propina_shifts" to "authenticated";

grant INSERT on table "public"."propina_shifts" to "service_role";

grant SELECT on table "public"."propina_shifts" to "service_role";

grant UPDATE on table "public"."propina_shifts" to "service_role";

grant DELETE on table "public"."propina_shifts" to "service_role";

grant TRUNCATE on table "public"."propina_shifts" to "service_role";

grant REFERENCES on table "public"."propina_shifts" to "service_role";

grant TRIGGER on table "public"."propina_shifts" to "service_role";

grant INSERT on table "public"."turnia_support_email_outbox" to "service_role";

grant SELECT on table "public"."turnia_support_email_outbox" to "service_role";

grant UPDATE on table "public"."turnia_support_email_outbox" to "service_role";

grant DELETE on table "public"."turnia_support_email_outbox" to "service_role";

grant TRUNCATE on table "public"."turnia_support_email_outbox" to "service_role";

grant REFERENCES on table "public"."turnia_support_email_outbox" to "service_role";

grant TRIGGER on table "public"."turnia_support_email_outbox" to "service_role";

grant EXECUTE on function "public"."propina_issue_staff_invitation"(invitee_email text, invitee_role text, rid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_issue_staff_invitation"(invitee_email text, invitee_role text, rid uuid) to "service_role";

grant EXECUTE on function "public"."propina_attach_existing_restaurant"(restaurant_name text, legacy_id uuid) to "authenticated";

grant EXECUTE on function "public"."propina_attach_existing_restaurant"(restaurant_name text, legacy_id uuid) to "service_role";

grant EXECUTE on function "propina_private"."propina_attach_existing_restaurant"(restaurant_name text, legacy_id uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_support_cron_authorized"(p_token text) to "service_role";

grant EXECUTE on function "public"."turnia_registration_status"() to "authenticated";

grant EXECUTE on function "public"."turnia_registration_status"() to "service_role";

grant EXECUTE on function "propina_private"."propina_account_context"() to "authenticated";

grant EXECUTE on function "propina_private"."propina_platform_snapshot"() to "authenticated";

grant EXECUTE on function "propina_private"."is_restaurant_owner"(rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."propina_revoke_invitation"(iid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."can_read_restaurant"(rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."is_platform_admin"() to "authenticated";

grant EXECUTE on function "public"."propina_accept_invitation"(token text) to "authenticated";

grant EXECUTE on function "public"."propina_accept_invitation"(token text) to "service_role";

grant EXECUTE on function "public"."propina_platform_snapshot"() to "authenticated";

grant EXECUTE on function "public"."propina_platform_snapshot"() to "service_role";

grant EXECUTE on function "public"."propina_set_restaurant_status"(rid uuid, enabled boolean, change_reason text) to "authenticated";

grant EXECUTE on function "public"."propina_set_restaurant_status"(rid uuid, enabled boolean, change_reason text) to "service_role";

grant EXECUTE on function "public"."propina_issue_invitation"(invitee_email text, invitee_role text, rid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_issue_invitation"(invitee_email text, invitee_role text, rid uuid) to "service_role";

grant EXECUTE on function "public"."propina_revoke_invitation"(iid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_revoke_invitation"(iid uuid) to "service_role";

grant EXECUTE on function "public"."propina_create_restaurant"(restaurant_name text) to "authenticated";

grant EXECUTE on function "public"."propina_create_restaurant"(restaurant_name text) to "service_role";

grant EXECUTE on function "public"."propina_list_invitations"() to "authenticated";

grant EXECUTE on function "public"."propina_list_invitations"() to "service_role";

grant EXECUTE on function "propina_private"."propina_issue_invitation"(invitee_email text, invitee_role text, rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."propina_list_invitations"() to "authenticated";

grant EXECUTE on function "propina_private"."propina_issue_staff_invitation"(invitee_email text, invitee_role text, rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."propina_revoke_staff_invitation"(rid uuid, iid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_account_context"() to "authenticated";

grant EXECUTE on function "public"."propina_account_context"() to "service_role";

grant EXECUTE on function "public"."propina_restaurant_team"(rid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_restaurant_team"(rid uuid) to "service_role";

grant EXECUTE on function "public"."propina_manage_member"(rid uuid, member_email text, new_role text) to "authenticated";

grant EXECUTE on function "public"."propina_manage_member"(rid uuid, member_email text, new_role text) to "service_role";

grant EXECUTE on function "public"."propina_revoke_staff_invitation"(rid uuid, iid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_revoke_staff_invitation"(rid uuid, iid uuid) to "service_role";

grant EXECUTE on function "propina_private"."propina_restaurant_team"(rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."queue_due_membership_reminders"() to public;

grant EXECUTE on function "public"."propina_membership_context"() to "authenticated";

grant EXECUTE on function "public"."propina_membership_context"() to "service_role";

grant EXECUTE on function "public"."propina_renew_membership"(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint, p_payment_status text) to "authenticated";

grant EXECUTE on function "public"."propina_renew_membership"(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint, p_payment_status text) to "service_role";

grant EXECUTE on function "propina_private"."propina_create_restaurant"(restaurant_name text) to "authenticated";

grant EXECUTE on function "public"."propina_issue_membership_invitation"(invitee_email text, duration_days integer, price_clp bigint) to "authenticated";

grant EXECUTE on function "public"."propina_issue_membership_invitation"(invitee_email text, duration_days integer, price_clp bigint) to "service_role";

grant EXECUTE on function "propina_private"."payment_context"(p_restaurant_id uuid) to public;

grant EXECUTE on function "public"."propina_payment_context"(p_restaurant_id uuid) to "authenticated";

grant EXECUTE on function "public"."propina_payment_context"(p_restaurant_id uuid) to "service_role";

grant EXECUTE on function "propina_private"."can_edit_restaurant"(target_restaurant uuid) to "authenticated";

grant EXECUTE on function "propina_private"."register_mp_subscription"(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text) to "service_role";

grant EXECUTE on function "public"."turnia_attach_sandbox_preapproval"(p_reference text, p_preapproval_id text) to "service_role";

grant EXECUTE on function "public"."propina_apply_mercadopago_event"(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text, p_raw jsonb) to "service_role";

grant EXECUTE on function "propina_private"."capture_turnia_registration"() to public;

grant EXECUTE on function "propina_private"."turnia_registration_status"() to "authenticated";

grant EXECUTE on function "public"."propina_register_mp_subscription"(p_restaurant_id uuid, p_preapproval_id text, p_external_reference text, p_status text) to "service_role";

grant EXECUTE on function "propina_private"."propina_issue_membership_invitation"(invitee_email text, duration_days integer, price_clp bigint) to public;

grant EXECUTE on function "propina_private"."renew_membership"(p_restaurant_id uuid, p_duration_days integer, p_price_clp bigint, p_payment_status text) to "authenticated";

grant EXECUTE on function "propina_private"."apply_mercadopago_event"(p_preapproval_id text, p_event_type text, p_event_id text, p_status text, p_payment_id text, p_raw jsonb) to "service_role";

grant EXECUTE on function "public"."turnia_complete_sandbox_payment"(p_reference text, p_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean) to "service_role";

grant EXECUTE on function "propina_private"."activate_verified_registration"(p_payment_id text) to "service_role";

grant EXECUTE on function "propina_private"."turnia_register_checkout"(p_user_id uuid, p_reference text, p_price bigint) to "service_role";

grant EXECUTE on function "propina_private"."turnia_complete_verified_payment"(p_reference text, p_provider_payment_id text, p_subscription text, p_amount bigint, p_currency text, p_live_mode boolean) to "service_role";

grant EXECUTE on function "public"."propina_my_tips"(rid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_my_tips"(rid uuid) to "service_role";

grant EXECUTE on function "public"."turnia_prepare_sandbox_checkout"(p_user_id uuid, p_reference text) to "service_role";

grant EXECUTE on function "public"."turnia_sandbox_checkout_available"() to "authenticated";

grant EXECUTE on function "public"."turnia_sandbox_checkout_available"() to "service_role";

grant EXECUTE on function "public"."turnia_cancel_failed_sandbox_checkout"(p_reference text, p_user_id uuid) to "service_role";

grant EXECUTE on function "public"."turnia_sandbox_preflight_allowed"() to "authenticated";

grant EXECUTE on function "public"."turnia_sandbox_preflight_allowed"() to "service_role";

grant EXECUTE on function "public"."turnia_subscription_inspection_target"(p_user_id uuid) to "service_role";

grant EXECUTE on function "public"."turnia_verify_test_buyer_mp_id"(p_turnia_user_id uuid, p_provider_payer_id text) to "service_role";

grant EXECUTE on function "public"."propina_create_restaurant_with_profile"(restaurant_name text, profile jsonb) to "authenticated";

grant EXECUTE on function "public"."propina_create_restaurant_with_profile"(restaurant_name text, profile jsonb) to "service_role";

grant EXECUTE on function "public"."propina_update_restaurant_name"(p_restaurant_id uuid, p_name text) to "authenticated";

grant EXECUTE on function "public"."propina_update_restaurant_name"(p_restaurant_id uuid, p_name text) to "service_role";

grant EXECUTE on function "propina_private"."propina_update_restaurant_name"(p_restaurant_id uuid, p_name text) to "authenticated";

grant EXECUTE on function "propina_private"."propina_manage_member"(rid uuid, member_email text, new_role text) to "authenticated";

grant EXECUTE on function "public"."propina_restaurant_business_profile"(rid uuid) to "authenticated";

grant EXECUTE on function "public"."propina_restaurant_business_profile"(rid uuid) to "service_role";

grant EXECUTE on function "public"."propina_update_restaurant_business_profile"(rid uuid, restaurant_name text, profile jsonb) to "authenticated";

grant EXECUTE on function "public"."propina_update_restaurant_business_profile"(rid uuid, restaurant_name text, profile jsonb) to "service_role";

grant EXECUTE on function "public"."propina_set_restaurant_archive"(rid uuid, should_archive boolean, change_reason text, expected_name text) to "authenticated";

grant EXECUTE on function "public"."propina_set_restaurant_archive"(rid uuid, should_archive boolean, change_reason text, expected_name text) to "service_role";

grant EXECUTE on function "propina_private"."propina_set_restaurant_status"(rid uuid, enabled boolean, change_reason text) to "authenticated";

grant EXECUTE on function "public"."propina_save_day"(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb) to "authenticated";

grant EXECUTE on function "public"."propina_save_day"(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb) to "service_role";

grant EXECUTE on function "propina_private"."turnia_validate_invitation_account"(token text) to "authenticated";

grant EXECUTE on function "public"."propina_save_flex_shift"(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb) to "authenticated";

grant EXECUTE on function "public"."propina_save_flex_shift"(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb) to "service_role";

grant EXECUTE on function "public"."turnia_claim_invitation_email"(token text) to "authenticated";

grant EXECUTE on function "public"."turnia_claim_invitation_email"(token text) to "service_role";

grant EXECUTE on function "propina_private"."membership_context"() to public;

grant EXECUTE on function "public"."propina_link_worker"(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "authenticated";

grant EXECUTE on function "public"."propina_link_worker"(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "service_role";

grant EXECUTE on function "propina_private"."propina_link_worker"(rid uuid, member_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "authenticated";

grant EXECUTE on function "public"."propina_issue_worker_invitation"(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "authenticated";

grant EXECUTE on function "public"."propina_issue_worker_invitation"(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "service_role";

grant EXECUTE on function "propina_private"."propina_issue_worker_invitation"(rid uuid, invitee_email text, target_worker uuid, visibility text, agreement_confirmed boolean, agreement_note text) to "authenticated";

grant EXECUTE on function "propina_private"."propina_prevent_mixed_ledger"() to public;

grant EXECUTE on function "propina_private"."turnia_finish_invitation_email"(invitation_id uuid, attempt integer, delivered_to_smtp boolean) to "service_role";

grant EXECUTE on function "propina_private"."propina_save_flex_shift"(p_restaurant uuid, p_date date, p_shift text, p_amount bigint, p_modes jsonb, p_entries jsonb) to "service_role";

grant EXECUTE on function "propina_private"."propina_accept_invitation"(token text) to "authenticated";

grant EXECUTE on function "propina_private"."propina_set_restaurant_archive"(rid uuid, should_archive boolean, change_reason text, expected_name text) to "authenticated";

grant EXECUTE on function "public"."turnia_finish_invitation_email"(invitation_id uuid, attempt integer, delivered_to_smtp boolean) to "service_role";

grant EXECUTE on function "public"."turnia_validate_invitation_account"(token text) to "authenticated";

grant EXECUTE on function "public"."turnia_validate_invitation_account"(token text) to "service_role";

grant EXECUTE on function "propina_private"."propina_my_tips"(rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."turnia_claim_invitation_email"(token text) to "authenticated";

grant EXECUTE on function "public"."turnia_public_menu"(p_code uuid) to "anon";

grant EXECUTE on function "public"."turnia_public_menu"(p_code uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_public_menu"(p_code uuid) to "service_role";

grant EXECUTE on function "propina_private"."turnia_menu_upload_allowed"(object_name text) to "authenticated";

grant EXECUTE on function "public"."turnia_owner_support_notification_overview"() to "service_role";

grant EXECUTE on function "public"."turnia_owner_support_notification_overview"() to "authenticated";

grant EXECUTE on function "public"."turnia_notifications_access"() to "service_role";

grant EXECUTE on function "public"."turnia_notifications_access"() to "authenticated";

grant EXECUTE on function "public"."turnia_create_worker_team"(team_name text) to "service_role";

grant EXECUTE on function "public"."turnia_create_worker_team"(team_name text) to "authenticated";

grant EXECUTE on function "public"."propina_before_user_created"(event jsonb) to "service_role";

grant EXECUTE on function "public"."turnia_is_worker_team"(p_workspace_id uuid) to "service_role";

grant EXECUTE on function "public"."turnia_is_worker_team"(p_workspace_id uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_delete_unused_area"(p_area_id uuid, p_destination_area_id uuid) to "service_role";

grant EXECUTE on function "public"."turnia_delete_unused_area"(p_area_id uuid, p_destination_area_id uuid) to "authenticated";

grant EXECUTE on function "propina_private"."propina_save_day"(p_restaurant uuid, p_date date, p_amount bigint, p_shift_hours numeric, p_workers jsonb) to "service_role";

grant EXECUTE on function "propina_private"."turnia_can_open_support"(rid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."owns_special_allocation"(rid uuid, wid uuid) to "authenticated";

grant EXECUTE on function "propina_private"."close_special_day"(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text) to "authenticated";

grant EXECUTE on function "propina_private"."turnia_can_manage_menu"(rid uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_close_day"(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text) to "authenticated";

grant EXECUTE on function "public"."turnia_close_day"(p_restaurant uuid, p_date date, p_scope text, p_payload jsonb, p_expected_revision integer, p_request_id uuid, p_confirmed boolean, p_reason text) to "service_role";

grant EXECUTE on function "propina_private"."turnia_menu_admin"(rid uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_menu_admin"(p_restaurant uuid) to "authenticated";

grant EXECUTE on function "public"."turnia_menu_admin"(p_restaurant uuid) to "service_role";

grant EXECUTE on function "propina_private"."turnia_menu_save"(rid uuid, doc jsonb, expected_revision integer, action text) to "authenticated";

grant EXECUTE on function "public"."turnia_menu_save"(p_restaurant uuid, p_document jsonb, p_revision integer, p_action text) to "authenticated";

grant EXECUTE on function "public"."turnia_menu_save"(p_restaurant uuid, p_document jsonb, p_revision integer, p_action text) to "service_role";

grant USAGE on schema "public" to public;

grant USAGE on schema "public" to "anon";

grant USAGE on schema "public" to "authenticated";

grant USAGE on schema "public" to "service_role";

grant USAGE on schema "propina_private" to "authenticated";

grant USAGE on schema "propina_private" to "service_role";
