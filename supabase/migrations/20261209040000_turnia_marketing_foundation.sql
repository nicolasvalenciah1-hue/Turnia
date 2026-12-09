-- Turnia Marketing phase 1: private, disabled-by-default foundation.
-- Requires the digital menu migration. No production emails or public write RPCs.
create table propina_private.turnia_marketing_settings (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 enabled boolean not null default false,
 privacy_url text,
 consent_version text not null default 'draft-v1',
 birthday_discount_percent integer not null default 10 check(birthday_discount_percent between 1 and 100),
 birthday_lead_days integer not null default 7 check(birthday_lead_days between 0 and 30),
 updated_at timestamptz not null default now(),
 check(not enabled or (privacy_url is not null and privacy_url ~ '^https://' and consent_version <> 'draft-v1'))
);

create table propina_private.turnia_marketing_contacts (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 name text not null check(char_length(btrim(name)) between 1 and 100),
 email text not null check(char_length(email) between 3 and 254 and email=lower(btrim(email)) and email ~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'),
 birthday_month smallint,
 birthday_day smallint,
 status text not null default 'pending' check(status in ('pending','subscribed','unsubscribed')),
 consent_version text not null check(char_length(consent_version) between 1 and 100),
 consent_requested_at timestamptz not null default now(),
 confirmed_at timestamptz,
 unsubscribed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(restaurant_id,email),
 unique(restaurant_id,id),
 check((birthday_month is null and birthday_day is null) or
 (birthday_month is not null and birthday_day is not null and birthday_month between 1 and 12 and birthday_day between 1 and
 case birthday_month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end)),
 check((status='pending' and confirmed_at is null and unsubscribed_at is null) or
 (status='subscribed' and confirmed_at is not null and unsubscribed_at is null) or
 (status='unsubscribed' and unsubscribed_at is not null))
);
alter table propina_private.turnia_marketing_contacts add column mail_suppressed_at timestamptz;
create index turnia_marketing_birthdays on propina_private.turnia_marketing_contacts(restaurant_id,birthday_month,birthday_day) where status='subscribed';

create table propina_private.turnia_marketing_tokens (
 token_hash text primary key check(token_hash ~ '^[0-9a-f]{64}$'),
 restaurant_id uuid not null,
 contact_id uuid not null,
 purpose text not null check(purpose in ('confirm','unsubscribe')),
 created_at timestamptz not null default now(),
 expires_at timestamptz not null,
 used_at timestamptz,
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade,
 check(expires_at>created_at)
);

create table propina_private.turnia_marketing_consent_events (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 contact_id uuid not null,
 event_type text not null check(event_type in ('requested','confirmed','unsubscribed')),
 consent_version text not null,
 occurred_at timestamptz not null default now(),
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade
);

-- Deny anonymous/authenticated table access, including reads of customer emails.
-- Service operations must be implemented with explicit tenant validation, not browser credentials.
alter table propina_private.turnia_marketing_settings enable row level security;
alter table propina_private.turnia_marketing_contacts enable row level security;
alter table propina_private.turnia_marketing_tokens enable row level security;
alter table propina_private.turnia_marketing_consent_events enable row level security;
revoke all on propina_private.turnia_marketing_settings,propina_private.turnia_marketing_contacts,propina_private.turnia_marketing_tokens,propina_private.turnia_marketing_consent_events from public,anon,authenticated;

-- No grants to guests, no scheduled jobs, no mailing credentials.
-- A later verified server endpoint must write consent events and contact status atomically.

-- Public config is deliberately non-sensitive; only enabled, published restaurants.
-- No guest is granted table access or permission to insert customer records.
alter table propina_private.turnia_marketing_settings add column captcha_site_key text;
alter table propina_private.turnia_marketing_settings add constraint marketing_captcha_required
 check(not enabled or (captcha_site_key is not null and char_length(captcha_site_key) between 10 and 100));

create schema turnia_marketing_public;
revoke all on schema turnia_marketing_public from public;
grant usage on schema turnia_marketing_public to anon,authenticated,service_role;
create function turnia_marketing_public.config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('privacy_url',s.privacy_url,'consent_version',s.consent_version,'captcha_site_key',s.captcha_site_key)
 from propina_private.turnia_marketing_settings s
 join propina_private.turnia_menus m on m.restaurant_id=s.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and s.enabled and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;
revoke all on function turnia_marketing_public.config(uuid) from public;
grant execute on function turnia_marketing_public.config(uuid) to anon,authenticated,service_role;
create function public.turnia_marketing_config(p_code uuid)
returns jsonb language sql stable security invoker set search_path='' as $$ select turnia_marketing_public.config(p_code) $$;
revoke all on function public.turnia_marketing_config(uuid) from public;
grant execute on function public.turnia_marketing_config(uuid) to anon,authenticated,service_role;

-- Durable queue: one initial verification job per contact; no marketing sends.
create table propina_private.turnia_marketing_confirmation_queue (
 restaurant_id uuid not null,
 contact_id uuid primary key,
 created_at timestamptz not null default now(),
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade
);
alter table propina_private.turnia_marketing_confirmation_queue enable row level security;
revoke all on propina_private.turnia_marketing_confirmation_queue from public,anon,authenticated;
-- Server-only boundary. The edge handler must validate CAPTCHA, origin and rate
-- limits before invoking. Existing contacts are never overwritten by a guest.
-- A subsequent confirmation-email worker is required before enabling any tenant.
create function turnia_marketing_public.request_registration(code uuid, person_name text, person_email text,
 birth_month smallint,birth_day smallint, consent boolean, version text)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; cid uuid; cfg jsonb; normalized text:=lower(btrim(person_email));
begin
 if consent is distinct from true then return false; end if;
 cfg:=turnia_marketing_public.config(code);
 if cfg is null or version is distinct from cfg->>'consent_version' then return false; end if;
 if person_name is null or char_length(btrim(person_name)) not between 1 and 100
 or normalized is null or char_length(normalized) not between 3 and 254
 or normalized !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then return false; end if;
 if not ((birth_month is null and birth_day is null) or
 (birth_month is not null and birth_day is not null and birth_month between 1 and 12 and birth_day between 1 and
 case birth_month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end)) then return false; end if;
 select m.restaurant_id into rid from propina_private.turnia_menus m where m.public_code=code;
 if rid is null then return false; end if;
 -- Bound new requests per tenant; serialize the check to avoid races.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(rid::text, 0));
 if (select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and created_at>now()-interval '10 minutes')>=50 then return false; end if;
 insert into propina_private.turnia_marketing_contacts(restaurant_id,name,email,birthday_month,birthday_day,consent_version)
 values(rid,btrim(person_name),normalized,birth_month,birth_day,version)
 on conflict(restaurant_id,email) do nothing returning id into cid;
 if cid is not null then
 insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
 values(rid,cid,'requested',version);
 insert into propina_private.turnia_marketing_confirmation_queue(restaurant_id,contact_id) values(rid,cid);
 end if;
 return true;
end;
$$;
revoke all on function turnia_marketing_public.request_registration(uuid,text,text,smallint,smallint,boolean,text) from public,anon,authenticated;
grant execute on function turnia_marketing_public.request_registration(uuid,text,text,smallint,smallint,boolean,text) to service_role;
create function public.turnia_marketing_request(p_code uuid,p_name text,p_email text,p_month smallint,p_day smallint,p_consent boolean,p_version text)
returns boolean language sql security invoker set search_path='' as $$
 select turnia_marketing_public.request_registration(p_code,p_name,p_email,p_month,p_day,p_consent,p_version)
$$;
revoke all on function public.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text) from public,anon,authenticated;
grant execute on function public.turnia_marketing_request(uuid,text,text,smallint,smallint,boolean,text) to service_role;

-- Authenticated management boundary: only confirmed restaurant editors, never workers.
create function propina_private.turnia_marketing_admin(rid uuid, search text, state text, page integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb; needle text:=lower(btrim(coalesce(search,''))); today date:=(now() at time zone 'America/Santiago')::date;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso para administrar este restaurante.' using errcode='42501'; end if;
 if length(needle)>100 or state is null or state not in ('all','pending','subscribed','unsubscribed') or page is null or page not between 0 and 10000 then raise exception 'Filtro inválido.'; end if;
 with contacts as (
 select c.*, (select min(candidate) from (
 select pg_catalog.make_date(y,c.birthday_month,least(c.birthday_day,case when c.birthday_month=2 and not (y%4=0 and (y%100<>0 or y%400=0)) then 28 else 31 end)) as candidate
 from (values(extract(year from today)::int),(extract(year from today)::int+1)) years(y)
 where c.birthday_month is not null) dates where candidate>=today) as next_birthday
 from propina_private.turnia_marketing_contacts c where c.restaurant_id=rid
 ), filtered as (
 select * from contacts where (state='all' or status=state) and (needle='' or strpos(lower(name),needle)>0 or strpos(email,needle)>0)
 ), paged as (
 select id,name,email,status,birthday_month,birthday_day,next_birthday,created_at,confirmed_at from filtered order by created_at desc,id limit 50 offset page*50
 )
 select jsonb_build_object(
 'settings',coalesce((select jsonb_build_object('enabled',s.enabled,'birthday_discount_percent',s.birthday_discount_percent,'birthday_lead_days',s.birthday_lead_days,'updated_at',s.updated_at) from propina_private.turnia_marketing_settings s where s.restaurant_id=rid),
 jsonb_build_object('enabled',false,'birthday_discount_percent',10,'birthday_lead_days',7,'updated_at',null)),
 'counts',jsonb_build_object('total',(select count(*) from contacts),'subscribed',(select count(*) from contacts where status='subscribed'),'pending',(select count(*) from contacts where status='pending'),'unsubscribed',(select count(*) from contacts where status='unsubscribed'),'birthdays',(select count(*) from contacts where status='subscribed' and next_birthday<today+30)),
 'confirmation_delivery',(select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_marketing_confirmation_queue where restaurant_id=rid group by status) qstats),
 'total_filtered',(select count(*) from filtered),
 'contacts',coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc,p.id) from paged p),'[]'::jsonb),
 'birthdays',coalesce((select jsonb_agg(to_jsonb(b) order by b.next_birthday,b.id) from (select id,name,next_birthday from contacts where status='subscribed' and next_birthday<today+30 order by next_birthday,id limit 50) b),'[]'::jsonb)
 ) into result;
 return result;
end;
$$;
revoke all on function propina_private.turnia_marketing_admin(uuid,text,text,integer) from public,anon;
grant execute on function propina_private.turnia_marketing_admin(uuid,text,text,integer) to authenticated;
create function public.turnia_marketing_admin(p_restaurant uuid,p_search text,p_status text,p_page integer)
returns jsonb language sql stable security invoker set search_path='' as $$ select propina_private.turnia_marketing_admin(p_restaurant,p_search,p_status,p_page) $$;
revoke all on function public.turnia_marketing_admin(uuid,text,text,integer) from public,anon;
grant execute on function public.turnia_marketing_admin(uuid,text,text,integer) to authenticated;

-- Saving benefits is independent of activation; admins may pause but cannot start
-- real collection until the operational email/privacy/abuse gates are reviewed.
create function propina_private.turnia_marketing_save(rid uuid, discount integer, lead integer, pause boolean)
returns void language plpgsql security definer set search_path='' as $$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso para administrar este restaurante.' using errcode='42501'; end if;
 if discount is null or discount not between 1 and 100 or lead is null or lead not between 0 and 30 or pause is null then raise exception 'Beneficio inválido.'; end if;
 insert into propina_private.turnia_marketing_settings(restaurant_id,birthday_discount_percent,birthday_lead_days)
 values(rid,discount,lead)
 on conflict(restaurant_id) do update set birthday_discount_percent=excluded.birthday_discount_percent,birthday_lead_days=excluded.birthday_lead_days,enabled=case when pause then false else turnia_marketing_settings.enabled end,updated_at=now();
end;
$$;
revoke all on function propina_private.turnia_marketing_save(uuid,integer,integer,boolean) from public,anon;
grant execute on function propina_private.turnia_marketing_save(uuid,integer,integer,boolean) to authenticated;
create function public.turnia_marketing_save(p_restaurant uuid,p_discount integer,p_lead integer,p_pause boolean)
returns void language sql security invoker set search_path='' as $$ select propina_private.turnia_marketing_save(p_restaurant,p_discount,p_lead,p_pause) $$;
revoke all on function public.turnia_marketing_save(uuid,integer,integer,boolean) from public,anon;
grant execute on function public.turnia_marketing_save(uuid,integer,integer,boolean) to authenticated;

-- Campaign editor: drafts and proposed dates only. No delivery job reads this table.
create table propina_private.turnia_marketing_campaigns (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 title text not null check(char_length(btrim(title)) between 1 and 100),
 subject text not null check(char_length(btrim(subject)) between 1 and 150),
 body text not null check(char_length(btrim(body)) between 1 and 5000),
 audience text not null check(audience in ('all','birthday_month')),
 birthday_month integer check(birthday_month between 1 and 12),
 cta text not null check(cta in ('none','menu')),
 accent text not null check(accent ~ '^#[0-9a-fA-F]{6}$'),
 discount integer check(discount between 1 and 100),
 planned_at timestamptz,
 status text not null default 'draft' check(status in ('draft','planned','cancelled')),
 revision integer not null default 1 check(revision>0),
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check((audience='all' and birthday_month is null) or (audience='birthday_month' and birthday_month is not null)),
 check(status<>'planned' or planned_at is not null)
);
create index turnia_marketing_campaigns_restaurant on propina_private.turnia_marketing_campaigns(restaurant_id,updated_at desc);
alter table propina_private.turnia_marketing_campaigns enable row level security;
revoke all on propina_private.turnia_marketing_campaigns from public,anon,authenticated;

create function propina_private.turnia_campaign_list(rid uuid, page integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if page is null or page not between 0 and 10000 then raise exception 'Página inválida.'; end if;
 return jsonb_build_object('total',(select count(*) from propina_private.turnia_marketing_campaigns where restaurant_id=rid),
 'subscribed',(select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and status='subscribed'),
 'months',(select coalesce(jsonb_object_agg(birthday_month,n),'{}'::jsonb) from (select birthday_month,count(*) n from propina_private.turnia_marketing_contacts where restaurant_id=rid and status='subscribed' and birthday_month is not null group by birthday_month) m),
 'campaigns',(select coalesce(jsonb_agg(to_jsonb(c) order by updated_at desc,id),'[]'::jsonb) from (select id,title,subject,body,audience,birthday_month,cta,accent,discount,planned_at,status,revision,updated_at from propina_private.turnia_marketing_campaigns where restaurant_id=rid order by updated_at desc,id limit 25 offset page*25) c));
end;
$$;
revoke all on function propina_private.turnia_campaign_list(uuid,integer) from public,anon;
grant execute on function propina_private.turnia_campaign_list(uuid,integer) to authenticated;
create function public.turnia_campaign_list(p_restaurant uuid,p_page integer)
returns jsonb language sql stable security invoker set search_path='' as $$ select propina_private.turnia_campaign_list(p_restaurant,p_page) $$;
revoke all on function public.turnia_campaign_list(uuid,integer) from public,anon;
grant execute on function public.turnia_campaign_list(uuid,integer) to authenticated;

create function propina_private.turnia_campaign_save(rid uuid,cid uuid,expected integer,doc jsonb,action text)
returns uuid language plpgsql security definer set search_path='' as $$
declare t text:=btrim(doc->>'title'); s text:=btrim(doc->>'subject'); b text:=btrim(doc->>'body'); a text:=doc->>'audience'; m integer; d integer; c text:=doc->>'cta'; color text:=doc->>'accent'; p timestamptz; result uuid; next_status text;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if action is null or action not in ('draft','planned','cancelled') or expected is null then raise exception 'Acción inválida.'; end if;
 if action='cancelled' then
 update propina_private.turnia_marketing_campaigns set status='cancelled',revision=revision+1,updated_at=now() where id=cid and restaurant_id=rid and revision=expected returning id into result;
 if result is null then raise exception 'Campaña no disponible o versión desactualizada.'; end if; return result;
 end if;
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>30000 or t is null or length(t) not between 1 and 100 or s is null or length(s) not between 1 and 150 or b is null or length(b) not between 1 and 5000 or a is null or a not in ('all','birthday_month') or c is null or c not in ('none','menu') or color is null or color !~ '^#[0-9a-fA-F]{6}$' then raise exception 'Revisa los campos de la campaña.'; end if;
 m:=(doc->>'birthday_month')::integer; d:=(doc->>'discount')::integer; p:=(doc->>'planned_at')::timestamptz;
 if (a='all' and m is not null) or (a='birthday_month' and (m is null or m not between 1 and 12)) or (d is not null and d not between 1 and 100) then raise exception 'Segmento o descuento inválido.'; end if;
 if action='planned' and (p is null or p<=now()) then raise exception 'Selecciona una fecha futura.'; end if;
 if action='draft' then p:=null; end if;
 if cid is null then
 if expected<>0 then raise exception 'Versión inválida.'; end if;
 insert into propina_private.turnia_marketing_campaigns(restaurant_id,title,subject,body,audience,birthday_month,cta,accent,discount,planned_at,status,created_by)
 values(rid,t,s,b,a,m,c,color,d,p,action,auth.uid()) returning id into result;
 else
 update propina_private.turnia_marketing_campaigns set title=t,subject=s,body=b,audience=a,birthday_month=m,cta=c,accent=color,discount=d,planned_at=p,status=action,revision=revision+1,updated_at=now()
 where id=cid and restaurant_id=rid and revision=expected returning id into result;
 if result is null then raise exception 'Campaña no disponible o versión desactualizada.'; end if;
 end if;
 return result;
end;
$$;
revoke all on function propina_private.turnia_campaign_save(uuid,uuid,integer,jsonb,text) from public,anon;
grant execute on function propina_private.turnia_campaign_save(uuid,uuid,integer,jsonb,text) to authenticated;
create function public.turnia_campaign_save(p_restaurant uuid,p_id uuid,p_revision integer,p_document jsonb,p_action text)
returns uuid language sql security invoker set search_path='' as $$ select propina_private.turnia_campaign_save(p_restaurant,p_id,p_revision,p_document,p_action) $$;
revoke all on function public.turnia_campaign_save(uuid,uuid,integer,jsonb,text) from public,anon;
grant execute on function public.turnia_campaign_save(uuid,uuid,integer,jsonb,text) to authenticated;

-- Automation rules and read-only simulation; no scheduled execution or delivery.
create table propina_private.turnia_marketing_rules (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 kind text not null check(kind in ('birthday','welcome','happy_hour','weekly')),
 enabled boolean not null default false,
 subject text not null check(char_length(btrim(subject)) between 1 and 150),
 body text not null check(char_length(btrim(body)) between 1 and 5000),
 weekday integer check(weekday between 1 and 7),
 local_time time not null default '12:00',
 revision integer not null default 1,
 updated_at timestamptz not null default now(),
 primary key(restaurant_id,kind),
 check((kind in ('happy_hour','weekly') and weekday is not null) or (kind in ('birthday','welcome') and weekday is null))
);
alter table propina_private.turnia_marketing_rules enable row level security;
revoke all on propina_private.turnia_marketing_rules from public,anon,authenticated;

create function propina_private.turnia_rules_save(rid uuid,k text,expected integer,doc jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare changed integer; sub text:=btrim(doc->>'subject'); msg text:=btrim(doc->>'body'); day integer:=(doc->>'weekday')::integer; at_time time:=(doc->>'local_time')::time; on_state boolean:=(doc->>'enabled')::boolean;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if k is null or k not in ('birthday','welcome','happy_hour','weekly') or expected is null or expected<0 or sub is null or length(sub) not between 1 and 150 or msg is null or length(msg) not between 1 and 5000 or at_time is null or at_time >= '24:00'::time or on_state is null or (k in ('birthday','welcome') and day is not null) or (k in ('happy_hour','weekly') and (day is null or day not between 1 and 7)) then raise exception 'Regla inválida.'; end if;
 if expected=0 then
 insert into propina_private.turnia_marketing_rules(restaurant_id,kind,enabled,subject,body,weekday,local_time) values(rid,k,on_state,sub,msg,day,at_time) on conflict do nothing;
 else
 update propina_private.turnia_marketing_rules set enabled=on_state,subject=sub,body=msg,weekday=day,local_time=at_time,revision=revision+1,updated_at=now() where restaurant_id=rid and kind=k and revision=expected;
 end if;
 get diagnostics changed=row_count;
 if changed<>1 then raise exception 'Regla desactualizada. Recarga.'; end if;
end;
$$;
revoke all on function propina_private.turnia_rules_save(uuid,text,integer,jsonb) from public,anon;
grant execute on function propina_private.turnia_rules_save(uuid,text,integer,jsonb) to authenticated;
create function public.turnia_rules_save(p_restaurant uuid,p_kind text,p_revision integer,p_document jsonb)
returns void language sql security invoker set search_path='' as $$ select propina_private.turnia_rules_save(p_restaurant,p_kind,p_revision,p_document) $$;
revoke all on function public.turnia_rules_save(uuid,text,integer,jsonb) from public,anon;
grant execute on function public.turnia_rules_save(uuid,text,integer,jsonb) to authenticated;

-- Preview seven local calendar days; only currently confirmed subscribers.
-- Feb 29 birthdays use Feb 28 in non-leap years. Welcome is event-driven,
-- so future confirmations are unknown and not included in the projection.
create function propina_private.turnia_rules_preview(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare today date:=(now() at time zone 'America/Santiago')::date; lead integer; result jsonb;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 select coalesce((select birthday_lead_days from propina_private.turnia_marketing_settings where restaurant_id=rid),7) into lead;
 with days as (select today+i as d from generate_series(0,6) i),
 contacts as (select birthday_month,birthday_day from propina_private.turnia_marketing_contacts where restaurant_id=rid and status='subscribed'),
 counts as (
 select r.kind,d.d,r.local_time,case when r.kind='birthday' then
 (select count(*) from contacts c where c.birthday_month=extract(month from d.d+lead) and
 (c.birthday_day=extract(day from d.d+lead) or (c.birthday_month=2 and c.birthday_day=29 and extract(day from d.d+lead)=28 and extract(month from d.d+lead+1)=3)))
 else (select count(*) from contacts) end as recipients
 from propina_private.turnia_marketing_rules r cross join days d
 where r.restaurant_id=rid and r.enabled and (r.kind='birthday' or (r.kind in ('happy_hour','weekly') and r.weekday=extract(isodow from d.d)))
 and (d.d+r.local_time) >= (now() at time zone 'America/Santiago')
 )
 select jsonb_build_object('mode','simulation','timezone','America/Santiago','birthday_lead_days',lead,
 'birthday_discount_percent',coalesce((select birthday_discount_percent from propina_private.turnia_marketing_settings where restaurant_id=rid),10),
 'rules',coalesce((select jsonb_agg(to_jsonb(r)-'restaurant_id' order by kind) from propina_private.turnia_marketing_rules r where restaurant_id=rid),'[]'::jsonb),
 'upcoming',coalesce((select jsonb_agg(jsonb_build_object('kind',kind,'date',d,'time',local_time,'recipients',recipients) order by d,local_time,kind) from counts),'[]'::jsonb))
 into result;
 return result;
end;
$$;
revoke all on function propina_private.turnia_rules_preview(uuid) from public,anon;
grant execute on function propina_private.turnia_rules_preview(uuid) to authenticated;
create function public.turnia_rules_preview(p_restaurant uuid)
returns jsonb language sql stable security invoker set search_path='' as $$ select propina_private.turnia_rules_preview(p_restaurant) $$;
revoke all on function public.turnia_rules_preview(uuid) from public,anon;
grant execute on function public.turnia_rules_preview(uuid) to authenticated;

-- Phase 5: confirmation delivery, hashed tokens and explicit consent transitions.
-- No scheduler is installed. Uncertain deliveries are never retried automatically.
alter table propina_private.turnia_marketing_confirmation_queue
 add column status text not null default 'queued' check(status in ('queued','processing','accepted','failed','uncertain','skipped')),
 add column attempt_id uuid,
 add column attempted_at timestamptz,
 add column finished_at timestamptz,
 add column provider_id text,
 add column error_code text;
create index turnia_confirmation_pending on propina_private.turnia_marketing_confirmation_queue(created_at) where status='queued';
create unique index turnia_marketing_one_token_purpose on propina_private.turnia_marketing_tokens(contact_id,purpose);

create function turnia_marketing_public.claim_confirmation()
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare job record; aid uuid:=gen_random_uuid();
begin
 -- A crashed worker may have sent mail; require review rather than duplicate.
 update propina_private.turnia_marketing_confirmation_queue set status='uncertain',finished_at=now(),error_code='worker_timeout'
 where status='processing' and attempted_at<now()-interval '10 minutes';
 update propina_private.turnia_marketing_confirmation_queue set status='skipped',finished_at=now(),error_code='request_expired'
 where status='queued' and created_at<now()-interval '24 hours';
 select q.contact_id,q.restaurant_id,c.name,c.email,r.name as restaurant_name
 into job from propina_private.turnia_marketing_confirmation_queue q
 join propina_private.turnia_marketing_contacts c on c.id=q.contact_id and c.restaurant_id=q.restaurant_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=q.restaurant_id
 join public.propina_restaurants r on r.id=q.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=q.restaurant_id
 where q.status='queued' and c.status='pending' and c.mail_suppressed_at is null and c.consent_version=s.consent_version
 and s.enabled and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 order by q.created_at,q.contact_id limit 1 for update of q skip locked;
 if not found then return null; end if;
 update propina_private.turnia_marketing_confirmation_queue set status='processing',attempt_id=aid,attempted_at=now() where contact_id=job.contact_id;
 return to_jsonb(job)||jsonb_build_object('attempt_id',aid);
end;
$fn$;

create function turnia_marketing_public.prepare_confirmation(cid uuid,aid uuid,confirm_hash text,unsubscribe_hash text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare rid uuid;
begin
 if confirm_hash is null or unsubscribe_hash is null or confirm_hash !~ '^[0-9a-f]{64}$' or unsubscribe_hash !~ '^[0-9a-f]{64}$' or confirm_hash=unsubscribe_hash then return false; end if;
 select q.restaurant_id into rid from propina_private.turnia_marketing_confirmation_queue q
 join propina_private.turnia_marketing_contacts c on c.id=q.contact_id and c.restaurant_id=q.restaurant_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=q.restaurant_id
 join public.propina_restaurants r on r.id=q.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=q.restaurant_id
 where q.contact_id=cid and q.attempt_id=aid and q.status='processing'
 and q.attempted_at>now()-interval '10 minutes' and c.status='pending' and c.mail_suppressed_at is null
 and s.enabled and s.consent_version=c.consent_version and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id) for update of q;
 if not found then return false; end if;
 if exists(select 1 from propina_private.turnia_marketing_tokens where contact_id=cid) then return false; end if;
 insert into propina_private.turnia_marketing_tokens(token_hash,restaurant_id,contact_id,purpose,expires_at)
 values(confirm_hash,rid,cid,'confirm',now()+interval '48 hours'),(unsubscribe_hash,rid,cid,'unsubscribe','infinity'::timestamptz);
 return true;
end;
$fn$;

create function turnia_marketing_public.finish_confirmation(cid uuid,aid uuid,outcome text,remote_id text,reason text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare n integer;
begin
 if outcome is null or outcome not in ('accepted','failed','uncertain','skipped') or
 (outcome='accepted' and (remote_id is null or length(remote_id) not between 1 and 200)) or length(coalesce(reason,''))>100 then return false; end if;
 update propina_private.turnia_marketing_confirmation_queue set status=outcome,finished_at=now(),provider_id=case when outcome='accepted' then remote_id else null end,error_code=reason
 where contact_id=cid and attempt_id=aid and status='processing';
 get diagnostics n=row_count;return n=1;
end;
$fn$;

create function turnia_marketing_public.consume_token(hash text,action text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare tok record; person record;
begin
 if hash is null or hash !~ '^[0-9a-f]{64}$' or action is null or action not in ('confirm','unsubscribe') then return false; end if;
 -- Lock the contact before token to serialize confirmations and opt-outs.
 select t.contact_id,t.restaurant_id into tok from propina_private.turnia_marketing_tokens t where t.token_hash=hash and t.purpose=action and t.expires_at>now();
 if not found then return false; end if;
 select * into person from propina_private.turnia_marketing_contacts c where c.id=tok.contact_id and c.restaurant_id=tok.restaurant_id for update;
 if not found then return false; end if;
 select * into tok from propina_private.turnia_marketing_tokens t where t.token_hash=hash and t.purpose=action and t.expires_at>now() for update;
 if not found then return false; end if;
 if action='unsubscribe' then
  if person.status='unsubscribed' then return true; end if;
  update propina_private.turnia_marketing_contacts set status='unsubscribed',unsubscribed_at=now() where id=person.id;
  insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
  values(person.restaurant_id,person.id,'unsubscribed',person.consent_version);
 else
  if person.status='subscribed' and tok.used_at is not null then return true; end if;
  if person.status<>'pending' or tok.used_at is not null or not exists(
   select 1 from propina_private.turnia_marketing_settings s join public.propina_restaurants r on r.id=s.restaurant_id
   join propina_private.turnia_menus m on m.restaurant_id=s.restaurant_id
   where s.restaurant_id=person.restaurant_id and s.enabled and s.consent_version=person.consent_version and r.active and r.archived_at is null and m.published is not null
   and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
  ) then return false; end if;
  update propina_private.turnia_marketing_contacts set status='subscribed',confirmed_at=now() where id=person.id;
  insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
  values(person.restaurant_id,person.id,'confirmed',person.consent_version);
 end if;
 update propina_private.turnia_marketing_tokens set used_at=now() where token_hash=hash;
 return true;
end;
$fn$;

-- Service-only invoker wrappers; anonymous callers never touch the token table.
revoke all on function turnia_marketing_public.claim_confirmation(),turnia_marketing_public.prepare_confirmation(uuid,uuid,text,text),turnia_marketing_public.finish_confirmation(uuid,uuid,text,text,text),turnia_marketing_public.consume_token(text,text) from public,anon,authenticated;
grant execute on function turnia_marketing_public.claim_confirmation(),turnia_marketing_public.prepare_confirmation(uuid,uuid,text,text),turnia_marketing_public.finish_confirmation(uuid,uuid,text,text,text),turnia_marketing_public.consume_token(text,text) to service_role;
create function public.turnia_confirmation_claim() returns jsonb language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.claim_confirmation() $fn$;
create function public.turnia_confirmation_prepare(p_contact uuid,p_attempt uuid,p_confirm_hash text,p_unsubscribe_hash text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.prepare_confirmation(p_contact,p_attempt,p_confirm_hash,p_unsubscribe_hash) $fn$;
create function public.turnia_confirmation_finish(p_contact uuid,p_attempt uuid,p_outcome text,p_provider_id text,p_reason text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.finish_confirmation(p_contact,p_attempt,p_outcome,p_provider_id,p_reason) $fn$;
create function public.turnia_marketing_consume(p_hash text,p_action text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.consume_token(p_hash,p_action) $fn$;
revoke all on function public.turnia_confirmation_claim(),public.turnia_confirmation_prepare(uuid,uuid,text,text),public.turnia_confirmation_finish(uuid,uuid,text,text,text),public.turnia_marketing_consume(text,text) from public,anon,authenticated;
grant execute on function public.turnia_confirmation_claim(),public.turnia_confirmation_prepare(uuid,uuid,text,text),public.turnia_confirmation_finish(uuid,uuid,text,text,text),public.turnia_marketing_consume(text,text) to service_role;

create function propina_private.turnia_confirmation_summary(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 return (select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_marketing_confirmation_queue where restaurant_id=rid group by status) totals);
end;
$fn$;
revoke all on function propina_private.turnia_confirmation_summary(uuid) from public,anon;
grant execute on function propina_private.turnia_confirmation_summary(uuid) to authenticated;
create function public.turnia_confirmation_summary(p_restaurant uuid) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_confirmation_summary(p_restaurant) $fn$;
revoke all on function public.turnia_confirmation_summary(uuid) from public,anon;
grant execute on function public.turnia_confirmation_summary(uuid) to authenticated;

-- Phase 6: individual, single-use coupons. Separate operational gate, off by default.
alter table propina_private.turnia_marketing_settings add column coupons_enabled boolean not null default false;
create table propina_private.turnia_marketing_coupons (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 contact_id uuid not null,
 offer_key text not null check(char_length(offer_key) between 1 and 100),
 title text not null check(char_length(btrim(title)) between 1 and 100),
 terms text not null check(char_length(btrim(terms)) between 1 and 500),
 code_hash text not null unique check(code_hash ~ '^[0-9a-f]{64}$'),
 discount integer not null check(discount between 1 and 100),
 issued_at timestamptz not null default now(),
 expires_at timestamptz not null,
 issued_by uuid not null references auth.users(id),
 redeemed_at timestamptz,
 redeemed_by uuid references auth.users(id),
 eligible_subtotal integer,
 discount_amount integer,
 revoked_at timestamptz,
 revoked_by uuid references auth.users(id),
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete restrict,
 unique(restaurant_id,contact_id,offer_key),
 check(expires_at>issued_at),
 check((redeemed_at is null and redeemed_by is null and eligible_subtotal is null and discount_amount is null)
 or (redeemed_at is not null and redeemed_by is not null and eligible_subtotal between 1 and 100000000 and discount_amount between 0 and eligible_subtotal and revoked_at is null)),
 check((revoked_at is null)=(revoked_by is null))
);
create index turnia_coupons_restaurant on propina_private.turnia_marketing_coupons(restaurant_id,issued_at desc);
alter table propina_private.turnia_marketing_coupons enable row level security;
revoke all on propina_private.turnia_marketing_coupons from public,anon,authenticated;

create function propina_private.turnia_coupon_list(rid uuid,page integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if page is null or page not between 0 and 10000 then raise exception 'Página inválida.'; end if;
 return jsonb_build_object('enabled',coalesce((select coupons_enabled from propina_private.turnia_marketing_settings where restaurant_id=rid),false),
 'total',(select count(*) from propina_private.turnia_marketing_coupons where restaurant_id=rid),
 'counts',(select jsonb_build_object('issued',count(*),'redeemed',count(*) filter(where redeemed_at is not null),'expired',count(*) filter(where redeemed_at is null and revoked_at is null and expires_at<=now()),'revoked',count(*) filter(where revoked_at is not null),'discount_clp',coalesce(sum(discount_amount),0)) from propina_private.turnia_marketing_coupons where restaurant_id=rid),
 'coupons',(select coalesce(jsonb_agg(to_jsonb(c) order by issued_at desc,id),'[]'::jsonb) from (select id,title,discount,issued_at,expires_at,redeemed_at,discount_amount,revoked_at from propina_private.turnia_marketing_coupons where restaurant_id=rid order by issued_at desc,id limit 50 offset page*50) c));
end;
$fn$;

create function propina_private.turnia_coupon_issue(rid uuid,cid uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare title text:=btrim(doc->>'title'); terms text:=btrim(doc->>'terms'); offer text:=lower(btrim(doc->>'offer_key')); pct integer:=(doc->>'discount')::integer; days integer:=(doc->>'valid_days')::integer;
 raw text:=replace(gen_random_uuid()::text,'-',''); expires timestamptz; new_id uuid;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if not exists(select 1 from propina_private.turnia_marketing_settings where restaurant_id=rid and enabled and coupons_enabled) then raise exception 'Emisión no habilitada.'; end if;
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>5000 or title is null or length(title) not between 1 and 100 or terms is null or length(terms) not between 1 and 500 or offer is null or length(offer) not between 1 and 100 or pct is null or pct not between 1 and 100 or days is null or days not between 1 and 90 then raise exception 'Datos del cupón inválidos.'; end if;
 if not exists(select 1 from propina_private.turnia_marketing_contacts where restaurant_id=rid and id=cid and status='subscribed') then raise exception 'Cliente no disponible.'; end if;
 expires:=now()+days*interval '1 day';
 insert into propina_private.turnia_marketing_coupons(restaurant_id,contact_id,offer_key,title,terms,code_hash,discount,expires_at,issued_by)
 values(rid,cid,offer,title,terms,encode(sha256(convert_to(raw,'UTF8')),'hex'),pct,expires,auth.uid())
 on conflict(restaurant_id,contact_id,offer_key) do nothing returning id into new_id;
 if new_id is null then raise exception 'Ya existe un cupón para este cliente y promoción.'; end if;
 return jsonb_build_object('id',new_id,'code',raw,'expires_at',expires);
end;
$fn$;

-- Code is a bearer credential; never reveal client email/name to redemption personnel.
-- For now only existing restaurant editors can inspect or redeem; a separate
-- staff redemption permission must be implemented and audited before delegating.
create function propina_private.turnia_coupon_validate(rid uuid,raw text)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare c record; normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g'));
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' then return jsonb_build_object('status','invalid'); end if;
 select title,terms,discount,expires_at,redeemed_at,revoked_at into c from propina_private.turnia_marketing_coupons where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex');
 if not found then return jsonb_build_object('status','invalid'); end if;
 return jsonb_build_object('status',case when c.redeemed_at is not null then 'redeemed' when c.revoked_at is not null then 'revoked' when c.expires_at<=now() then 'expired' else 'valid' end,'title',c.title,'terms',c.terms,'discount',c.discount,'expires_at',c.expires_at);
end;
$fn$;

create function propina_private.turnia_coupon_redeem(rid uuid,raw text,subtotal integer)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g')); result record;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' or subtotal is null or subtotal not between 1 and 100000000 then return jsonb_build_object('status','invalid'); end if;
 -- Atomic conditional UPDATE: only one concurrent attempt can redeem.
 update propina_private.turnia_marketing_coupons set redeemed_at=now(),redeemed_by=auth.uid(),eligible_subtotal=subtotal,discount_amount=round(subtotal::numeric*discount/100)::integer
 where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex') and redeemed_at is null and revoked_at is null and expires_at>now()
 returning id,discount_amount,redeemed_at into result;
 if not found then return jsonb_build_object('status','unavailable'); end if;
 return jsonb_build_object('status','redeemed','id',result.id,'discount_amount',result.discount_amount,'redeemed_at',result.redeemed_at);
end;
$fn$;
create function propina_private.turnia_coupon_revoke(rid uuid,cid uuid)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare n integer;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 update propina_private.turnia_marketing_coupons set revoked_at=now(),revoked_by=auth.uid() where restaurant_id=rid and id=cid and redeemed_at is null and revoked_at is null;
 get diagnostics n=row_count;return n=1;
end;
$fn$;

revoke all on function propina_private.turnia_coupon_list(uuid,integer),propina_private.turnia_coupon_issue(uuid,uuid,jsonb),propina_private.turnia_coupon_validate(uuid,text),propina_private.turnia_coupon_redeem(uuid,text,integer),propina_private.turnia_coupon_revoke(uuid,uuid) from public,anon;
grant execute on function propina_private.turnia_coupon_list(uuid,integer),propina_private.turnia_coupon_issue(uuid,uuid,jsonb),propina_private.turnia_coupon_validate(uuid,text),propina_private.turnia_coupon_redeem(uuid,text,integer),propina_private.turnia_coupon_revoke(uuid,uuid) to authenticated;
create function public.turnia_coupon_list(p_restaurant uuid,p_page integer) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_list(p_restaurant,p_page) $fn$;
create function public.turnia_coupon_issue(p_restaurant uuid,p_contact uuid,p_document jsonb) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_issue(p_restaurant,p_contact,p_document) $fn$;
create function public.turnia_coupon_validate(p_restaurant uuid,p_code text) returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_validate(p_restaurant,p_code) $fn$;
create function public.turnia_coupon_redeem(p_restaurant uuid,p_code text,p_subtotal integer) returns jsonb language sql security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_redeem(p_restaurant,p_code,p_subtotal) $fn$;
create function public.turnia_coupon_revoke(p_restaurant uuid,p_id uuid) returns boolean language sql security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_revoke(p_restaurant,p_id) $fn$;
revoke all on function public.turnia_coupon_list(uuid,integer),public.turnia_coupon_issue(uuid,uuid,jsonb),public.turnia_coupon_validate(uuid,text),public.turnia_coupon_redeem(uuid,text,integer),public.turnia_coupon_revoke(uuid,uuid) from public,anon;
grant execute on function public.turnia_coupon_list(uuid,integer),public.turnia_coupon_issue(uuid,uuid,jsonb),public.turnia_coupon_validate(uuid,text),public.turnia_coupon_redeem(uuid,text,integer),public.turnia_coupon_revoke(uuid,uuid) to authenticated;

-- Phase 7: aggregate analytics only, no personal data or tracking pixels.
create index turnia_marketing_contacts_created on propina_private.turnia_marketing_contacts(restaurant_id,created_at);
create index turnia_marketing_events_date on propina_private.turnia_marketing_consent_events(restaurant_id,occurred_at);
create index turnia_marketing_coupon_redeemed on propina_private.turnia_marketing_coupons(restaurant_id,redeemed_at) where redeemed_at is not null;
create function propina_private.turnia_marketing_stats(rid uuid,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare today date:=(now() at time zone 'America/Santiago')::date; first_day date; start_at timestamptz; end_at timestamptz; result jsonb;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if days is null or days not in (7,30,90) then raise exception 'Periodo inválido.'; end if;
 first_day:=today-days+1;
 start_at:=first_day::timestamp at time zone 'America/Santiago';
 end_at:=(today+1)::timestamp at time zone 'America/Santiago';
 with registrations as (
  select (created_at at time zone 'America/Santiago')::date d,count(*) n,count(*) filter(where confirmed_at is not null) confirmed
  from propina_private.turnia_marketing_contacts where restaurant_id=rid and created_at>=start_at and created_at<end_at group by 1
 ), events as (
  select (occurred_at at time zone 'America/Santiago')::date d,count(*) filter(where event_type='confirmed') confirmed,count(*) filter(where event_type='unsubscribed') optouts
  from propina_private.turnia_marketing_consent_events where restaurant_id=rid and occurred_at>=start_at and occurred_at<end_at group by 1
 ), issued as (
  select (issued_at at time zone 'America/Santiago')::date d,count(*) n,count(*) filter(where redeemed_at is not null) redeemed_cohort
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and issued_at>=start_at and issued_at<end_at group by 1
 ), redeemed as (
  select (redeemed_at at time zone 'America/Santiago')::date d,count(*) n,sum(eligible_subtotal) gross,sum(discount_amount) discount
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and redeemed_at>=start_at and redeemed_at<end_at group by 1
 ), daily as (
  select first_day+i d,coalesce(r.n,0) registrations,coalesce(r.confirmed,0) confirmed_cohort,coalesce(e.confirmed,0) confirmations,coalesce(e.optouts,0) optouts,coalesce(j.n,0) issued,coalesce(j.redeemed_cohort,0) redeemed_cohort,coalesce(k.n,0) redeemed,coalesce(k.gross,0) gross_clp,coalesce(k.discount,0) discount_clp
  from generate_series(0,days-1) i left join registrations r on r.d=first_day+i left join events e on e.d=first_day+i left join issued j on j.d=first_day+i left join redeemed k on k.d=first_day+i
 ), offers as (
  select offer_key,min(title) title,count(*) filter(where issued_at>=start_at and issued_at<end_at) issued,
  count(*) filter(where redeemed_at>=start_at and redeemed_at<end_at) redeemed,
  coalesce(sum(eligible_subtotal) filter(where redeemed_at>=start_at and redeemed_at<end_at),0) gross_clp,
  coalesce(sum(discount_amount) filter(where redeemed_at>=start_at and redeemed_at<end_at),0) discount_clp
  from propina_private.turnia_marketing_coupons where restaurant_id=rid and ((issued_at>=start_at and issued_at<end_at) or (redeemed_at>=start_at and redeemed_at<end_at)) group by offer_key order by redeemed desc,issued desc,offer_key limit 20
 )
 select jsonb_build_object('days',days,'from',first_day,'to',today,'timezone','America/Santiago',
 'current_subscribers',(select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and status='subscribed'),
 'totals',(select jsonb_build_object('registrations',sum(registrations),'confirmed_cohort',sum(confirmed_cohort),'confirmations',sum(confirmations),'optouts',sum(optouts),'issued',sum(issued),'redeemed_cohort',sum(redeemed_cohort),'redeemed',sum(redeemed),'gross_clp',sum(gross_clp),'discount_clp',sum(discount_clp)) from daily),
 'confirmation_attempts',(select coalesce(jsonb_object_agg(status,n),'{}'::jsonb) from (select status,count(*) n from propina_private.turnia_marketing_confirmation_queue where restaurant_id=rid and attempted_at>=start_at and attempted_at<end_at group by status) q),
 'daily',(select jsonb_agg(to_jsonb(d) order by d.d) from daily d),
 'offers',(select coalesce(jsonb_agg(to_jsonb(o) order by o.redeemed desc,o.issued desc,o.offer_key),'[]'::jsonb) from offers o),
 'promotional_delivery_available',false) into result;
 return result;
end;
$fn$;
revoke all on function propina_private.turnia_marketing_stats(uuid,integer) from public,anon;
grant execute on function propina_private.turnia_marketing_stats(uuid,integer) to authenticated;
create function public.turnia_marketing_stats(p_restaurant uuid,p_days integer)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_marketing_stats(p_restaurant,p_days) $fn$;
revoke all on function public.turnia_marketing_stats(uuid,integer) from public,anon;
grant execute on function public.turnia_marketing_stats(uuid,integer) to authenticated;

-- Phase 8: promotional outbox, never enabled by a guest or restaurant UI.
-- Only independently reviewed source revisions may enter the outbox.
alter table propina_private.turnia_marketing_settings add column promotions_enabled boolean not null default false;
alter table propina_private.turnia_marketing_settings add column promotions_start_at timestamptz;
alter table propina_private.turnia_marketing_settings add constraint marketing_promotion_gate check(not promotions_enabled or promotions_start_at is not null);
create table propina_private.turnia_marketing_approvals (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 source text not null check(source in ('campaign','birthday','welcome','happy_hour','weekly')),
 source_id text not null,
 revision integer not null check(revision>0),
 approved_at timestamptz not null default now(),
 primary key(restaurant_id,source,source_id)
);
create table propina_private.turnia_marketing_outbox (
 id uuid primary key default gen_random_uuid(),
 restaurant_id uuid not null,
 contact_id uuid not null,
 source text not null check(source in ('campaign','birthday','welcome','happy_hour','weekly')),
 source_id text not null,
 source_revision integer not null,
 occurrence text not null,
 subject text not null,
 body text not null,
 accent text not null check(accent ~ '^#[a-fA-F0-9]{6}$'),
 cta text not null check(cta in ('none','menu')),
 due_at timestamptz not null,
 expires_at timestamptz not null,
 status text not null default 'queued' check(status in ('queued','processing','accepted','failed','uncertain','skipped')),
 attempt_id uuid,
 attempted_at timestamptz,
 prepared_at timestamptz,
 finished_at timestamptz,
 provider_id text,
 error_code text,
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade,
 unique(restaurant_id,contact_id,source,source_id,occurrence),
 check(expires_at>due_at)
);
create index turnia_outbox_due on propina_private.turnia_marketing_outbox(restaurant_id,due_at) where status='queued';
create index turnia_outbox_contact_attempts on propina_private.turnia_marketing_outbox(restaurant_id,contact_id,attempted_at) where status in ('processing','accepted','uncertain');
alter table propina_private.turnia_marketing_approvals enable row level security;
alter table propina_private.turnia_marketing_outbox enable row level security;
revoke all on propina_private.turnia_marketing_approvals,propina_private.turnia_marketing_outbox from public,anon,authenticated;
-- A new unsubscribe token per promotional email; old links remain valid.
drop index propina_private.turnia_marketing_one_token_purpose;
create unique index turnia_marketing_one_confirmation on propina_private.turnia_marketing_tokens(contact_id) where purpose='confirm';

create function turnia_marketing_public.promo_plan(rid uuid)
returns integer language plpgsql security definer set search_path='' as $fn$
declare local_day date:=(now() at time zone 'America/Santiago')::date; started timestamptz; lead integer; n integer;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('promo-plan:'||rid::text,0));
 select s.promotions_start_at,s.birthday_lead_days into started,lead
 from propina_private.turnia_marketing_settings s join public.propina_restaurants r on r.id=s.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=r.id
 where r.id=rid and s.enabled and s.promotions_enabled and s.promotions_start_at<=now()
 and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
 if not found then return 0; end if;
 with people as (
 select c.* from propina_private.turnia_marketing_contacts c join propina_private.turnia_marketing_settings s on s.restaurant_id=c.restaurant_id
 where c.restaurant_id=rid and c.status='subscribed' and c.mail_suppressed_at is null and c.consent_version=s.consent_version and c.confirmed_at is not null
 ), candidates as (
 select c.id contact_id,'campaign'::text source,k.id::text source_id,k.revision,'once'::text occurrence,k.subject,k.body,k.accent,k.cta,k.planned_at due_at
 from propina_private.turnia_marketing_campaigns k join propina_private.turnia_marketing_approvals a on a.restaurant_id=k.restaurant_id and a.source='campaign' and a.source_id=k.id::text and a.revision=k.revision
 cross join people c
 where k.restaurant_id=rid and k.status='planned' and k.planned_at>=greatest(started,a.approved_at) and k.planned_at<=now()
 and k.planned_at>now()-interval '24 hours' and c.confirmed_at<=k.planned_at
 and (k.audience='all' or c.birthday_month=k.birthday_month)
 union all
 select c.id,k.kind,k.kind,k.revision,
 case when k.kind='welcome' then 'once' when k.kind='birthday' then extract(year from local_day+lead)::text else local_day::text end,
 k.subject,k.body,'#167566','menu',
 case when k.kind='welcome' then c.confirmed_at else (local_day+k.local_time) at time zone 'America/Santiago' end
 from propina_private.turnia_marketing_rules k join propina_private.turnia_marketing_approvals a on a.restaurant_id=k.restaurant_id and a.source=k.kind and a.source_id=k.kind and a.revision=k.revision
 cross join people c
 where k.restaurant_id=rid and k.enabled and (
 (k.kind='welcome' and c.confirmed_at>=greatest(started,a.approved_at) and c.confirmed_at>now()-interval '24 hours' and c.confirmed_at<=now())
 or (k.kind<>'welcome' and ((local_day+k.local_time) at time zone 'America/Santiago') between greatest(started,a.approved_at,c.confirmed_at) and now()
 and ((k.kind in ('happy_hour','weekly') and k.weekday=extract(isodow from local_day)) or
 (k.kind='birthday' and c.birthday_month=extract(month from local_day+lead) and (c.birthday_day=extract(day from local_day+lead) or (c.birthday_month=2 and c.birthday_day=29 and extract(day from local_day+lead)=28 and extract(month from local_day+lead+1)=3)))))
 )
 )
 insert into propina_private.turnia_marketing_outbox(restaurant_id,contact_id,source,source_id,source_revision,occurrence,subject,body,accent,cta,due_at,expires_at)
 select rid,c.contact_id,c.source,c.source_id,c.revision,c.occurrence,c.subject,c.body,c.accent,c.cta,c.due_at,c.due_at+interval '24 hours'
 from candidates c where not exists(select 1 from propina_private.turnia_marketing_outbox o where o.restaurant_id=rid and o.contact_id=c.contact_id and o.source=c.source and o.source_id=c.source_id and o.occurrence=c.occurrence)
 order by c.due_at,c.source,c.source_id,c.contact_id limit 500
 on conflict do nothing;
 get diagnostics n=row_count;return n;
end;
$fn$;

-- All sending requires fresh consent, active tenant, current source revision and approval.
create function turnia_marketing_public.promo_eligible(job uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_marketing_outbox o
 join propina_private.turnia_marketing_contacts c on c.restaurant_id=o.restaurant_id and c.id=o.contact_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=o.restaurant_id
 join public.propina_restaurants r on r.id=o.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=o.restaurant_id
 join propina_private.turnia_marketing_approvals a on a.restaurant_id=o.restaurant_id and a.source=o.source and a.source_id=o.source_id and a.revision=o.source_revision
 where o.id=job and o.expires_at>now() and o.due_at<=now() and o.due_at>=greatest(s.promotions_start_at,a.approved_at)
 and s.enabled and s.promotions_enabled and c.status='subscribed' and c.mail_suppressed_at is null and c.consent_version=s.consent_version
 and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and ((o.source='campaign' and exists(select 1 from propina_private.turnia_marketing_campaigns k where k.restaurant_id=o.restaurant_id and k.id::text=o.source_id and k.revision=o.source_revision and k.status='planned'))
 or (o.source<>'campaign' and exists(select 1 from propina_private.turnia_marketing_rules k where k.restaurant_id=o.restaurant_id and k.kind=o.source and k.revision=o.source_revision and k.enabled))));
$fn$;

create function turnia_marketing_public.promo_claim(rid uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare job record; aid uuid:=gen_random_uuid();
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('promo-claim:'||rid::text,0));
 update propina_private.turnia_marketing_outbox set status='uncertain',finished_at=now(),error_code='worker_timeout' where restaurant_id=rid and status='processing' and attempted_at<now()-interval '10 minutes';
 update propina_private.turnia_marketing_outbox set status='skipped',finished_at=now(),error_code='expired' where restaurant_id=rid and status='queued' and expires_at<=now();
 select o.*,c.email,c.name,r.name restaurant_name,m.public_code into job
 from propina_private.turnia_marketing_outbox o join propina_private.turnia_marketing_contacts c on c.id=o.contact_id and c.restaurant_id=o.restaurant_id
 join public.propina_restaurants r on r.id=o.restaurant_id join propina_private.turnia_menus m on m.restaurant_id=o.restaurant_id
 where o.restaurant_id=rid and o.status='queued' and o.due_at<=now()
 order by o.due_at,o.id limit 1 for update of o skip locked;
 if not found then return null; end if;
 if not turnia_marketing_public.promo_eligible(job.id) or exists(select 1 from propina_private.turnia_marketing_outbox x where x.restaurant_id=rid and x.contact_id=job.contact_id and x.status in ('processing','accepted','uncertain') and x.attempted_at>now()-interval '24 hours')
 or (select count(*) from propina_private.turnia_marketing_outbox x where x.restaurant_id=rid and x.contact_id=job.contact_id and x.status in ('processing','accepted','uncertain') and x.attempted_at>now()-interval '7 days')>=3 then
 update propina_private.turnia_marketing_outbox set status='skipped',finished_at=now(),error_code='ineligible_or_frequency' where id=job.id;
 return jsonb_build_object('skipped',true);
 end if;
 update propina_private.turnia_marketing_outbox set status='processing',attempt_id=aid,attempted_at=now() where id=job.id;
 return jsonb_build_object('id',job.id,'attempt_id',aid,'email',job.email,'name',job.name,'restaurant_name',job.restaurant_name,'public_code',job.public_code,'subject',job.subject,'body',job.body,'accent',job.accent,'cta',job.cta);
end;
$fn$;

create function turnia_marketing_public.promo_prepare(job uuid,aid uuid,token_hash text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare row_data record;
begin
 if token_hash is null or token_hash !~ '^[0-9a-f]{64}$' then return false; end if;
 select o.restaurant_id,o.contact_id into row_data from propina_private.turnia_marketing_outbox o where o.id=job and o.attempt_id=aid and o.status='processing' and o.prepared_at is null and o.attempted_at>now()-interval '10 minutes' for update;
 if not found or not turnia_marketing_public.promo_eligible(job) then return false; end if;
 insert into propina_private.turnia_marketing_tokens(token_hash,restaurant_id,contact_id,purpose,expires_at) values(token_hash,row_data.restaurant_id,row_data.contact_id,'unsubscribe','infinity'::timestamptz);
 update propina_private.turnia_marketing_outbox set prepared_at=now() where id=job;
 return true;
end;
$fn$;
create function turnia_marketing_public.promo_finish(job uuid,aid uuid,outcome text,remote_id text,reason text)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare n integer;
begin
 if outcome is null or outcome not in ('accepted','failed','uncertain','skipped') or (outcome='accepted' and (remote_id is null or length(remote_id) not between 1 and 200)) or length(coalesce(reason,''))>100 then return false; end if;
 update propina_private.turnia_marketing_outbox set status=outcome,finished_at=now(),provider_id=case when outcome='accepted' then remote_id else null end,error_code=reason where id=job and attempt_id=aid and status='processing';
 get diagnostics n=row_count;return n=1;
end;
$fn$;
revoke all on function turnia_marketing_public.promo_plan(uuid),turnia_marketing_public.promo_eligible(uuid),turnia_marketing_public.promo_claim(uuid),turnia_marketing_public.promo_prepare(uuid,uuid,text),turnia_marketing_public.promo_finish(uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function turnia_marketing_public.promo_plan(uuid),turnia_marketing_public.promo_claim(uuid),turnia_marketing_public.promo_prepare(uuid,uuid,text),turnia_marketing_public.promo_finish(uuid,uuid,text,text,text) to service_role;
create function public.turnia_promo_plan(p_restaurant uuid) returns integer language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.promo_plan(p_restaurant) $fn$;
create function public.turnia_promo_claim(p_restaurant uuid) returns jsonb language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.promo_claim(p_restaurant) $fn$;
create function public.turnia_promo_prepare(p_job uuid,p_attempt uuid,p_hash text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.promo_prepare(p_job,p_attempt,p_hash) $fn$;
create function public.turnia_promo_finish(p_job uuid,p_attempt uuid,p_outcome text,p_provider_id text,p_reason text) returns boolean language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.promo_finish(p_job,p_attempt,p_outcome,p_provider_id,p_reason) $fn$;
revoke all on function public.turnia_promo_plan(uuid),public.turnia_promo_claim(uuid),public.turnia_promo_prepare(uuid,uuid,text),public.turnia_promo_finish(uuid,uuid,text,text,text) from public,anon,authenticated;
grant execute on function public.turnia_promo_plan(uuid),public.turnia_promo_claim(uuid),public.turnia_promo_prepare(uuid,uuid,text),public.turnia_promo_finish(uuid,uuid,text,text,text) to service_role;

-- Phase 9: signed provider receipts, deduplication and suppression. No tracking pixels.
create index turnia_promo_provider_id on propina_private.turnia_marketing_outbox(provider_id) where provider_id is not null;
create index turnia_confirm_provider_id on propina_private.turnia_marketing_confirmation_queue(provider_id) where provider_id is not null;
create table propina_private.turnia_marketing_delivery_events (
 event_id text primary key check(length(event_id) between 1 and 200),
 provider_id text not null check(length(provider_id) between 1 and 200),
 kind text not null check(kind in ('delivered','delivery_delayed','bounced','complained','failed','suppressed')),
 occurred_at timestamptz not null,
 recorded_at timestamptz not null default now(),
 restaurant_id uuid not null references public.propina_restaurants(id) on delete restrict,
 contact_id uuid not null,
 promo_id uuid references propina_private.turnia_marketing_outbox(id) on delete cascade,
 foreign key(restaurant_id,contact_id) references propina_private.turnia_marketing_contacts(restaurant_id,id) on delete cascade
);
create index turnia_delivery_promo on propina_private.turnia_marketing_delivery_events(promo_id,kind);
alter table propina_private.turnia_marketing_delivery_events enable row level security;
revoke all on propina_private.turnia_marketing_delivery_events from public,anon,authenticated;

create function turnia_marketing_public.record_delivery(eid text,pid text,k text,occurred timestamptz)
returns text language plpgsql security definer set search_path='' as $fn$
declare match record; matches integer; n integer;
begin
 if eid is null or length(eid) not between 1 and 200 or pid is null or length(pid) not between 1 and 200 or k is null or k not in ('delivered','delivery_delayed','bounced','complained','failed','suppressed') or occurred is null or occurred>now()+interval '10 minutes' then return 'invalid'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('delivery:'||pid,0));
 if exists(select 1 from propina_private.turnia_marketing_delivery_events where event_id=eid) then return 'duplicate'; end if;
 select count(*) into matches from (
 select id from propina_private.turnia_marketing_outbox where provider_id=pid
 union all select contact_id from propina_private.turnia_marketing_confirmation_queue where provider_id=pid
 ) q;
 if matches<>1 then return 'unmatched'; end if;
 select o.restaurant_id,o.contact_id,o.id promo_id into match from propina_private.turnia_marketing_outbox o where o.provider_id=pid;
 if not found then select q.restaurant_id,q.contact_id,null::uuid promo_id into match from propina_private.turnia_marketing_confirmation_queue q where q.provider_id=pid; end if;
 insert into propina_private.turnia_marketing_delivery_events(event_id,provider_id,kind,occurred_at,restaurant_id,contact_id,promo_id)
 values(eid,pid,k,occurred,match.restaurant_id,match.contact_id,match.promo_id) on conflict do nothing;
 get diagnostics n=row_count;
 if n=0 then return 'duplicate'; end if;
 -- Suppression is separate from a voluntary unsubscribe; do not invent consent events.
 if k in ('bounced','complained','suppressed') then
 update propina_private.turnia_marketing_contacts set mail_suppressed_at=coalesce(mail_suppressed_at,now()) where restaurant_id=match.restaurant_id and id=match.contact_id;
 end if;
 return 'recorded';
end;
$fn$;
revoke all on function turnia_marketing_public.record_delivery(text,text,text,timestamptz) from public,anon,authenticated;
grant execute on function turnia_marketing_public.record_delivery(text,text,text,timestamptz) to service_role;
create function public.turnia_delivery_record(p_event_id text,p_provider_id text,p_kind text,p_occurred_at timestamptz)
returns text language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.record_delivery(p_event_id,p_provider_id,p_kind,p_occurred_at) $fn$;
revoke all on function public.turnia_delivery_record(text,text,text,timestamptz) from public,anon,authenticated;
grant execute on function public.turnia_delivery_record(text,text,text,timestamptz) to service_role;

create function propina_private.turnia_delivery_stats(rid uuid,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare local_day date:=(now() at time zone 'America/Santiago')::date; start_at timestamptz; end_at timestamptz;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if days is null or days not in (7,30,90) then raise exception 'Periodo inválido.'; end if;
 start_at:=(local_day-days+1)::timestamp at time zone 'America/Santiago';end_at:=(local_day+1)::timestamp at time zone 'America/Santiago';
 return (with messages as (
 select o.id,o.source,o.source_id,o.source_revision,o.subject,o.status,
 exists(select 1 from propina_private.turnia_marketing_delivery_events e where e.promo_id=o.id and e.kind='delivered') delivered,
 exists(select 1 from propina_private.turnia_marketing_delivery_events e where e.promo_id=o.id and e.kind='bounced') bounced,
 exists(select 1 from propina_private.turnia_marketing_delivery_events e where e.promo_id=o.id and e.kind='complained') complained,
 exists(select 1 from propina_private.turnia_marketing_delivery_events e where e.promo_id=o.id and e.kind in ('failed','suppressed')) rejected
 from propina_private.turnia_marketing_outbox o where o.restaurant_id=rid and o.due_at>=start_at and o.due_at<end_at
 ), groups as (
 select source,source_id,source_revision,min(subject) subject,count(*) queued_total,count(*) filter(where status='accepted') accepted,
 count(*) filter(where delivered) delivered,count(*) filter(where bounced) bounced,count(*) filter(where complained) complained,
 count(*) filter(where rejected or status='failed') failed,count(*) filter(where status='uncertain') uncertain,count(*) filter(where status='skipped') skipped
 from messages group by source,source_id,source_revision order by count(*) desc,source,source_id,source_revision limit 50
 )
 select jsonb_build_object('messages',(select count(*) from messages),'accepted',(select count(*) from messages where status='accepted'),
 'delivered',(select count(*) from messages where delivered),'bounced',(select count(*) from messages where bounced),'complained',(select count(*) from messages where complained),
 'suppressed_contacts',(select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and mail_suppressed_at is not null),
 'groups',coalesce((select jsonb_agg(to_jsonb(g) order by queued_total desc,source,source_id,source_revision) from groups g),'[]'::jsonb),
 'attribution_available',false));
end;
$fn$;
revoke all on function propina_private.turnia_delivery_stats(uuid,integer) from public,anon;
grant execute on function propina_private.turnia_delivery_stats(uuid,integer) to authenticated;
create function public.turnia_delivery_stats(p_restaurant uuid,p_days integer)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_delivery_stats(p_restaurant,p_days) $fn$;
revoke all on function public.turnia_delivery_stats(uuid,integer) from public,anon;
grant execute on function public.turnia_delivery_stats(uuid,integer) to authenticated;

-- Phase 10: coupon issuance is tied to an independently approved promotion.
-- All switches remain off until the staging audit.
alter table propina_private.turnia_marketing_settings add column automatic_coupons_enabled boolean not null default false;
alter table propina_private.turnia_marketing_approvals
 add column coupon_discount integer check(coupon_discount between 1 and 100),
 add column coupon_valid_days integer check(coupon_valid_days between 1 and 90),
 add column coupon_terms text check(char_length(btrim(coupon_terms)) between 1 and 500),
 add constraint turnia_approval_coupon_complete check(
 (coupon_discount is null and coupon_valid_days is null and coupon_terms is null) or
 (coupon_discount is not null and coupon_valid_days is not null and coupon_terms is not null));
alter table propina_private.turnia_marketing_outbox add constraint turnia_outbox_coupon_identity unique(restaurant_id,contact_id,id);
alter table propina_private.turnia_marketing_coupons
 alter column issued_by drop not null,
 add column promo_id uuid unique,
 add constraint turnia_coupon_origin check((promo_id is null and issued_by is not null) or (promo_id is not null and issued_by is null)),
 add constraint turnia_coupon_promo_tenant foreign key(restaurant_id,contact_id,promo_id)
 references propina_private.turnia_marketing_outbox(restaurant_id,contact_id,id) on delete restrict;
-- Old manual issuance never enters the reserved namespace for automatic offers.
alter table propina_private.turnia_marketing_coupons add constraint turnia_coupon_namespace check((promo_id is null and offer_key not like 'auto:%') or (promo_id is not null and offer_key like 'auto:%'));

create function turnia_marketing_public.promo_prepare_with_coupon(job uuid,aid uuid,token_hash text)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare o record; a record; s record; expected_pct integer; raw text; expiration timestamptz; coupon_id uuid;
begin
 select * into o from propina_private.turnia_marketing_outbox where id=job and attempt_id=aid and status='processing' and prepared_at is null for update;
 if not found or not turnia_marketing_public.promo_eligible(job) then return null; end if;
 select * into a from propina_private.turnia_marketing_approvals where restaurant_id=o.restaurant_id and source=o.source and source_id=o.source_id and revision=o.source_revision;
 if not found then return null; end if;
 select * into s from propina_private.turnia_marketing_settings where restaurant_id=o.restaurant_id;
 if o.source='birthday' then expected_pct:=s.birthday_discount_percent;
 elsif o.source='campaign' then
 select discount into expected_pct from propina_private.turnia_marketing_campaigns where restaurant_id=o.restaurant_id and id::text=o.source_id and revision=o.source_revision;
 if not found then return null; end if;
 end if;
 -- A structured discount cannot be silently omitted or changed after approval.
 if expected_pct is not null and a.coupon_discount is distinct from expected_pct then return null; end if;
 if o.source='campaign' and expected_pct is null and a.coupon_discount is not null then return null; end if;
 if a.coupon_discount is not null and (not s.coupons_enabled or not s.automatic_coupons_enabled) then return null; end if;
 if not turnia_marketing_public.promo_prepare(job,aid,token_hash) then return null; end if;
 if a.coupon_discount is null then return jsonb_build_object('ok',true,'coupon',null); end if;
 raw:=replace(gen_random_uuid()::text,'-','');
 expiration:=now()+a.coupon_valid_days*interval '1 day';
 insert into propina_private.turnia_marketing_coupons(restaurant_id,contact_id,offer_key,title,terms,code_hash,discount,expires_at,issued_by,promo_id)
 values(o.restaurant_id,o.contact_id,'auto:'||o.source||':'||o.source_id||':'||o.occurrence,left(o.subject,100),a.coupon_terms,encode(sha256(convert_to(raw,'UTF8')),'hex'),a.coupon_discount,expiration,null,o.id)
 returning id into coupon_id;
 return jsonb_build_object('ok',true,'coupon',jsonb_build_object('id',coupon_id,'code',raw,'discount',a.coupon_discount,'terms',a.coupon_terms,'expires_at',expiration));
end;
$fn$;
revoke all on function turnia_marketing_public.promo_prepare_with_coupon(uuid,uuid,text) from public,anon,authenticated;
grant execute on function turnia_marketing_public.promo_prepare_with_coupon(uuid,uuid,text) to service_role;
create function public.turnia_promo_prepare_coupon(p_job uuid,p_attempt uuid,p_hash text)
returns jsonb language sql security invoker set search_path='' as $fn$ select turnia_marketing_public.promo_prepare_with_coupon(p_job,p_attempt,p_hash) $fn$;
revoke all on function public.turnia_promo_prepare_coupon(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.turnia_promo_prepare_coupon(uuid,uuid,text) to service_role;

-- A linked coupon is usable only after provider acceptance or an uncertain result
-- (an uncertain send may actually have arrived). A known failed/skipped send cannot be used.
create or replace function propina_private.turnia_coupon_validate(rid uuid,raw text)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare c record; normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g'));
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' then return jsonb_build_object('status','invalid'); end if;
 select title,terms,discount,expires_at,redeemed_at,revoked_at,promo_id into c from propina_private.turnia_marketing_coupons where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex');
 if not found then return jsonb_build_object('status','invalid'); end if;
 return jsonb_build_object('status',case when c.redeemed_at is not null then 'redeemed' when c.revoked_at is not null then 'revoked' when c.expires_at<=now() then 'expired' when c.promo_id is not null and not exists(select 1 from propina_private.turnia_marketing_outbox o where o.id=c.promo_id and o.restaurant_id=rid and o.status in ('accepted','uncertain') and o.prepared_at is not null) then 'unavailable' else 'valid' end,'title',c.title,'terms',c.terms,'discount',c.discount,'expires_at',c.expires_at);
end;
$fn$;

create or replace function propina_private.turnia_coupon_redeem(rid uuid,raw text,subtotal integer)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g')); result record;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' or subtotal is null or subtotal not between 1 and 100000000 then return jsonb_build_object('status','invalid'); end if;
 -- Atomic conditional UPDATE: only one concurrent attempt can redeem.
 update propina_private.turnia_marketing_coupons set redeemed_at=now(),redeemed_by=auth.uid(),eligible_subtotal=subtotal,discount_amount=round(subtotal::numeric*discount/100)::integer
 where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex') and redeemed_at is null and revoked_at is null and expires_at>now()
 and (promo_id is null or exists(select 1 from propina_private.turnia_marketing_outbox o where o.id=promo_id and o.restaurant_id=rid and o.status in ('accepted','uncertain') and o.prepared_at is not null))
 returning id,discount_amount,redeemed_at into result;
 if not found then return jsonb_build_object('status','unavailable'); end if;
 return jsonb_build_object('status','redeemed','id',result.id,'discount_amount',result.discount_amount,'redeemed_at',result.redeemed_at);
end;
$fn$;

create function propina_private.turnia_coupon_attribution(rid uuid,days integer)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare today date:=(now() at time zone 'America/Santiago')::date; lo timestamptz; hi timestamptz;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if days is null or days not in (7,30,90) then raise exception 'Periodo inválido.'; end if;
 lo:=(today-days+1)::timestamp at time zone 'America/Santiago';hi:=(today+1)::timestamp at time zone 'America/Santiago';
 return (with linked as (
 select o.source,o.source_id,o.source_revision,o.subject,c.id,c.issued_at,c.redeemed_at,c.eligible_subtotal,c.discount_amount,o.status
 from propina_private.turnia_marketing_coupons c join propina_private.turnia_marketing_outbox o on o.id=c.promo_id and o.restaurant_id=c.restaurant_id and o.contact_id=c.contact_id
 where c.restaurant_id=rid and o.status in ('accepted','uncertain') and o.prepared_at is not null
 ), cohort as (
 select * from linked where issued_at>=lo and issued_at<hi
 ), grouped as (
 select source,source_id,source_revision,min(subject) subject,count(*) issued,count(*) filter(where redeemed_at is not null) redeemed,
 coalesce(sum(eligible_subtotal),0) gross_clp,coalesce(sum(discount_amount),0) discount_clp
 from cohort group by source,source_id,source_revision order by count(*) filter(where redeemed_at is not null) desc,count(*) desc,source,source_id,source_revision limit 50
 )
 select jsonb_build_object('issued',(select count(*) from cohort),'redeemed',(select count(*) from cohort where redeemed_at is not null),
 'gross_clp',(select coalesce(sum(eligible_subtotal),0) from cohort),'discount_clp',(select coalesce(sum(discount_amount),0) from cohort),
 'redeemed_in_period',(select count(*) from linked where redeemed_at>=lo and redeemed_at<hi),
 'groups',coalesce((select jsonb_agg(to_jsonb(g) order by redeemed desc,issued desc,source,source_id,source_revision) from grouped g),'[]'::jsonb)));
end;
$fn$;
revoke all on function propina_private.turnia_coupon_attribution(uuid,integer) from public,anon;
grant execute on function propina_private.turnia_coupon_attribution(uuid,integer) to authenticated;
create function public.turnia_coupon_attribution(p_restaurant uuid,p_days integer)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_attribution(p_restaurant,p_days) $fn$;
revoke all on function public.turnia_coupon_attribution(uuid,integer) from public,anon;
grant execute on function public.turnia_coupon_attribution(uuid,integer) to authenticated;

-- Phase 12: versioned proposed plans, private entitlements and optional staging enforcement.
-- No paid subscription, automatic renewal or change to existing membership tables.
create table propina_private.turnia_marketing_plan_catalog (
 plan_code text not null, version integer not null check(version>0),
 label text not null, price_clp integer not null check(price_clp>=0),
 contact_limit integer not null check(contact_limit>=0),
 promo_limit integer not null check(promo_limit>=0),
 recurring_rules boolean not null default false,
 primary key(plan_code,version)
);
insert into propina_private.turnia_marketing_plan_catalog(plan_code,version,label,price_clp,contact_limit,promo_limit,recurring_rules) values
 ('essential',1,'Esencial',9990,0,0,false),
 ('growth',1,'Crecimiento',19990,500,1500,false),
 ('pro',1,'Pro',34990,2000,6000,true),
 ('pilot',1,'Piloto',0,250,500,true);
create table propina_private.turnia_marketing_entitlements (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 plan_code text not null, plan_version integer not null,
 valid_from timestamptz not null, valid_until timestamptz not null,
 paused boolean not null default false,
 foreign key(plan_code,plan_version) references propina_private.turnia_marketing_plan_catalog(plan_code,version),
 check(valid_until>valid_from),
 check(plan_code<>'pilot' or valid_until<=valid_from+interval '90 days')
);
alter table propina_private.turnia_marketing_plan_catalog enable row level security;
alter table propina_private.turnia_marketing_entitlements enable row level security;
revoke all on propina_private.turnia_marketing_plan_catalog,propina_private.turnia_marketing_entitlements from public,anon,authenticated;
alter table propina_private.turnia_marketing_settings add column plan_enforcement boolean not null default false;

create function propina_private.turnia_plan_rights(rid uuid)
returns jsonb language sql stable security definer set search_path='' as $fn$
 select jsonb_build_object('plan',p.plan_code,'version',p.version,'label',p.label,'price_clp',p.price_clp,'contact_limit',p.contact_limit,'promo_limit',p.promo_limit,'recurring_rules',p.recurring_rules,
 'valid_from',e.valid_from,'valid_until',e.valid_until,'active',not e.paused and now()>=e.valid_from and now()<e.valid_until)
 from propina_private.turnia_marketing_entitlements e join propina_private.turnia_marketing_plan_catalog p on p.plan_code=e.plan_code and p.version=e.plan_version
 where e.restaurant_id=rid;
$fn$;
revoke all on function propina_private.turnia_plan_rights(uuid) from public,anon,authenticated;
create function propina_private.turnia_plan_required(rid uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select coalesce((select plan_enforcement from propina_private.turnia_marketing_settings where restaurant_id=rid),false)
$fn$;
revoke all on function propina_private.turnia_plan_required(uuid) from public,anon,authenticated;

-- Pending and subscribed registrations reserve capacity; old records and opt-outs remain.
create function propina_private.turnia_plan_contact_guard()
returns trigger language plpgsql security definer set search_path='' as $fn$
declare rights jsonb; n bigint;
begin
 if not propina_private.turnia_plan_required(new.restaurant_id) then return new; end if;
 if new.status not in ('pending','subscribed') then return new; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('plan-contacts:'||new.restaurant_id::text,0));
 rights:=propina_private.turnia_plan_rights(new.restaurant_id);
 if (rights->>'active')::boolean is distinct from true then return null; end if;
 select count(*) into n from propina_private.turnia_marketing_contacts where restaurant_id=new.restaurant_id and status in ('pending','subscribed');
 if n>=(rights->>'contact_limit')::integer then return null; end if;
 return new;
end;
$fn$;
revoke all on function propina_private.turnia_plan_contact_guard() from public,anon,authenticated;
create trigger turnia_plan_contact_limit before insert on propina_private.turnia_marketing_contacts for each row execute function propina_private.turnia_plan_contact_guard();

create function propina_private.turnia_plan_monthly_usage(rid uuid)
returns bigint language sql stable security definer set search_path='' as $fn$
 select count(*) from propina_private.turnia_marketing_outbox
 where restaurant_id=rid and attempted_at >= (date_trunc('month',now() at time zone 'America/Santiago') at time zone 'America/Santiago')
 and attempted_at < ((date_trunc('month',now() at time zone 'America/Santiago')+interval '1 month') at time zone 'America/Santiago')
$fn$;
revoke all on function propina_private.turnia_plan_monthly_usage(uuid) from public,anon,authenticated;
create function propina_private.turnia_plan_promo_allowed(rid uuid,kind text,check_quota boolean)
returns boolean language plpgsql stable security definer set search_path='' as $fn$
declare rights jsonb;
begin
 if not propina_private.turnia_plan_required(rid) then return true; end if;
 rights:=propina_private.turnia_plan_rights(rid);
 if (rights->>'active')::boolean is distinct from true or coalesce((rights->>'promo_limit')::integer,0)=0 then return false; end if;
 if kind in ('weekly','happy_hour') and (rights->>'recurring_rules')::boolean is distinct from true then return false; end if;
 if check_quota and propina_private.turnia_plan_monthly_usage(rid)>=(rights->>'promo_limit')::integer then return false; end if;
 return true;
end;
$fn$;
revoke all on function propina_private.turnia_plan_promo_allowed(uuid,text,boolean) from public,anon,authenticated;
create function propina_private.turnia_plan_status(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 return jsonb_build_object('enforced',propina_private.turnia_plan_required(rid),'rights',propina_private.turnia_plan_rights(rid),
 'contact_usage',(select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and status in ('pending','subscribed')),
 'monthly_attempts',propina_private.turnia_plan_monthly_usage(rid),'billing_enabled',false);
end;
$fn$;
revoke all on function propina_private.turnia_plan_status(uuid) from public,anon;
grant execute on function propina_private.turnia_plan_status(uuid) to authenticated;
create function public.turnia_plan_status(p_restaurant uuid)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_plan_status(p_restaurant) $fn$;
revoke all on function public.turnia_plan_status(uuid) from public,anon;
grant execute on function public.turnia_plan_status(uuid) to authenticated;
create or replace function turnia_marketing_public.promo_eligible(job uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select exists(select 1 from propina_private.turnia_marketing_outbox o
 join propina_private.turnia_marketing_contacts c on c.restaurant_id=o.restaurant_id and c.id=o.contact_id
 join propina_private.turnia_marketing_settings s on s.restaurant_id=o.restaurant_id
 join public.propina_restaurants r on r.id=o.restaurant_id
 join propina_private.turnia_menus m on m.restaurant_id=o.restaurant_id
 join propina_private.turnia_marketing_approvals a on a.restaurant_id=o.restaurant_id and a.source=o.source and a.source_id=o.source_id and a.revision=o.source_revision
 where o.id=job and propina_private.turnia_plan_promo_allowed(o.restaurant_id,o.source,false) and o.expires_at>now() and o.due_at<=now() and o.due_at>=greatest(s.promotions_start_at,a.approved_at)
 and s.enabled and s.promotions_enabled and c.status='subscribed' and c.mail_suppressed_at is null and c.consent_version=s.consent_version
 and r.active and r.archived_at is null and m.published is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and ((o.source='campaign' and exists(select 1 from propina_private.turnia_marketing_campaigns k where k.restaurant_id=o.restaurant_id and k.id::text=o.source_id and k.revision=o.source_revision and k.status='planned'))
 or (o.source<>'campaign' and exists(select 1 from propina_private.turnia_marketing_rules k where k.restaurant_id=o.restaurant_id and k.kind=o.source and k.revision=o.source_revision and k.enabled))));
$fn$;

create or replace function turnia_marketing_public.promo_claim(rid uuid)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare job record; aid uuid:=gen_random_uuid();
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('promo-claim:'||rid::text,0));
 update propina_private.turnia_marketing_outbox set status='uncertain',finished_at=now(),error_code='worker_timeout' where restaurant_id=rid and status='processing' and attempted_at<now()-interval '10 minutes';
 update propina_private.turnia_marketing_outbox set status='skipped',finished_at=now(),error_code='expired' where restaurant_id=rid and status='queued' and expires_at<=now();
 select o.*,c.email,c.name,r.name restaurant_name,m.public_code into job
 from propina_private.turnia_marketing_outbox o join propina_private.turnia_marketing_contacts c on c.id=o.contact_id and c.restaurant_id=o.restaurant_id
 join public.propina_restaurants r on r.id=o.restaurant_id join propina_private.turnia_menus m on m.restaurant_id=o.restaurant_id
 where o.restaurant_id=rid and o.status='queued' and o.due_at<=now()
 order by o.due_at,o.id limit 1 for update of o skip locked;
 if not found then return null; end if;
 if not propina_private.turnia_plan_promo_allowed(rid,job.source,true) or not turnia_marketing_public.promo_eligible(job.id) or exists(select 1 from propina_private.turnia_marketing_outbox x where x.restaurant_id=rid and x.contact_id=job.contact_id and x.status in ('processing','accepted','uncertain') and x.attempted_at>now()-interval '24 hours')
 or (select count(*) from propina_private.turnia_marketing_outbox x where x.restaurant_id=rid and x.contact_id=job.contact_id and x.status in ('processing','accepted','uncertain') and x.attempted_at>now()-interval '7 days')>=3 then
 update propina_private.turnia_marketing_outbox set status='skipped',finished_at=now(),error_code='ineligible_or_frequency' where id=job.id;
 return jsonb_build_object('skipped',true);
 end if;
 update propina_private.turnia_marketing_outbox set status='processing',attempt_id=aid,attempted_at=now() where id=job.id;
 return jsonb_build_object('id',job.id,'attempt_id',aid,'email',job.email,'name',job.name,'restaurant_name',job.restaurant_name,'public_code',job.public_code,'subject',job.subject,'body',job.body,'accent',job.accent,'cta',job.cta);
end;
$fn$;


-- Hardening: enforce commercial rights on write RPCs, not only worker claims.
create function propina_private.turnia_plan_registration_available(rid uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select not propina_private.turnia_plan_required(rid) or coalesce(
 ((propina_private.turnia_plan_rights(rid)->>'active')::boolean is true and
 (select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and status in ('pending','subscribed')) <
 (propina_private.turnia_plan_rights(rid)->>'contact_limit')::integer),false)
$fn$;
revoke all on function propina_private.turnia_plan_registration_available(uuid) from public,anon,authenticated;
create or replace function turnia_marketing_public.config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('privacy_url',s.privacy_url,'consent_version',s.consent_version,'captcha_site_key',s.captcha_site_key)
 from propina_private.turnia_marketing_settings s
 join propina_private.turnia_menus m on m.restaurant_id=s.restaurant_id
 join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and s.enabled and r.active and r.archived_at is null and propina_private.turnia_plan_registration_available(r.id)
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;
create or replace function turnia_marketing_public.request_registration(code uuid, person_name text, person_email text,
 birth_month smallint,birth_day smallint, consent boolean, version text)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; cid uuid; cfg jsonb; normalized text:=lower(btrim(person_email));
begin
 if consent is distinct from true then return false; end if;
 cfg:=turnia_marketing_public.config(code);
 if cfg is null or version is distinct from cfg->>'consent_version' then return false; end if;
 if person_name is null or char_length(btrim(person_name)) not between 1 and 100
 or normalized is null or char_length(normalized) not between 3 and 254
 or normalized !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then return false; end if;
 if not ((birth_month is null and birth_day is null) or
 (birth_month is not null and birth_day is not null and birth_month between 1 and 12 and birth_day between 1 and
 case birth_month when 2 then 29 when 4 then 30 when 6 then 30 when 9 then 30 when 11 then 30 else 31 end)) then return false; end if;
 select m.restaurant_id into rid from propina_private.turnia_menus m where m.public_code=code;
 if rid is null then return false; end if;
 -- Bound new requests per tenant; serialize the check to avoid races.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(rid::text, 0));
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('plan-contacts:'||rid::text,0));
 if not propina_private.turnia_plan_registration_available(rid) then return false; end if;
 if (select count(*) from propina_private.turnia_marketing_contacts where restaurant_id=rid and created_at>now()-interval '10 minutes')>=50 then return false; end if;
 insert into propina_private.turnia_marketing_contacts(restaurant_id,name,email,birthday_month,birthday_day,consent_version)
 values(rid,btrim(person_name),normalized,birth_month,birth_day,version)
 on conflict(restaurant_id,email) do nothing returning id into cid;
 if cid is not null then
 insert into propina_private.turnia_marketing_consent_events(restaurant_id,contact_id,event_type,consent_version)
 values(rid,cid,'requested',version);
 insert into propina_private.turnia_marketing_confirmation_queue(restaurant_id,contact_id) values(rid,cid);
 end if;
 return true;
end;
$$;
create or replace function propina_private.turnia_campaign_save(rid uuid,cid uuid,expected integer,doc jsonb,action text)
returns uuid language plpgsql security definer set search_path='' as $$
declare t text:=btrim(doc->>'title'); s text:=btrim(doc->>'subject'); b text:=btrim(doc->>'body'); a text:=doc->>'audience'; m integer; d integer; c text:=doc->>'cta'; color text:=doc->>'accent'; p timestamptz; result uuid; next_status text;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if action is distinct from 'cancelled' and not propina_private.turnia_plan_promo_allowed(rid,'campaign',false) then raise exception 'Plan no habilitado para campañas.'; end if;
 if action is null or action not in ('draft','planned','cancelled') or expected is null then raise exception 'Acción inválida.'; end if;
 if action='cancelled' then
 update propina_private.turnia_marketing_campaigns set status='cancelled',revision=revision+1,updated_at=now() where id=cid and restaurant_id=rid and revision=expected returning id into result;
 if result is null then raise exception 'Campaña no disponible o versión desactualizada.'; end if; return result;
 end if;
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>30000 or t is null or length(t) not between 1 and 100 or s is null or length(s) not between 1 and 150 or b is null or length(b) not between 1 and 5000 or a is null or a not in ('all','birthday_month') or c is null or c not in ('none','menu') or color is null or color !~ '^#[0-9a-fA-F]{6}$' then raise exception 'Revisa los campos de la campaña.'; end if;
 m:=(doc->>'birthday_month')::integer; d:=(doc->>'discount')::integer; p:=(doc->>'planned_at')::timestamptz;
 if (a='all' and m is not null) or (a='birthday_month' and (m is null or m not between 1 and 12)) or (d is not null and d not between 1 and 100) then raise exception 'Segmento o descuento inválido.'; end if;
 if action='planned' and (p is null or p<=now()) then raise exception 'Selecciona una fecha futura.'; end if;
 if action='draft' then p:=null; end if;
 if cid is null then
 if expected<>0 then raise exception 'Versión inválida.'; end if;
 insert into propina_private.turnia_marketing_campaigns(restaurant_id,title,subject,body,audience,birthday_month,cta,accent,discount,planned_at,status,created_by)
 values(rid,t,s,b,a,m,c,color,d,p,action,auth.uid()) returning id into result;
 else
 update propina_private.turnia_marketing_campaigns set title=t,subject=s,body=b,audience=a,birthday_month=m,cta=c,accent=color,discount=d,planned_at=p,status=action,revision=revision+1,updated_at=now()
 where id=cid and restaurant_id=rid and revision=expected returning id into result;
 if result is null then raise exception 'Campaña no disponible o versión desactualizada.'; end if;
 end if;
 return result;
end;
$$;
create or replace function propina_private.turnia_rules_save(rid uuid,k text,expected integer,doc jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare changed integer; sub text:=btrim(doc->>'subject'); msg text:=btrim(doc->>'body'); day integer:=(doc->>'weekday')::integer; at_time time:=(doc->>'local_time')::time; on_state boolean:=(doc->>'enabled')::boolean;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if on_state is true and not propina_private.turnia_plan_promo_allowed(rid,k,false) then raise exception 'Plan no habilitado para esta automatización.'; end if;
 if k is null or k not in ('birthday','welcome','happy_hour','weekly') or expected is null or expected<0 or sub is null or length(sub) not between 1 and 150 or msg is null or length(msg) not between 1 and 5000 or at_time is null or at_time >= '24:00'::time or on_state is null or (k in ('birthday','welcome') and day is not null) or (k in ('happy_hour','weekly') and (day is null or day not between 1 and 7)) then raise exception 'Regla inválida.'; end if;
 if expected=0 then
 insert into propina_private.turnia_marketing_rules(restaurant_id,kind,enabled,subject,body,weekday,local_time) values(rid,k,on_state,sub,msg,day,at_time) on conflict do nothing;
 else
 update propina_private.turnia_marketing_rules set enabled=on_state,subject=sub,body=msg,weekday=day,local_time=at_time,revision=revision+1,updated_at=now() where restaurant_id=rid and kind=k and revision=expected;
 end if;
 get diagnostics changed=row_count;
 if changed<>1 then raise exception 'Regla desactualizada. Recarga.'; end if;
end;
$$;
create or replace function propina_private.turnia_coupon_issue(rid uuid,cid uuid,doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare title text:=btrim(doc->>'title'); terms text:=btrim(doc->>'terms'); offer text:=lower(btrim(doc->>'offer_key')); pct integer:=(doc->>'discount')::integer; days integer:=(doc->>'valid_days')::integer;
 raw text:=replace(gen_random_uuid()::text,'-',''); expires timestamptz; new_id uuid;
begin
 if propina_private.turnia_can_manage_menu(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if not propina_private.turnia_plan_promo_allowed(rid,'campaign',false) then raise exception 'Plan no habilitado para emitir cupones.'; end if;
 if not exists(select 1 from propina_private.turnia_marketing_settings where restaurant_id=rid and enabled and coupons_enabled) then raise exception 'Emisión no habilitada.'; end if;
 if doc is null or jsonb_typeof(doc)<>'object' or octet_length(doc::text)>5000 or title is null or length(title) not between 1 and 100 or terms is null or length(terms) not between 1 and 500 or offer is null or length(offer) not between 1 and 100 or offer like 'auto:%' or pct is null or pct not between 1 and 100 or days is null or days not between 1 and 90 then raise exception 'Datos del cupón inválidos.'; end if;
 if not exists(select 1 from propina_private.turnia_marketing_contacts where restaurant_id=rid and id=cid and status='subscribed' and consent_version=(select consent_version from propina_private.turnia_marketing_settings where restaurant_id=rid)) then raise exception 'Cliente no disponible.'; end if;
 expires:=now()+days*interval '1 day';
 insert into propina_private.turnia_marketing_coupons(restaurant_id,contact_id,offer_key,title,terms,code_hash,discount,expires_at,issued_by)
 values(rid,cid,offer,title,terms,encode(sha256(convert_to(raw,'UTF8')),'hex'),pct,expires,auth.uid())
 on conflict(restaurant_id,contact_id,offer_key) do nothing returning id into new_id;
 if new_id is null then raise exception 'Ya existe un cupón para este cliente y promoción.'; end if;
 return jsonb_build_object('id',new_id,'code',raw,'expires_at',expires);
end;
$fn$;

-- Old preparation wrapper must not bypass coupon approval. Internal helper stays private.
revoke all on function public.turnia_promo_prepare(uuid,uuid,text) from public,anon,authenticated,service_role;
revoke all on function turnia_marketing_public.promo_prepare(uuid,uuid,text) from public,anon,authenticated,service_role;

-- Explicit, revocable staff grant; no new restaurant or customer read permissions.
create table propina_private.turnia_coupon_staff (
 restaurant_id uuid not null references public.propina_restaurants(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 granted_by uuid not null references auth.users(id),
 granted_at timestamptz not null default now(),
 primary key(restaurant_id,user_id),
 foreign key(user_id,restaurant_id) references public.propina_access(user_id,restaurant_id) on delete cascade
);
alter table propina_private.turnia_coupon_staff enable row level security;
revoke all on propina_private.turnia_coupon_staff from public,anon,authenticated;
create function propina_private.turnia_coupon_can_redeem(rid uuid)
returns boolean language sql stable security definer set search_path='' as $fn$
 select coalesce(propina_private.turnia_can_manage_menu(rid),false) or exists(
 select 1 from propina_private.turnia_coupon_staff g
 join public.propina_access a on a.restaurant_id=g.restaurant_id and a.user_id=g.user_id
 join public.propina_restaurants r on r.id=g.restaurant_id
 join auth.users u on u.id=g.user_id
 join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=r.id
 where g.restaurant_id=rid and g.user_id=auth.uid() and u.email_confirmed_at is not null and a.active and a.role='viewer' and w.active and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id))
$fn$;
revoke all on function propina_private.turnia_coupon_can_redeem(uuid) from public,anon;
grant execute on function propina_private.turnia_coupon_can_redeem(uuid) to authenticated;
create function public.turnia_coupon_staff_allowed(p_restaurant uuid)
returns boolean language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_can_redeem(p_restaurant) $fn$;
revoke all on function public.turnia_coupon_staff_allowed(uuid) from public,anon;
grant execute on function public.turnia_coupon_staff_allowed(uuid) to authenticated;

create function propina_private.turnia_coupon_staff_manage(rid uuid,uid uuid,allow_access boolean)
returns boolean language plpgsql security definer set search_path='' as $fn$
begin
 if not exists(select 1 from public.propina_restaurants r join auth.users u on u.id=auth.uid() where r.id=rid and r.owner_id=auth.uid() and u.email_confirmed_at is not null and r.active and r.archived_at is null)
 or exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=rid) then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if allow_access is null or uid is null then raise exception 'Datos inválidos.'; end if;
 if not allow_access then
 delete from propina_private.turnia_coupon_staff where restaurant_id=rid and user_id=uid;return true;
 end if;
 if not exists(select 1 from public.propina_access a join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id join auth.users u on u.id=a.user_id where a.restaurant_id=rid and a.user_id=uid and a.active and a.role='viewer' and w.active and u.email_confirmed_at is not null) then raise exception 'Colaborador no elegible.';end if;
 insert into propina_private.turnia_coupon_staff(restaurant_id,user_id,granted_by) values(rid,uid,auth.uid()) on conflict(restaurant_id,user_id) do nothing;return true;
end;
$fn$;
revoke all on function propina_private.turnia_coupon_staff_manage(uuid,uuid,boolean) from public,anon;
grant execute on function propina_private.turnia_coupon_staff_manage(uuid,uuid,boolean) to authenticated;
create function public.turnia_coupon_staff_set(p_restaurant uuid,p_user uuid,p_allow boolean)
returns boolean language sql security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_staff_manage(p_restaurant,p_user,p_allow) $fn$;
revoke all on function public.turnia_coupon_staff_set(uuid,uuid,boolean) from public,anon;
grant execute on function public.turnia_coupon_staff_set(uuid,uuid,boolean) to authenticated;

create function propina_private.turnia_coupon_staff_list(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if not exists(select 1 from public.propina_restaurants r join auth.users u on u.id=auth.uid() where r.id=rid and r.owner_id=auth.uid() and u.email_confirmed_at is not null and r.active and r.archived_at is null) or exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=rid) then raise exception 'Sin permiso.' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('user_id',a.user_id,'worker_name',w.name,'allowed',g.user_id is not null) order by w.name,a.user_id) from public.propina_access a join public.propina_workers w on w.id=a.worker_id and w.restaurant_id=a.restaurant_id join auth.users u on u.id=a.user_id left join propina_private.turnia_coupon_staff g on g.restaurant_id=a.restaurant_id and g.user_id=a.user_id where a.restaurant_id=rid and a.active and a.role='viewer' and w.active and u.email_confirmed_at is not null),'[]'::jsonb);
end;
$fn$;
revoke all on function propina_private.turnia_coupon_staff_list(uuid) from public,anon;
grant execute on function propina_private.turnia_coupon_staff_list(uuid) to authenticated;
create function public.turnia_coupon_staff_list(p_restaurant uuid)
returns jsonb language sql stable security invoker set search_path='' as $fn$ select propina_private.turnia_coupon_staff_list(p_restaurant) $fn$;
revoke all on function public.turnia_coupon_staff_list(uuid) from public,anon;
grant execute on function public.turnia_coupon_staff_list(uuid) to authenticated;
-- A removed, deactivated or relinked staff membership loses its delegated grant.
create function propina_private.turnia_coupon_staff_revoke_changed()
returns trigger language plpgsql security definer set search_path='' as $fn$
begin
 if not new.active or new.role<>'viewer' or new.worker_id is distinct from old.worker_id then
 delete from propina_private.turnia_coupon_staff where restaurant_id=old.restaurant_id and user_id=old.user_id;
 end if;
 return new;
end;
$fn$;
revoke all on function propina_private.turnia_coupon_staff_revoke_changed() from public,anon,authenticated;
create trigger turnia_coupon_staff_access_changed after update of active,role,worker_id on public.propina_access for each row execute function propina_private.turnia_coupon_staff_revoke_changed();
create or replace function propina_private.turnia_coupon_validate(rid uuid,raw text)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare c record; normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g'));
begin
 if propina_private.turnia_coupon_can_redeem(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' then return jsonb_build_object('status','invalid'); end if;
 select title,terms,discount,expires_at,redeemed_at,revoked_at,promo_id into c from propina_private.turnia_marketing_coupons where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex');
 if not found then return jsonb_build_object('status','invalid'); end if;
 return jsonb_build_object('status',case when c.redeemed_at is not null then 'redeemed' when c.revoked_at is not null then 'revoked' when c.expires_at<=now() then 'expired' when c.promo_id is not null and not exists(select 1 from propina_private.turnia_marketing_outbox o where o.id=c.promo_id and o.restaurant_id=rid and o.status in ('accepted','uncertain') and o.prepared_at is not null) then 'unavailable' else 'valid' end,'title',c.title,'terms',c.terms,'discount',c.discount,'expires_at',c.expires_at);
end;
$fn$;

create or replace function propina_private.turnia_coupon_redeem(rid uuid,raw text,subtotal integer)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare normalized text:=lower(regexp_replace(coalesce(raw,''),'[-[:space:]]','','g')); result record;
begin
 if propina_private.turnia_coupon_can_redeem(rid) is distinct from true then raise exception 'Sin permiso.' using errcode='42501'; end if;
 if normalized !~ '^[0-9a-f]{32}$' or subtotal is null or subtotal not between 1 and 100000000 then return jsonb_build_object('status','invalid'); end if;
 -- Atomic conditional UPDATE: only one concurrent attempt can redeem.
 update propina_private.turnia_marketing_coupons set redeemed_at=now(),redeemed_by=auth.uid(),eligible_subtotal=subtotal,discount_amount=round(subtotal::numeric*discount/100)::integer
 where restaurant_id=rid and code_hash=encode(sha256(convert_to(normalized,'UTF8')),'hex') and redeemed_at is null and revoked_at is null and expires_at>now()
 and (promo_id is null or exists(select 1 from propina_private.turnia_marketing_outbox o where o.id=promo_id and o.restaurant_id=rid and o.status in ('accepted','uncertain') and o.prepared_at is not null))
 returning id,discount_amount,redeemed_at into result;
 if not found then return jsonb_build_object('status','unavailable'); end if;
 return jsonb_build_object('status','redeemed','id',result.id,'discount_amount',result.discount_amount,'redeemed_at',result.redeemed_at);
end;
$fn$;

