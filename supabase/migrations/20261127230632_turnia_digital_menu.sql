-- Additive menu module. No existing account, tip or subscription rows are changed.
create table propina_private.turnia_menus (
 restaurant_id uuid primary key references public.propina_restaurants(id) on delete restrict,
 public_code uuid not null unique default gen_random_uuid(),
 revision integer not null default 1 check(revision>0),
 draft jsonb not null,
 published jsonb,
 published_at timestamptz,
 updated_at timestamptz not null default now(),
 updated_by uuid not null references auth.users(id)
);
alter table propina_private.turnia_menus enable row level security;
revoke all on propina_private.turnia_menus from public,anon,authenticated;

create function propina_private.turnia_can_manage_menu(rid uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select auth.uid() is not null
 and exists(select 1 from auth.users where id=auth.uid() and email_confirmed_at is not null)
 and propina_private.can_edit_restaurant(rid)
 and exists(select 1 from public.propina_restaurants where id=rid and active and archived_at is null)
 and not exists(select 1 from propina_private.turnia_worker_teams where restaurant_id=rid);
$$;
revoke all on function propina_private.turnia_can_manage_menu(uuid) from public,anon;
grant execute on function propina_private.turnia_can_manage_menu(uuid) to authenticated;

create function propina_private.turnia_menu_image_ok(url text,rid uuid)
returns boolean language sql immutable set search_path='' as $$
 select url='' or url ~ ('^https://kfaolqnrqlypoyzkejlt[.]supabase[.]co/storage/v1/object/public/turnia-menu-images/' || rid::text || '/[a-f0-9-]{36}[.](jpg|png|webp)$');
$$;
revoke all on function propina_private.turnia_menu_image_ok(text,uuid) from public,anon,authenticated;

create function propina_private.turnia_validate_menu(doc jsonb,rid uuid)
returns jsonb language plpgsql set search_path='' as $$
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
end $$;
revoke all on function propina_private.turnia_validate_menu(jsonb,uuid) from public,anon,authenticated;

create function propina_private.turnia_menu_admin(rid uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare m propina_private.turnia_menus%rowtype;
begin
 if not propina_private.turnia_can_manage_menu(rid) then raise exception 'No tienes permiso para administrar esta carta.' using errcode='42501'; end if;
 select * into m from propina_private.turnia_menus where restaurant_id=rid;
 if not found then return jsonb_build_object('revision',0,'public_code',null,'published',false,'draft',null); end if;
 return jsonb_build_object('revision',m.revision,'public_code',m.public_code,'published',m.published is not null,
 'published_at',m.published_at,'draft',m.draft,'has_draft_changes',m.draft is distinct from m.published);
end $$;
revoke all on function propina_private.turnia_menu_admin(uuid) from public,anon;
grant execute on function propina_private.turnia_menu_admin(uuid) to authenticated;
create function public.turnia_menu_admin(p_restaurant uuid)
returns jsonb language sql security invoker set search_path='' as $$ select propina_private.turnia_menu_admin(p_restaurant) $$;
revoke all on function public.turnia_menu_admin(uuid) from public,anon;
grant execute on function public.turnia_menu_admin(uuid) to authenticated;

create function propina_private.turnia_menu_save(rid uuid,doc jsonb,expected_revision integer,action text)
returns jsonb language plpgsql security definer set search_path='' as $$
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
end $$;
revoke all on function propina_private.turnia_menu_save(uuid,jsonb,integer,text) from public,anon;
grant execute on function propina_private.turnia_menu_save(uuid,jsonb,integer,text) to authenticated;
create function public.turnia_menu_save(p_restaurant uuid,p_document jsonb,p_revision integer,p_action text)
returns jsonb language sql security invoker set search_path='' as $$ select propina_private.turnia_menu_save(p_restaurant,p_document,p_revision,p_action) $$;
revoke all on function public.turnia_menu_save(uuid,jsonb,integer,text) from public,anon;
grant execute on function public.turnia_menu_save(uuid,jsonb,integer,text) to authenticated;

-- Deliberate anonymous read capability. Only a published, sanitized snapshot by
-- opaque code is returned. No table grants, tenant IDs, drafts or people are exposed.
create schema turnia_menu_public;
revoke all on schema turnia_menu_public from public;
grant usage on schema turnia_menu_public to anon,authenticated;
create function turnia_menu_public.read_menu(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select (m.published-'categories') || jsonb_build_object('categories',
  coalesce((select jsonb_agg((c.value-'items'-'visible')||jsonb_build_object('items',
   (select coalesce(jsonb_agg(i.value-'visible' order by i.ord),'[]') from jsonb_array_elements(c.value->'items') with ordinality i(value,ord) where (i.value->>'visible')::boolean)) order by c.ord)
   from jsonb_array_elements(m.published->'categories') with ordinality c(value,ord)
   where (c.value->>'visible')::boolean and exists(select 1 from jsonb_array_elements(c.value->'items') i where (i->>'visible')::boolean)),'[]'))
 from propina_private.turnia_menus m join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;
revoke all on function turnia_menu_public.read_menu(uuid) from public;
grant execute on function turnia_menu_public.read_menu(uuid) to anon,authenticated;
create function public.turnia_public_menu(p_code uuid)
returns jsonb language sql stable security invoker set search_path='' as $$ select turnia_menu_public.read_menu(p_code) $$;
revoke all on function public.turnia_public_menu(uuid) from public;
grant execute on function public.turnia_public_menu(uuid) to anon,authenticated;

-- Photos are explicitly public marketing assets. Unique immutable object names
-- prevent draft edits from replacing images used by the published snapshot.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('turnia-menu-images','turnia-menu-images',true,5242880,array['image/jpeg','image/png','image/webp']);
create function propina_private.turnia_menu_upload_allowed(object_name text)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare rid uuid;
begin
 if object_name !~ '^[a-f0-9-]{36}/[a-f0-9-]{36}[.](jpg|png|webp)$' then return false; end if;
 begin rid:=split_part(object_name,'/',1)::uuid; exception when invalid_text_representation then return false; end;
 return propina_private.turnia_can_manage_menu(rid);
end $$;
revoke all on function propina_private.turnia_menu_upload_allowed(text) from public,anon;
grant execute on function propina_private.turnia_menu_upload_allowed(text) to authenticated;
create policy turnia_menu_image_insert on storage.objects for insert to authenticated
 with check(bucket_id='turnia-menu-images' and propina_private.turnia_menu_upload_allowed(name));
-- No UPDATE/DELETE grants or policies added. Orphan cleanup is a server maintenance task.
notify pgrst,'reload schema';
