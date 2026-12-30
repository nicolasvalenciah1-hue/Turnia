-- Web receipts are a separate delivery channel, not a substitute for email verification.
-- No tenant is activated by this migration.
alter table propina_private.turnia_booking_settings
 add column receipt_until timestamptz,
 drop constraint turnia_booking_mail_gate,
 add constraint turnia_booking_mail_gate check(not requests_enabled or
  (transactional_mail_enabled and receipt_until is null) or
  (not transactional_mail_enabled and receipt_until is not null));
alter table propina_private.turnia_booking_requests
 alter column email drop not null,
 add column web_table_id uuid,
 add constraint turnia_booking_web_table foreign key(restaurant_id,web_table_id)
  references propina_private.turnia_booking_tables(restaurant_id,id),
 add constraint turnia_booking_contact_channel check(
  (web_table_id is null and email is not null) or
  (web_table_id is not null and email is null and email_verified_at is null and notice_snapshot is not null));
create index turnia_booking_web_table_idx on propina_private.turnia_booking_requests(restaurant_id,web_table_id) where web_table_id is not null;

create function turnia_reservations_public.web_config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('name',r.name,'mode','web','privacy_url',s.privacy_url,
  'duration_minutes',s.duration_minutes,'advance_days',s.advance_days,'captcha_site_key',s.captcha_site_key,
  'menu_code',m.public_code,'notice',jsonb_build_object('purpose','booking','restaurant',r.name,
  'code',code,'url',s.privacy_url,'version',s.privacy_version,'text',
  'He leído el aviso y solicito que '||r.name||' use mi nombre y los datos de la reserva para gestionar esta mesa. Consultaré el resultado en el enlace de seguimiento.'),
  'rooms',(select jsonb_agg(jsonb_build_object('name',h.name,'plan',h.floor_plan,
   'tables',(select jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'slot',t.floor_slot,
      'shape',t.plan_shape,'capacity',t.capacity) order by t.floor_slot)
     from propina_private.turnia_booking_tables t where t.restaurant_id=r.id and t.room_id=h.id and t.active and t.floor_slot is not null))
   order by h.name) from propina_private.turnia_booking_rooms h where h.restaurant_id=r.id and h.active
   and exists(select 1 from propina_private.turnia_booking_tables t where t.restaurant_id=r.id and t.room_id=h.id and t.active and t.floor_slot is not null)))
 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=r.id and m.published is not null
 where s.request_code=code and s.requests_enabled and s.hours_enabled and not s.transactional_mail_enabled
 and s.receipt_until>now() and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and exists(select 1 from propina_private.turnia_booking_tables t join propina_private.turnia_booking_rooms h
  on h.id=t.room_id and h.restaurant_id=t.restaurant_id where t.restaurant_id=r.id and t.active and h.active and t.floor_slot is not null)
$$;
create function turnia_reservations_public.web_slots(code uuid,d date,guests integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare cfg jsonb;rid uuid;raw jsonb;
begin
 cfg:=turnia_reservations_public.web_config(code);
 if cfg is null or d is null or d<(now() at time zone 'America/Santiago')::date
 or d>(now() at time zone 'America/Santiago')::date+(cfg->>'advance_days')::int or guests is null or guests not between 1 and 40 then return null; end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 raw:=propina_private.turnia_booking_slots_internal(rid,d,guests,(cfg->>'duration_minutes')::int);
 return jsonb_build_object('duration_minutes',cfg->'duration_minutes','slots',coalesce(jsonb_agg(x->>'local_start' order by x->>'local_start'),'[]'::jsonb),
 'choices',coalesce(jsonb_object_agg(x->>'local_start',ids),'{}'::jsonb))
 from jsonb_array_elements(raw->'slots') x cross join lateral (
  select jsonb_agg(t.id order by t.floor_slot) ids from jsonb_array_elements(x->'tables') a
  join propina_private.turnia_booking_tables t on t.id=(a->>'id')::uuid and t.restaurant_id=rid and t.floor_slot is not null
  where not exists(select 1 from propina_private.turnia_booking_requests q
   where q.restaurant_id=rid and q.web_table_id=t.id and q.status='pending' and q.expires_at>now()
   and q.local_start<(x->>'local_start')::timestamp+(cfg->>'duration_minutes')::int*interval '1 minute'
   and q.local_start+q.duration_minutes*interval '1 minute'>(x->>'local_start')::timestamp)
 ) matches where ids is not null and ((x->>'local_start')::timestamp at time zone 'America/Santiago')>=now()+interval '30 minutes';
end $$;
create function turnia_reservations_public.web_request(code uuid,req uuid,person text,guests integer,st timestamp,tid uuid,notice jsonb)
returns boolean language plpgsql security definer set search_path='' as $$
declare cfg jsonb; rid uuid; previous propina_private.turnia_booking_requests%rowtype; options jsonb;
begin
 if req is null or tid is null or person is null or length(btrim(person)) not between 1 and 100 or guests is null or guests not between 1 and 40 or st is null or st<>date_trunc('minute',st) then return false; end if;
 select restaurant_id into rid from propina_private.turnia_booking_settings where request_code=code;
 if rid is null then return false; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('turnia-booking:'||rid::text,0));
 cfg:=turnia_reservations_public.web_config(code);
 if cfg is null or cfg->'notice' is distinct from notice then return false; end if;
 select * into previous from propina_private.turnia_booking_requests where restaurant_id=rid and request_id=req;
 if found then return previous.guest_name=btrim(person) and previous.party_size=guests and previous.local_start=st
   and previous.web_table_id=tid and previous.status='pending' and previous.expires_at>now(); end if;
 if (select count(*) from propina_private.turnia_booking_requests where restaurant_id=rid and received_at>now()-interval '10 minutes')>=20 then return false;end if;
 options:=turnia_reservations_public.web_slots(code,st::date,guests);
 if not coalesce((options->'choices'->to_char(st,'YYYY-MM-DD"T"HH24:MI')) ? tid::text,false) then return false; end if;
 insert into propina_private.turnia_booking_requests(restaurant_id,request_id,guest_name,party_size,local_start,duration_minutes,expires_at,notice_snapshot,web_table_id)
 values(rid,req,btrim(person),guests,st,(cfg->>'duration_minutes')::int,least(st at time zone 'America/Santiago',now()+interval '24 hours'),notice,tid);
 return true;
end $$;
-- The receipt is a random, private request reference. It never reveals email, names of guests or other reservations.
create function turnia_reservations_public.web_status(code uuid,req uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('name',r.name,'status',case when q.status='pending' and q.expires_at<=now() then 'expired'
    when q.status='accepted' then b.status else q.status end,
    'start',to_char(coalesce(b.starts_at at time zone 'America/Santiago',q.local_start),'YYYY-MM-DD"T"HH24:MI'),
    'guests',coalesce(b.party_size,q.party_size),'table',t.name)
 from propina_private.turnia_booking_requests q
 join propina_private.turnia_booking_settings s on s.restaurant_id=q.restaurant_id and s.request_code=code
 join public.propina_restaurants r on r.id=q.restaurant_id and r.active and r.archived_at is null
 left join propina_private.turnia_bookings b on b.restaurant_id=r.id and b.id=q.booking_id
 join propina_private.turnia_booking_tables t on t.restaurant_id=r.id and t.id=coalesce(b.table_id,q.web_table_id)
 where q.request_id=req and q.web_table_id is not null and now()<greatest(q.expires_at,b.ends_at)+interval '48 hours'
$$;
create function public.turnia_booking_web_config(p_code uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select turnia_reservations_public.web_config(p_code) $$;
create function public.turnia_booking_web_slots(p_code uuid,p_date date,p_guests integer) returns jsonb language sql stable security invoker set search_path='' as $$ select turnia_reservations_public.web_slots(p_code,p_date,p_guests) $$;
create function public.turnia_booking_web_request(p_code uuid,p_request uuid,p_name text,p_guests integer,p_start timestamp,p_table uuid,p_notice jsonb) returns boolean language sql security invoker set search_path='' as $$ select turnia_reservations_public.web_request(p_code,p_request,p_name,p_guests,p_start,p_table,p_notice) $$;
create function public.turnia_booking_web_status(p_code uuid,p_request uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select turnia_reservations_public.web_status(p_code,p_request) $$;
revoke all on function turnia_reservations_public.web_config(uuid),turnia_reservations_public.web_slots(uuid,date,integer),
 turnia_reservations_public.web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb),turnia_reservations_public.web_status(uuid,uuid),
 public.turnia_booking_web_config(uuid),public.turnia_booking_web_slots(uuid,date,integer),
 public.turnia_booking_web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb),public.turnia_booking_web_status(uuid,uuid) from public,anon,authenticated;
grant execute on function turnia_reservations_public.web_config(uuid),turnia_reservations_public.web_slots(uuid,date,integer),
 turnia_reservations_public.web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb),turnia_reservations_public.web_status(uuid,uuid),
 public.turnia_booking_web_config(uuid),public.turnia_booking_web_slots(uuid,date,integer),
 public.turnia_booking_web_request(uuid,uuid,text,integer,timestamp,uuid,jsonb),public.turnia_booking_web_status(uuid,uuid) to service_role;

-- Keep mail-based signups, verification, resends and delivery separate.
CREATE OR REPLACE FUNCTION turnia_reservations_public.config(code uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object('name',r.name,'privacy_url',s.privacy_url,'captcha_site_key',s.captcha_site_key,'duration_minutes',s.duration_minutes,'advance_days',s.advance_days,'menu_code',propina_private.turnia_booking_menu_code(r.id))
 from propina_private.turnia_booking_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 where s.request_code=code and s.transactional_mail_enabled and s.requests_enabled and s.hours_enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
$function$
;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_link_for_menu(code uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result uuid;
begin
 select s.request_code into result from propina_private.turnia_menus m
 join propina_private.turnia_booking_settings s on s.restaurant_id=m.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and s.requests_enabled and s.hours_enabled and (s.transactional_mail_enabled or (s.receipt_until>now() and turnia_reservations_public.web_config(s.request_code) is not null)) and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
 return result;
end;
$function$
;
CREATE OR REPLACE FUNCTION propina_private.turnia_booking_mail_enqueue()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare b record;due timestamptz;
begin
 if new.web_table_id is not null then return new;end if;
 if tg_op='INSERT' then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at) values(new.restaurant_id,new.id,'verify',now(),new.expires_at);
 elsif new.status is distinct from old.status and new.email_verified_at is not null and new.status in ('accepted','declined') then
 if new.status='accepted' then
 select starts_at,revision into b from propina_private.turnia_bookings where restaurant_id=new.restaurant_id and id=new.booking_id;
 if found and b.starts_at>now() then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at,booking_revision) values(new.restaurant_id,new.id,'accepted',now(),b.starts_at,b.revision) on conflict do nothing;
 due:=greatest(now()+interval '2 hours',b.starts_at-interval '24 hours');
 if due<b.starts_at-interval '2 hours' then
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at,booking_revision) values(new.restaurant_id,new.id,'reminder',due,b.starts_at-interval '2 hours',b.revision) on conflict do nothing;
 end if;
 end if;
 else
 insert into propina_private.turnia_booking_mail_queue(restaurant_id,request_id,kind,due_at,expires_at) values(new.restaurant_id,new.id,'declined',now(),now()+interval '24 hours') on conflict do nothing;
 end if;
 end if;
 return new;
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
 return jsonb_build_object('requests_enabled',coalesce((select requests_enabled and (transactional_mail_enabled or receipt_until>now()) from propina_private.turnia_booking_settings where restaurant_id=rid),false),'code',(select request_code from propina_private.turnia_booking_settings where restaurant_id=rid and (requests_enabled or propina_private.turnia_can_manage_menu(rid))),'requests',coalesce((select jsonb_agg(case when propina_private.turnia_can_manage_menu(rid) then to_jsonb(q)-'request_id'-'reviewed_by' else jsonb_build_object('id',q.id,'guest_name',q.guest_name,'email',q.email,'web_table_id',q.web_table_id,'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes) end order by received_at) from (select * from propina_private.turnia_booking_requests where restaurant_id=rid and status='pending' and (email_verified_at is not null or web_table_id is not null) and expires_at>now() order by received_at limit 100) q),'[]'::jsonb));
end;
$function$
;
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
 saved:=propina_private.turnia_booking_save(rid,null,0,q.id,jsonb_build_object('table_ids',tids,'guest_name',q.guest_name,'guest_contact',coalesce(q.email,''),'party_size',q.party_size,'local_start',q.local_start,'duration_minutes',q.duration_minutes,'source','manual','status','confirmed','note','Solicitud web aceptada'));
 update propina_private.turnia_booking_requests set status='accepted',booking_id=(saved->>'id')::uuid,reviewed_at=now(),reviewed_by=auth.uid() where id=qid;
 return jsonb_build_object('status','accepted','booking_id',saved->>'id');
end;
$function$
;
