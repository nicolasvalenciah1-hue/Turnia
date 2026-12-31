-- Voluntary, local club membership is not a marketing subscription. The
-- confirmation mail gate, campaign recipients and marketing settings stay intact.
create table propina_private.turnia_club_settings (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete cascade,
 enabled boolean not null default false
);
create table propina_private.turnia_club_members (
 id bigint generated always as identity primary key,
 restaurant_id uuid not null references public.propina_restaurants(id) on delete cascade,
 name text check (char_length(name) between 1 and 100),
 email text check (char_length(email) between 3 and 254),
 birthday_day smallint, birthday_month smallint,
 consent_notice jsonb not null,
 joined_at timestamptz not null default clock_timestamp(),
 check(name is not null or email is not null),
 check((birthday_day is null and birthday_month is null) or
   (birthday_day is not null and birthday_month is not null and birthday_month between 1 and 12 and
    birthday_day between 1 and (array[31,29,31,30,31,30,31,31,30,31,30,31])[birthday_month]))
);
create unique index turnia_club_email on propina_private.turnia_club_members(restaurant_id,email) where email is not null;
create unique index turnia_club_no_email on propina_private.turnia_club_members(restaurant_id,lower(name),coalesce(birthday_month,0),coalesce(birthday_day,0)) where email is null;
create index turnia_club_list on propina_private.turnia_club_members(restaurant_id,id desc);
create index turnia_club_rate on propina_private.turnia_club_members(restaurant_id,joined_at desc);
alter table propina_private.turnia_club_settings enable row level security;
alter table propina_private.turnia_club_members enable row level security;
revoke all on propina_private.turnia_club_settings,propina_private.turnia_club_members from public,anon,authenticated;
revoke all on sequence propina_private.turnia_club_members_id_seq from public,anon,authenticated;

create function turnia_menu_public.club_config(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('captcha_site_key',s.captcha_site_key,'privacy_url',u.url,'consent_version','club-1',
   'notice',jsonb_build_object('code',code,'restaurant',m.published->>'name','version','club-1',
    'purpose','club','url',u.url,'text','Acepto que '||(m.published->>'name')||
    ' guarde los datos que elijo compartir para mi inscripción en su club. No me suscribe a correos promocionales.'))
 from propina_private.turnia_menus m
 join propina_private.turnia_club_settings c using(restaurant_id)
 join propina_private.turnia_marketing_settings s using(restaurant_id)
 cross join (select 'https://turnia-kkbm.onrender.com/aviso-club.html' as url) u
 where m.restaurant_id=turnia_menu_public.feedback_restaurant(code) and c.enabled and not s.enabled
 and nullif(btrim(s.captcha_site_key),'') is not null
$$;

create function propina_private.turnia_club_join(code uuid,person text,mail text,day smallint,month smallint,consent boolean,notice jsonb)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; expected jsonb; cleaned text:=nullif(btrim(person),''); inbox text:=nullif(lower(btrim(mail)),'');
begin
 if consent is distinct from true or (cleaned is null and inbox is null) or char_length(person)>100
 or char_length(mail)>254 or (inbox is not null and inbox !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$')
 or (cleaned is not null and cleaned !~ '[^[:space:]]') then return false; end if;
 rid:=turnia_menu_public.feedback_restaurant(code);
 if rid is null then return false; end if;
 perform pg_advisory_xact_lock(hashtextextended('club:'||rid::text,0));
 perform 1 from propina_private.turnia_menus m join propina_private.turnia_club_settings c using(restaurant_id)
 join propina_private.turnia_marketing_settings s using(restaurant_id) join public.propina_restaurants r on r.id=m.restaurant_id
 where m.restaurant_id=rid and m.public_code=code for share of m,c,s,r;
 expected:=turnia_menu_public.club_config(code)->'notice';
 if expected is null or expected is distinct from notice then raise sqlstate 'PT412' using message='Revisa el aviso de inscripción.';end if;
 if (select count(*) from propina_private.turnia_club_members where restaurant_id=rid and joined_at>clock_timestamp()-interval '1 minute')>=30 then
   raise sqlstate 'PT429' using message='Inténtalo en un minuto.';
 end if;
 insert into propina_private.turnia_club_members(restaurant_id,name,email,birthday_day,birthday_month,consent_notice)
 values(rid,cleaned,inbox,day,month,expected) on conflict do nothing;
 return true;
end $$;

create function propina_private.turnia_club_panel(rid uuid,before_id bigint)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform propina_private.turnia_feedback_owner(rid);
 return jsonb_build_object('enabled',coalesce((select enabled from propina_private.turnia_club_settings where restaurant_id=rid),false),
  'available',exists(select 1 from propina_private.turnia_marketing_settings where restaurant_id=rid and not enabled and nullif(btrim(captcha_site_key),'') is not null),
  'members',coalesce((select jsonb_agg(to_jsonb(t) order by t.id desc) from (
   select id,name,email,birthday_day,birthday_month,joined_at from propina_private.turnia_club_members
   where restaurant_id=rid and (before_id is null or id<before_id) order by id desc limit 21
  ) t),'[]'::jsonb));
end $$;

create function propina_private.turnia_club_toggle(rid uuid,active boolean)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform propina_private.turnia_feedback_owner(rid);
 if active is null or (active and not exists(select 1 from propina_private.turnia_marketing_settings
    where restaurant_id=rid and not enabled and nullif(btrim(captcha_site_key),'') is not null)) then return false; end if;
 insert into propina_private.turnia_club_settings(restaurant_id,enabled) values(rid,active)
 on conflict(restaurant_id) do update set enabled=excluded.enabled;
 return true;
end $$;

create function propina_private.turnia_club_remove(rid uuid,member_id bigint)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform propina_private.turnia_feedback_owner(rid);
 delete from propina_private.turnia_club_members where restaurant_id=rid and id=member_id;
 return found;
end $$;

create function public.turnia_menu_club_config(p_code uuid)
returns jsonb language sql security invoker set search_path='' as $$
 select turnia_menu_public.club_config(p_code)
$$;
revoke all on function turnia_menu_public.club_config(uuid),public.turnia_menu_club_config(uuid) from public,anon,authenticated,service_role;
grant execute on function turnia_menu_public.club_config(uuid),public.turnia_menu_club_config(uuid) to anon,authenticated;

create function public.turnia_menu_club_join(p_code uuid,p_name text,p_email text,p_day smallint,p_month smallint,p_consent boolean,p_notice jsonb)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_club_join(p_code,p_name,p_email,p_day,p_month,p_consent,p_notice)
$$;
revoke all on function propina_private.turnia_club_join(uuid,text,text,smallint,smallint,boolean,jsonb),public.turnia_menu_club_join(uuid,text,text,smallint,smallint,boolean,jsonb) from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_club_join(uuid,text,text,smallint,smallint,boolean,jsonb),public.turnia_menu_club_join(uuid,text,text,smallint,smallint,boolean,jsonb) to service_role;

create function public.turnia_menu_club_panel(p_restaurant uuid,p_before bigint)
returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_club_panel(p_restaurant,p_before)
$$;
revoke all on function propina_private.turnia_club_panel(uuid,bigint),public.turnia_menu_club_panel(uuid,bigint) from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_club_panel(uuid,bigint),public.turnia_menu_club_panel(uuid,bigint) to authenticated;

create function public.turnia_menu_club_toggle(p_restaurant uuid,p_enabled boolean)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_club_toggle(p_restaurant,p_enabled)
$$;
revoke all on function propina_private.turnia_club_toggle(uuid,boolean),public.turnia_menu_club_toggle(uuid,boolean) from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_club_toggle(uuid,boolean),public.turnia_menu_club_toggle(uuid,boolean) to authenticated;

create function public.turnia_menu_club_remove(p_restaurant uuid,p_id bigint)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_club_remove(p_restaurant,p_id)
$$;
revoke all on function propina_private.turnia_club_remove(uuid,bigint),public.turnia_menu_club_remove(uuid,bigint) from public,anon,authenticated,service_role;
grant execute on function propina_private.turnia_club_remove(uuid,bigint),public.turnia_menu_club_remove(uuid,bigint) to authenticated;
