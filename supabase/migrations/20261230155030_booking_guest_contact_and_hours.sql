-- Keep contact information separate from verified email and the public receipt.
alter table propina_private.turnia_booking_requests
 add column web_phone text,
 add column web_contact_email text,
 add constraint turnia_booking_web_contact_valid check (
  (web_table_id is not null or (web_phone is null and web_contact_email is null))
  and (web_phone is null or (length(web_phone)<=32 and web_phone ~ '^[+]?[0-9 ()-]{7,32}$'
   and length(regexp_replace(web_phone,'[^0-9]','','g')) between 7 and 15))
  and (web_contact_email is null or (length(web_contact_email)<=160
   and web_contact_email ~ '^[-A-Za-z0-9._+%]+@[A-Za-z0-9-]+([.][A-Za-z0-9-]+)+$')));
alter table propina_private.turnia_booking_settings add column web_paused boolean not null default false;

CREATE OR REPLACE FUNCTION turnia_reservations_public.web_config(code uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object('name',r.name,'mode','web','contact_fields',true,'privacy_url',s.privacy_url,
  'duration_minutes',s.duration_minutes,'advance_days',s.advance_days,'captcha_site_key',s.captcha_site_key,
  'menu_code',m.public_code,'notice',jsonb_build_object('purpose','booking','restaurant',r.name,
  'code',code,'url',s.privacy_url,'version',s.privacy_version||'-contacto-v1','text',
  'He leído el aviso y solicito que '||r.name||' use mi nombre, los datos de la reserva y, si los ingreso, mi teléfono y correo para gestionar esta mesa. Consultaré el resultado en el enlace de seguimiento.'),
  'rooms',(select jsonb_agg(jsonb_build_object('name',h.name,'plan',h.floor_plan,
   'tables',(select jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'slot',t.floor_slot,
      'shape',t.plan_shape,'capacity',t.capacity) order by t.floor_slot)
     from propina_private.turnia_booking_tables t where t.restaurant_id=r.id and t.room_id=h.id and t.active and t.floor_slot is not null))
   order by h.name) from propina_private.turnia_booking_rooms h where h.restaurant_id=r.id and h.active
   and exists(select 1 from propina_private.turnia_booking_tables t where t.restaurant_id=r.id and t.room_id=h.id and t.active and t.floor_slot is not null)))
 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=r.id and m.published is not null
 where s.request_code=code and s.requests_enabled and s.hours_enabled and not s.transactional_mail_enabled
 and not s.web_paused and s.receipt_until>now() and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and exists(select 1 from propina_private.turnia_booking_tables t join propina_private.turnia_booking_rooms h
  on h.id=t.room_id and h.restaurant_id=t.restaurant_id where t.restaurant_id=r.id and t.active and h.active and t.floor_slot is not null)
$function$
;
CREATE OR REPLACE FUNCTION turnia_reservations_public.web_request(code uuid, req uuid, person text, guests integer, st timestamp without time zone, tid uuid, notice jsonb, phone text, contact_email text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare cfg jsonb; rid uuid; previous propina_private.turnia_booking_requests%rowtype; options jsonb;
begin
 if (phone is not null and (length(phone)>32 or phone !~ '^[+]?[0-9 ()-]{7,32}$'
  or length(regexp_replace(phone,'[^0-9]','','g')) not between 7 and 15))
  or (contact_email is not null and (length(contact_email)>160
  or contact_email !~ '^[-A-Za-z0-9._+%]+@[A-Za-z0-9-]+([.][A-Za-z0-9-]+)+$')) then return false; end if;
 if req is null or tid is null or person is null or length(btrim(person)) not between 1 and 100 or guests is null or guests not between 1 and 40 or st is null or st<>date_trunc('minute',st) then return false; end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 if rid is null then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 cfg:=turnia_reservations_public.web_config(code);
 if cfg is null or cfg->'notice' is distinct from notice then return false; end if;
 select * into previous from propina_private.turnia_booking_requests where restaurant_id=rid and request_id=req;
 if found then return previous.guest_name=btrim(person) and previous.party_size=guests and previous.local_start=st
   and previous.web_phone is not distinct from phone and previous.web_contact_email is not distinct from contact_email
   and previous.web_table_id=tid and previous.status='pending' and previous.expires_at>now(); end if;
 if (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and received_at>now()-interval '10 minutes')>=20 then return false;end if;
 options:=turnia_reservations_public.web_slots(code,st::date,guests);
 if not coalesce((options->'choices'->to_char(st,'YYYY-MM-DD"T"HH24:MI')) ? tid::text,false) then return false; end if;
 insert into propina_private.turnia_booking_requests(restaurant_id,request_id,guest_name,party_size,local_start,duration_minutes,expires_at,notice_snapshot,web_table_id,web_phone,web_contact_email)
 values(rid,req,btrim(person),guests,st,(cfg->>'duration_minutes')::int,least(st at time zone 'America/Santiago',now()+interval '24 hours'),notice,tid,phone,contact_email);
 return true;
end $function$
;
CREATE OR REPLACE FUNCTION public.turnia_booking_web_request(p_code uuid, p_request uuid, p_name text, p_guests integer, p_start timestamp without time zone, p_table uuid, p_notice jsonb, p_phone text, p_contact_email text)
 RETURNS boolean
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select turnia_reservations_public.web_request(p_code,p_request,p_name,p_guests,p_start,p_table,p_notice,p_phone,p_contact_email) $function$
;
revoke all on function
 turnia_reservations_public.web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb,text,text),
 public.turnia_booking_web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb,text,text)
 from public,anon,authenticated;
grant execute on function
 turnia_reservations_public.web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb,text,text),
 public.turnia_booking_web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb,text,text)
 to service_role;
-- Retain the original request contract for forms with no contact details.
CREATE OR REPLACE FUNCTION turnia_reservations_public.web_request(code uuid, req uuid, person text, guests integer, st timestamp without time zone, tid uuid, notice jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 return turnia_reservations_public.web_request(code,req,person,guests,st,tid,notice,null,null);
end $function$;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_request_review(rid uuid, qid uuid, accept boolean, tids jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare q record; saved jsonb; selected jsonb;
begin
 perform propina_private.turnia_booking_operate_lock(rid);
 select * into q from propina_private.turnia_booking_requests where restaurant_id=rid and id=qid and status='pending' for update;
 if not found or (q.web_table_id is null and q.email_verified_at is null) or q.expires_at<=now() or accept is null then raise exception 'Solicitud no disponible.';end if;
 if not accept then update propina_private.turnia_booking_requests set status='declined',reviewed_at=now(),reviewed_by=auth.uid() where id=qid;return jsonb_build_object('status','declined');end if;
 if q.web_table_id is not null then
 if tids is not null and tids is distinct from jsonb_build_array(q.web_table_id) then raise exception 'Confirma la mesa solicitada.'; end if;
 tids:=jsonb_build_array(q.web_table_id);
 end if;
 if tids is null then
 selected:=propina_private.turnia_booking_suggest(rid,q.local_start,q.party_size,q.duration_minutes);
 if selected is null then raise exception 'No hay mesas disponibles para esta solicitud.';end if;
 tids:=selected->'table_ids';
 end if;
 saved:=propina_private.turnia_booking_save(rid,null,0,q.id,jsonb_build_object('table_ids',tids,'guest_name',q.guest_name,'guest_contact',coalesce(q.email,concat_ws(' · ',q.web_phone,q.web_contact_email)),'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes,'source','manual','status','confirmed','note','Solicitud web aceptada'));
 update propina_private.turnia_booking_requests set status='accepted',booking_id=(saved->>'id')::uuid,reviewed_at=now(),reviewed_by=auth.uid() where id=qid;
 return jsonb_build_object('status','accepted','booking_id',saved->>'id');
end;
$function$
;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_request_list(rid uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled and not web_paused and (transactional_mail_enabled or receipt_until>now()) from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and (requests_enabled or propina_private.turnia_can_manage_menu(rid))),'requests',coalesce((select jsonb_agg(case when propina_private.turnia_can_manage_menu(rid) then to_jsonb(q)-'request_id'-'reviewed_by' else jsonb_build_object('id',q.id,'guest_name',q.guest_name,'email',q.email,'web_phone',q.web_phone,'web_contact_email',q.web_contact_email,'web_table_id',q.web_table_id,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes) end order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and (email_verified_at is not null or web_table_id is not null) and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$function$
;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_schedule(rid uuid, d date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if propina_private.turnia_booking_can_operate(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501';end if;
 if d is null or d<(now() at time zone 'America/Santiago')::date-(case when propina_private.turnia_can_manage_menu(rid) then 730 else 1 end) or d>(now() at time zone 'America/Santiago')::date+365 then raise exception 'Fecha fuera de rango.';end if;
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then
  return jsonb_build_object('blocks',coalesce((select jsonb_agg(jsonb_build_object(
   'table_id',b.table_id,'starts_at',b.starts_at,'ends_at',b.ends_at) order by b.starts_at)
   from propina_private.turnia_booking_blocks b where b.restaurant_id=rid and b.active
   and b.starts_at<((d+1)::timestamp at time zone 'America/Santiago')
   and b.ends_at>(d::timestamp at time zone 'America/Santiago')),'[]'::jsonb));
 end if;
 return jsonb_build_object('enabled',coalesce((select hours_enabled and not web_paused from propina_private.turnia_booking_settings where restaurant_id=rid),false),
 'web_mode',coalesce((select requests_enabled and receipt_until>now() and not transactional_mail_enabled from propina_private.turnia_booking_settings where restaurant_id=rid),false),
 'week',(select jsonb_agg(coalesce(h.windows,'[]'::jsonb) order by i) from generate_series(1,7) i left join propina_private.turnia_booking_hours h on h.restaurant_id=rid and h.weekday=i),
 'special',(select windows from propina_private.turnia_booking_special_days where restaurant_id=rid and service_date=d),
 'blocks',coalesce((select jsonb_agg(to_jsonb(b)-'created_by' order by starts_at) from propina_private.turnia_booking_blocks b where restaurant_id=rid and active and starts_at<((d+1)::timestamp at time zone 'America/Santiago') and ends_at>(d::timestamp at time zone 'America/Santiago')),'[]'::jsonb));
end;
$function$
;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_hours_save(rid uuid, enabled boolean, week jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare i integer; web_mode boolean;
begin
 perform propina_private.turnia_booking_lock(rid);
 if enabled is null or week is null or jsonb_typeof(week)<>'array' or jsonb_array_length(week)<>7 then raise exception 'Horario semanal inválido.';end if;
 for i in 1..7 loop
 if not propina_private.turnia_booking_windows_valid(week->(i-1)) then raise exception 'Horario semanal inválido.';end if;
 insert into propina_private.turnia_booking_hours(restaurant_id,weekday,windows) values(rid,i,week->(i-1)) on conflict(restaurant_id,weekday) do update set windows=excluded.windows;
 end loop;
 -- The web pause preserves the schedule, older receipts and manual bookings.
 web_mode:=exists(select 1 from propina_private.turnia_booking_settings
  where restaurant_id=rid and requests_enabled and receipt_until is not null and not transactional_mail_enabled);
 if web_mode then
  update propina_private.turnia_booking_settings set web_paused=not enabled where restaurant_id=rid;
 else
  insert into propina_private.turnia_booking_settings(restaurant_id,hours_enabled,web_paused) values(rid,enabled,false)
   on conflict(restaurant_id) do update set hours_enabled=excluded.hours_enabled,web_paused=false;
 end if;
 if (enabled or web_mode) and exists(select 1 from propina_private.turnia_bookings b where b.restaurant_id=rid and b.status in ('pending','confirmed','seated') and b.ends_at>now() and not propina_private.turnia_booking_in_hours(rid,b.starts_at,b.ends_at)) then raise exception 'Existen reservas activas fuera del nuevo horario.';end if;
 if web_mode and exists(select 1 from propina_private.turnia_booking_requests q
  where q.restaurant_id=rid and q.status='pending' and q.web_table_id is not null and q.expires_at>now()
  and not propina_private.turnia_booking_in_hours(rid,q.local_start at time zone 'America/Santiago',
   (q.local_start at time zone 'America/Santiago')+q.duration_minutes*interval '1 minute'))
 then raise exception 'Hay solicitudes pendientes fuera del nuevo horario. Revísalas antes de cambiar las franjas.';end if;
end;
$function$
;
