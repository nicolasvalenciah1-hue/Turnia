-- Record only new decisions. Never infer consent from historical data.
alter table propina_private.turnia_booking_settings
  add column privacy_version text not null default '1' check(length(btrim(privacy_version)) between 1 and 100);
alter table propina_private.turnia_booking_requests add column notice_snapshot jsonb;
alter table propina_private.turnia_marketing_consent_events add column notice_snapshot jsonb;

-- The same server-generated object is displayed, checked under lock and stored.
-- A version must change when the policy content at an unchanged URL changes.
create function turnia_marketing_public.form_config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select cfg || jsonb_build_object('notice',jsonb_build_object(
   'purpose','marketing','code',code,'restaurant',label,'url',cfg->>'privacy_url',
   'version',cfg->>'consent_version',
   'text','Acepto recibir promociones, novedades y beneficios por correo electrónico de '||label||
          '. Si indico mi cumpleaños, se usarán el día y el mes para ofrecerme beneficios. Puedo cancelar mi suscripción en cualquier momento.'))
 from (select turnia_marketing_public.config(code) cfg, m.published->>'name' label
       from propina_private.turnia_menus m where m.public_code=code) source
 where cfg is not null and nullif(btrim(label),'') is not null
$$;

create function turnia_reservations_public.form_config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select cfg || jsonb_build_object('notice',jsonb_build_object(
   'purpose','booking','code',code,'restaurant',cfg->>'name','url',cfg->>'privacy_url',
   'version',revision,
   'text','He leído la política de privacidad y solicito que '||(cfg->>'name')||
          ' use mi nombre y correo para gestionar esta reserva. Esto no me suscribe a promociones.'))
 from (select turnia_reservations_public.config(code) cfg,s.privacy_version revision
       from propina_private.turnia_booking_settings s where s.request_code=code) source
 where cfg is not null
$$;

revoke all on function turnia_marketing_public.form_config(uuid),turnia_reservations_public.form_config(uuid)
 from public,anon,authenticated,service_role;
grant execute on function turnia_marketing_public.form_config(uuid) to anon,authenticated,service_role;
grant execute on function turnia_reservations_public.form_config(uuid) to service_role;
create or replace function public.turnia_marketing_config(p_code uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
 select turnia_marketing_public.form_config(p_code)
$$;
create or replace function public.turnia_booking_guest_config(p_code uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
 select turnia_reservations_public.form_config(p_code)
$$;

-- Set defaults separately to leave historical rows untouched.
alter table propina_private.turnia_booking_requests alter column notice_snapshot
 set default nullif(pg_catalog.current_setting('turnia.booking_notice',true),'')::jsonb;
alter table propina_private.turnia_marketing_consent_events alter column notice_snapshot
 set default nullif(pg_catalog.current_setting('turnia.signup_notice',true),'')::jsonb;

-- Retain the original lock order, limits and idempotency.
create function propina_private.turnia_checked_booking(code uuid,req uuid,person text,mail text,guests integer,st timestamp,notice jsonb)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; expected jsonb; accepted boolean;
begin
 select s.restaurant_id into rid from propina_private.turnia_booking_settings s where s.request_code=code;
 if rid is null then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 perform 1 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
   where s.request_code=code and r.id=rid for share of s,r;
 if not found then return false; end if;
 expected:=turnia_reservations_public.form_config(code)->'notice';
 if expected is null or notice is distinct from expected then raise sqlstate 'PT412' using message='Review notice'; end if;
 perform pg_catalog.set_config('turnia.booking_notice',expected::text,true);
 accepted:=turnia_reservations_public.request(code,req,person,mail,guests,st);
 perform pg_catalog.set_config('turnia.booking_notice','',true);
 return accepted;
end
$$;
create function propina_private.turnia_checked_signup(code uuid,person text,mail text,bm smallint,bd smallint,consent boolean,version text,notice jsonb)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; expected jsonb; accepted boolean;
begin
 if consent is distinct from true then return false; end if;
 select m.restaurant_id into rid from propina_private.turnia_menus m where m.public_code=code;
 if rid is null then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(rid::text,0));
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('plan-contacts:'||rid::text,0));
 perform 1 from propina_private.turnia_menus m join propina_private.turnia_marketing_settings s using(restaurant_id)
   join public.propina_restaurants r on r.id=m.restaurant_id
   where m.public_code=code and r.id=rid for share of m,s,r;
 if not found then return false; end if;
 expected:=turnia_marketing_public.form_config(code)->'notice';
 if expected is null or notice is distinct from expected then raise sqlstate 'PT412' using message='Review notice'; end if;
 perform pg_catalog.set_config('turnia.signup_notice',expected::text,true);
 accepted:=turnia_marketing_public.request_registration(code,person,mail,bm,bd,consent,version);
 perform pg_catalog.set_config('turnia.signup_notice','',true);
 return accepted;
end
$$;

-- Preserve the old definitions for a controlled rollback outside the API.
alter function public.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text) set schema propina_private;
alter function public.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp) set schema propina_private;
revoke execute on function propina_private.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text),
 propina_private.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp) from public,anon,authenticated,service_role;
revoke execute on function turnia_marketing_public.request_registration(uuid,text,text,smallint,smallint,boolean,text),
 turnia_reservations_public.request(uuid,uuid,text,text,integer,timestamp) from public,anon,authenticated,service_role;
create function public.turnia_booking_guest_request(p_code uuid,p_request uuid,p_name text,p_email text,p_guests integer,p_start timestamp,p_notice jsonb)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_checked_booking(p_code,p_request,p_name,p_email,p_guests,p_start,p_notice)
$$;
create function public.turnia_marketing_request(p_code uuid,p_name text,p_email text,p_month smallint,p_day smallint,p_consent boolean,p_version text,p_notice jsonb)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_checked_signup(p_code,p_name,p_email,p_month,p_day,p_consent,p_version,p_notice)
$$;
revoke all on function public.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp,jsonb),
 public.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text,jsonb),
 propina_private.turnia_checked_booking(uuid,uuid,text,text,integer,timestamp,jsonb),
 propina_private.turnia_checked_signup(uuid,text,text,smallint,smallint,boolean,text,jsonb)
 from public,anon,authenticated,service_role;
grant execute on function public.turnia_booking_guest_request(uuid,uuid,text,text,integer,timestamp,jsonb),
 public.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text,jsonb),
 propina_private.turnia_checked_booking(uuid,uuid,text,text,integer,timestamp,jsonb),
 propina_private.turnia_checked_signup(uuid,text,text,smallint,smallint,boolean,text,jsonb)
 to service_role;
notify pgrst,'reload schema';
