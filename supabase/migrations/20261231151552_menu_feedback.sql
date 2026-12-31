-- Public submission is scoped to a published menu code. No contact details,
-- client account, IP or marketing consent are collected by the inbox.
create table propina_private.turnia_menu_feedback (
 id bigint generated always as identity primary key,
 restaurant_id uuid not null references public.propina_restaurants(id) on delete cascade,
 request_id uuid not null,
 kind text not null check (kind in ('suggestion','thanks')),
 message text not null check (char_length(message) between 1 and 1000),
 created_at timestamptz not null default clock_timestamp(),
 unique (restaurant_id,request_id)
);
create index turnia_menu_feedback_page on propina_private.turnia_menu_feedback (restaurant_id,id desc);
create index turnia_menu_feedback_rate on propina_private.turnia_menu_feedback (restaurant_id,created_at desc);
create table propina_private.turnia_menu_review_links (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete cascade,
 review_url text not null check (char_length(review_url) between 1 and 512)
);
alter table propina_private.turnia_menu_feedback enable row level security;
alter table propina_private.turnia_menu_review_links enable row level security;
revoke all on propina_private.turnia_menu_feedback,propina_private.turnia_menu_review_links from public,anon,authenticated;
revoke all on sequence propina_private.turnia_menu_feedback_id_seq from public,anon,authenticated;

create function turnia_menu_public.feedback_restaurant(code uuid)
returns uuid language sql stable set search_path='' as $$
 select r.id from propina_private.turnia_menus m join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and r.active and r.archived_at is null
 and not exists (select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
$$;
revoke all on function turnia_menu_public.feedback_restaurant(uuid) from public,anon,authenticated;

create function turnia_menu_public.feedback_info(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('review_url',l.review_url)
 from (select turnia_menu_public.feedback_restaurant(code) as rid) m
 left join propina_private.turnia_menu_review_links l on l.restaurant_id=m.rid
 where m.rid is not null
$$;

create function turnia_menu_public.feedback_send(code uuid,category text,body text,token uuid)
returns boolean language plpgsql security definer set search_path='' as $$
declare rid uuid; cleaned text; recent integer;
begin
 rid:=turnia_menu_public.feedback_restaurant(code);
 if rid is null then raise exception 'Carta no disponible.'; end if;
 cleaned:=regexp_replace(body,'^[[:space:]]+|[[:space:]]+$','','g');
 if token is null or category is null or category not in ('suggestion','thanks')
  or cleaned is null or char_length(body)>1000 or cleaned !~ '[^[:space:]]' then
  raise exception 'Revisa el tipo de mensaje y escribe entre 1 y 1.000 caracteres.';
 end if;
 -- Serialize the quota and retries for this local only.
 perform pg_advisory_xact_lock(hashtextextended('turnia-feedback:'||rid::text,0));
 if exists(select 1 from propina_private.turnia_menu_feedback where restaurant_id=rid and request_id=token) then return true; end if;
 select count(*) from propina_private.turnia_menu_feedback where restaurant_id=rid and created_at>clock_timestamp()-interval '1 minute' into recent;
 if recent>=30 then raise exception 'Inténtalo en un minuto.'; end if;
 insert into propina_private.turnia_menu_feedback(restaurant_id,request_id,kind,message) values(rid,token,category,cleaned);
 return true;
end $$;

create function propina_private.turnia_feedback_owner(rid uuid)
returns void language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(select 1 from public.propina_restaurants r
  where r.id=rid and r.owner_id=auth.uid()) or not propina_private.turnia_can_manage_menu(rid) then
  raise exception 'Solo el propietario del local puede acceder al buzón.' using errcode='42501';
 end if;
end $$;
revoke all on function propina_private.turnia_feedback_owner(uuid) from public,anon,authenticated;

create function propina_private.turnia_feedback_inbox(rid uuid,before_id bigint)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform propina_private.turnia_feedback_owner(rid);
 return jsonb_build_object('review_url',(select review_url from propina_private.turnia_menu_review_links where restaurant_id=rid),
  'messages',coalesce((select jsonb_agg(to_jsonb(t) order by t.id desc) from (
    select id,kind,message,created_at from propina_private.turnia_menu_feedback
    where restaurant_id=rid and (before_id is null or id<before_id) order by id desc limit 21
  ) t),'[]'::jsonb));
end $$;

create function propina_private.turnia_feedback_link(rid uuid,link text)
returns boolean language plpgsql security definer set search_path='' as $$
declare url text:=btrim(coalesce(link,''));
begin
 perform propina_private.turnia_feedback_owner(rid);
 if url='' then
  delete from propina_private.turnia_menu_review_links where restaurant_id=rid;
 elsif char_length(url)>512 or url !~ '^https://(g[.]page/(r/)?[A-Za-z0-9_-]+/review/?|search[.]google[.]com/local/writereview[?]placeid=[A-Za-z0-9_-]+|maps[.]app[.]goo[.]gl/[A-Za-z0-9_-]+|(www[.])?google[.]com/maps/place/[^[:space:]?#]+)([?&][A-Za-z0-9._%=&+-]+)?$' then
  raise exception 'Pega el enlace de reseñas de Google o el de la ficha del local en Google Maps.';
 else
  insert into propina_private.turnia_menu_review_links(restaurant_id,review_url) values(rid,url)
  on conflict(restaurant_id) do update set review_url=excluded.review_url;
 end if;
 return true;
end $$;

create function propina_private.turnia_feedback_delete(rid uuid,mid bigint)
returns boolean language plpgsql security definer set search_path='' as $$
begin
 perform propina_private.turnia_feedback_owner(rid);
 delete from propina_private.turnia_menu_feedback where restaurant_id=rid and id=mid;
 return found;
end $$;

create function public.turnia_menu_feedback_info(p_code uuid)
returns jsonb language sql security invoker set search_path='' as $$
 select turnia_menu_public.feedback_info(p_code)
$$;
revoke all on function turnia_menu_public.feedback_info(uuid),public.turnia_menu_feedback_info(uuid) from public,anon,authenticated;
grant execute on function turnia_menu_public.feedback_info(uuid),public.turnia_menu_feedback_info(uuid) to anon,authenticated;

create function public.turnia_menu_feedback_send(p_code uuid,p_kind text,p_message text,p_request uuid)
returns boolean language sql security invoker set search_path='' as $$
 select turnia_menu_public.feedback_send(p_code,p_kind,p_message,p_request)
$$;
revoke all on function turnia_menu_public.feedback_send(uuid,text,text,uuid),public.turnia_menu_feedback_send(uuid,text,text,uuid) from public,anon,authenticated;
grant execute on function turnia_menu_public.feedback_send(uuid,text,text,uuid),public.turnia_menu_feedback_send(uuid,text,text,uuid) to anon,authenticated;

create function public.turnia_menu_feedback_inbox(p_restaurant uuid,p_before bigint)
returns jsonb language sql security invoker set search_path='' as $$
 select propina_private.turnia_feedback_inbox(p_restaurant,p_before)
$$;
revoke all on function propina_private.turnia_feedback_inbox(uuid,bigint),public.turnia_menu_feedback_inbox(uuid,bigint) from public,anon,authenticated;
grant execute on function propina_private.turnia_feedback_inbox(uuid,bigint),public.turnia_menu_feedback_inbox(uuid,bigint) to authenticated;

create function public.turnia_menu_feedback_link(p_restaurant uuid,p_link text)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_feedback_link(p_restaurant,p_link)
$$;
revoke all on function propina_private.turnia_feedback_link(uuid,text),public.turnia_menu_feedback_link(uuid,text) from public,anon,authenticated;
grant execute on function propina_private.turnia_feedback_link(uuid,text),public.turnia_menu_feedback_link(uuid,text) to authenticated;

create function public.turnia_menu_feedback_delete(p_restaurant uuid,p_id bigint)
returns boolean language sql security invoker set search_path='' as $$
 select propina_private.turnia_feedback_delete(p_restaurant,p_id)
$$;
revoke all on function propina_private.turnia_feedback_delete(uuid,bigint),public.turnia_menu_feedback_delete(uuid,bigint) from public,anon,authenticated;
grant execute on function propina_private.turnia_feedback_delete(uuid,bigint),public.turnia_menu_feedback_delete(uuid,bigint) to authenticated;
