-- Internal preparation only. Published policies, feature flags and customer data are untouched.
create table propina_private.turnia_privacy_drafts (
  restaurant_id uuid primary key references public.propina_restaurants(id) on delete cascade,
  author uuid not null references auth.users(id) on delete cascade,
  revision integer not null check(revision > 0),
  body jsonb not null check(jsonb_typeof(body)='object'),
  updated_at timestamptz not null default now()
);
alter table propina_private.turnia_privacy_drafts enable row level security;
revoke all on propina_private.turnia_privacy_drafts from public,anon,authenticated,service_role;
create policy draft_no_direct_access on propina_private.turnia_privacy_drafts
  as restrictive for all to public using(false) with check(false);

create function propina_private.turnia_opening_review(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
  if propina_private.turnia_can_manage_menu(rid) is distinct from true then
    raise exception 'Acceso restringido' using errcode='42501';
  end if;
  select jsonb_build_object(
    'editable', r.owner_id=auth.uid(),
    'revision',coalesce(d.revision,0),'draft',d.body,'updated',d.updated_at,
    'checks',jsonb_build_object(
      'menu',m.published is not null,
      'tables',exists(select 1 from propina_private.turnia_booking_tables t
          join propina_private.turnia_booking_rooms s on s.id=t.room_id and s.restaurant_id=t.restaurant_id
          where t.restaurant_id=rid and t.active and s.active),
      'hours',b.hours_enabled is true and exists(select 1 from propina_private.turnia_booking_hours h
          where h.restaurant_id=rid and jsonb_array_length(h.windows)>0),
      'bookingNotice',coalesce(b.privacy_url like 'https://%' and length(btrim(b.privacy_version))>0,false),
      'clubNotice',coalesce(c.privacy_url like 'https://%' and length(btrim(c.consent_version))>0,false),
      'bookingCaptcha',nullif(btrim(b.captcha_site_key),'') is not null,
      'clubCaptcha',nullif(btrim(c.captcha_site_key),'') is not null,
      'budget',exists(select 1 from propina_private.turnia_mail_budget where single_row),
      'bookingMail',b.transactional_mail_enabled is true,
      'requests',b.requests_enabled is true,
      'club',c.enabled is true,
      'promos',c.promotions_enabled is true,
      'coupons',c.coupons_enabled is true
    )
  ) into result from public.propina_restaurants r
    left join propina_private.turnia_menus m on m.restaurant_id=r.id
    left join propina_private.turnia_booking_settings b on b.restaurant_id=r.id
    left join propina_private.turnia_marketing_settings c on c.restaurant_id=r.id
    left join propina_private.turnia_privacy_drafts d on d.restaurant_id=r.id
      and d.author=auth.uid() and r.owner_id=auth.uid()
    where r.id=rid;
  return result;
end $$;

create function propina_private.turnia_save_privacy_draft(rid uuid, expected integer, doc jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare saved propina_private.turnia_privacy_drafts%rowtype;
begin
  if propina_private.turnia_can_manage_menu(rid) is distinct from true then
    raise exception 'Acceso restringido' using errcode='42501';
  end if;
  perform 1 from public.propina_restaurants where id=rid and owner_id=auth.uid() and active and archived_at is null for update;
  if not found then raise exception 'Acceso restringido' using errcode='42501'; end if;
  if expected is null or expected<0 or jsonb_typeof(doc) is distinct from 'object' or octet_length(doc::text)>10000 then
    raise exception 'Borrador inválido' using errcode='22023';
  end if;
  if not (doc ?& array['responsible','email','retention','requests','providers','minors']) or exists(
    select 1 from jsonb_each(doc) e where e.key not in ('responsible','email','retention','requests','providers','minors')
      or jsonb_typeof(e.value)<>'string' or length(doc->>e.key)>case e.key when 'email' then 254 when 'responsible' then 160 else 800 end
  ) or ((doc->>'email')<>'' and (doc->>'email') !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$') then
    raise exception 'Revisa los campos del borrador' using errcode='22023';
  end if;
  -- The restaurant row lock serializes initial saves. A new owner cannot read the old owner's draft.
  if expected=0 then
    insert into propina_private.turnia_privacy_drafts as d(restaurant_id,author,revision,body)
      values(rid,auth.uid(),1,doc) on conflict(restaurant_id) do update
      set author=excluded.author,body=excluded.body,revision=d.revision+1,updated_at=clock_timestamp()
      where d.author<>auth.uid() returning * into saved;
  else
    update propina_private.turnia_privacy_drafts set body=doc,revision=revision+1,updated_at=clock_timestamp()
      where restaurant_id=rid and author=auth.uid() and revision=expected returning * into saved;
  end if;
  if not found then raise exception 'Otra sesión guardó una versión más reciente' using errcode='PT409'; end if;
  return jsonb_build_object('revision',saved.revision,'updated',saved.updated_at);
end $$;

create function public.turnia_opening_review(p_restaurant uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select propina_private.turnia_opening_review(p_restaurant)
$$;
create function public.turnia_save_privacy_draft(p_restaurant uuid,p_revision integer,p_document jsonb)
returns jsonb language sql security invoker set search_path='' as $$
  select propina_private.turnia_save_privacy_draft(p_restaurant,p_revision,p_document)
$$;
revoke all on function public.turnia_opening_review(uuid),public.turnia_save_privacy_draft(uuid,integer,jsonb),
 propina_private.turnia_opening_review(uuid),propina_private.turnia_save_privacy_draft(uuid,integer,jsonb)
 from public,anon,authenticated,service_role;
grant execute on function public.turnia_opening_review(uuid),public.turnia_save_privacy_draft(uuid,integer,jsonb),
 propina_private.turnia_opening_review(uuid),propina_private.turnia_save_privacy_draft(uuid,integer,jsonb)
 to authenticated;
