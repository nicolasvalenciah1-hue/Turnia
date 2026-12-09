-- Manual post-install smoke test. Entire transaction is rolled back.
-- Requires a privileged connection; chooses only a confirmed owner of an active
-- restaurant with NO saved menu. Never edits an existing menu or uploads files.
begin;
set local statement_timeout='15s';
do $$
declare rid uuid; uid uuid;
begin
 select r.id,a.user_id into rid,uid from public.propina_restaurants r
 join public.propina_access a on a.restaurant_id=r.id
 join auth.users u on u.id=a.user_id
 where r.active and r.archived_at is null and a.active and a.role='owner'
 and u.email_confirmed_at is not null
 and not exists(select 1 from propina_private.turnia_worker_teams t where t.restaurant_id=r.id)
 and not exists(select 1 from propina_private.turnia_menus m where m.restaurant_id=r.id)
 order by r.id limit 1;
 if rid is null then raise exception 'No eligible empty menu: skip this test.'; end if;
 perform set_config('turnia_test.rid',rid::text,true);
 perform set_config('turnia_test.owner',uid::text,true);
 perform set_config('request.jwt.claim.sub',uid::text,true);
 perform set_config('turnia_test.document',jsonb_build_object(
  'name','Carta de prueba temporal','intro','','footer','','accent','#167566','logo','',
  'categories',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'name','Prueba','visible',true,
   'items',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),'name','Producto de prueba',
    'description','','price',100,'visible',true,'available',true,'image','')))))::text,true);
end $$;
set local role authenticated;
do $$declare s jsonb;begin
 s:=public.turnia_menu_save(current_setting('turnia_test.rid')::uuid,current_setting('turnia_test.document')::jsonb,0,'draft');
 if (s->>'revision')::int<>1 or (s->>'published')::boolean then raise exception 'Draft state incorrect'; end if;
 perform set_config('turnia_test.code',s->>'public_code',true);
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub','',true);end $$;
set local role anon;
do $$begin
 if public.turnia_public_menu(current_setting('turnia_test.code')::uuid) is not null then raise exception 'Draft exposed'; end if;
 if has_schema_privilege(current_user,'propina_private','USAGE') then raise exception 'Private schema exposed'; end if;
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub',current_setting('turnia_test.owner'),true);end $$;
set local role authenticated;
do $$declare s jsonb;begin
 s:=public.turnia_menu_save(current_setting('turnia_test.rid')::uuid,current_setting('turnia_test.document')::jsonb,1,'publish');
 if not (s->>'published')::boolean or s->>'public_code'<>current_setting('turnia_test.code') then raise exception 'Publish failed or code changed'; end if;
 perform set_config('turnia_test.document',jsonb_set(current_setting('turnia_test.document')::jsonb,'{categories,0,items,0,price}','200')::text,true);
 perform public.turnia_menu_save(current_setting('turnia_test.rid')::uuid,current_setting('turnia_test.document')::jsonb,2,'draft');
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub','',true);end $$;
set local role anon;
do $$declare p jsonb;begin
 p:=public.turnia_public_menu(current_setting('turnia_test.code')::uuid);
 if (p#>>'{categories,0,items,0,price}')::int is distinct from 100 then raise exception 'New draft leaked into published version'; end if;
 if p ? 'restaurant_id' or p ? 'draft' then raise exception 'Private metadata exposed'; end if;
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub',current_setting('turnia_test.owner'),true);end $$;
set local role authenticated;
do $$begin
 perform public.turnia_menu_save(current_setting('turnia_test.rid')::uuid,current_setting('turnia_test.document')::jsonb,3,'publish');
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub','',true);end $$;
set local role anon;
do $$begin
 if (public.turnia_public_menu(current_setting('turnia_test.code')::uuid)#>>'{categories,0,items,0,price}')::int is distinct from 200 then raise exception 'Published price not updated'; end if;
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub',current_setting('turnia_test.owner'),true);end $$;
set local role authenticated;
do $$begin
 perform public.turnia_menu_save(current_setting('turnia_test.rid')::uuid,null,4,'unpublish');
end $$;
reset role;
do $$begin perform set_config('request.jwt.claim.sub','',true);end $$;
set local role anon;
do $$begin
 if public.turnia_public_menu(current_setting('turnia_test.code')::uuid) is not null then raise exception 'Paused menu still visible'; end if;
end $$;
select 'PASS: private draft, published snapshot, draft isolation, updated price, stable code, pause; transaction rolled back' as result;
rollback;
