-- Optional subcategories. Existing menu snapshots and permanent QR codes are preserved.
create or replace function propina_private.turnia_validate_menu(doc jsonb,rid uuid)
returns jsonb language plpgsql set search_path='' as $$
declare cat jsonb; item jsonb; cats jsonb:='[]'; items jsonb; ids text[]:='{}'; ident text; total integer:=0; sub jsonb; subs jsonb; subids text[]; subid text;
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
  subs:='[]';subids:='{}';
  if cat ? 'subcategories' and jsonb_typeof(cat->'subcategories') is distinct from 'array' then
   raise exception 'Subcategorías inválidas.';
  end if;
  if jsonb_array_length(coalesce(cat->'subcategories','[]'::jsonb))>20 then raise exception 'Máximo 20 subcategorías por categoría.';end if;
  for sub in select value from jsonb_array_elements(coalesce(cat->'subcategories','[]'::jsonb)) loop
   if jsonb_typeof(sub) is distinct from 'object' or jsonb_typeof(sub->'id') is distinct from 'string'
    or jsonb_typeof(sub->'name') is distinct from 'string' or length(btrim(sub->>'name')) not between 1 and 70 then
    raise exception 'Revisa el nombre de cada subcategoría.';
   end if;
   ident:=((sub->>'id')::uuid)::text;
   if ident=any(ids) then raise exception 'Identificador repetido.';end if;
   ids:=array_append(ids,ident);subids:=array_append(subids,ident);
   subs:=subs||jsonb_build_array(jsonb_build_object('id',ident,'name',btrim(sub->>'name')));
  end loop;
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
   subid:='';
   if item ? 'subcategory_id' then
    if jsonb_typeof(item->'subcategory_id') is distinct from 'string' then raise exception 'Subcategoría de producto inválida.';end if;
    if item->>'subcategory_id'<>'' then
     subid:=((item->>'subcategory_id')::uuid)::text;
     if not subid=any(subids) then raise exception 'La subcategoría no pertenece a esta categoría.';end if;
    end if;
   end if;
   -- Explicit allowlist: private fields/extra keys can never enter the public document.
   items:=items||jsonb_build_array(jsonb_build_object('id',ident,'name',btrim(item->>'name'),
    'description',btrim(item->>'description'),'price',(item->>'price')::bigint,
    'available',(item->>'available')::boolean,'visible',(item->>'visible')::boolean,'image',item->>'image','subcategory_id',subid));
  end loop;
  cats:=cats||jsonb_build_array(jsonb_build_object('id',cat->>'id','name',btrim(cat->>'name'),'visible',(cat->>'visible')::boolean,'items',items,'subcategories',subs));
 end loop;
 return jsonb_build_object('name',btrim(doc->>'name'),'intro',btrim(doc->>'intro'),'footer',btrim(doc->>'footer'),
 'accent',lower(doc->>'accent'),'logo',doc->>'logo','categories',cats);
end $$;

create or replace function turnia_menu_public.read_menu(code uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select (m.published-'categories') || jsonb_build_object('categories',
  coalesce((select jsonb_agg((c.value-'items'-'visible')||jsonb_build_object('subcategories',
   (select coalesce(jsonb_agg(s.value order by s.ord),'[]'::jsonb)
    from jsonb_array_elements(coalesce(c.value->'subcategories','[]'::jsonb)) with ordinality s(value,ord)
    where exists(select 1 from jsonb_array_elements(c.value->'items') p where (p->>'visible')::boolean and p->>'subcategory_id'=s.value->>'id')),
   'items',
   (select coalesce(jsonb_agg(i.value-'visible' order by i.ord),'[]') from jsonb_array_elements(c.value->'items') with ordinality i(value,ord) where (i.value->>'visible')::boolean)) order by c.ord)
   from jsonb_array_elements(m.published->'categories') with ordinality c(value,ord)
   where (c.value->>'visible')::boolean and exists(select 1 from jsonb_array_elements(c.value->'items') i where (i->>'visible')::boolean)),'[]'))
 from propina_private.turnia_menus m join public.propina_restaurants r on r.id=m.restaurant_id
 where m.public_code=code and m.published is not null and r.active and r.archived_at is null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id);
$$;
