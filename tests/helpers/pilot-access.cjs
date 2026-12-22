'use strict';
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');

module.exports=async function pilotAccess({db,login,val,denied,a,limited,guest,rid}) {
 const expected=[
  'propina_create_restaurant_with_profile','propina_restaurant_business_profile',
  'propina_update_restaurant_business_profile','turnia_create_worker_team',
  'turnia_delete_unused_area','turnia_is_worker_team','turnia_notifications_access',
  'turnia_owner_support_notification_overview','turnia_sandbox_checkout_available',
  'turnia_sandbox_preflight_allowed'
 ];
 const exposed=await db.query(`select proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.prosecdef and
  (has_function_privilege('authenticated',p.oid,'EXECUTE') or has_function_privilege('anon',p.oid,'EXECUTE'))`);
 assert.deepEqual(exposed.rows,[]);
 const pairs=await db.query(`select p.proname, n.nspname, p.prosecdef, p.proconfig,
   pg_get_function_arguments(p.oid) args,pg_get_function_result(p.oid) result,p.provolatile,
   has_function_privilege('anon',p.oid,'EXECUTE') as anonymous,
   has_function_privilege('authenticated',p.oid,'EXECUTE') as member,
   has_function_privilege('service_role',p.oid,'EXECUTE') as service
   from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname in ('public','propina_private') and p.proname in (select jsonb_array_elements_text($1::jsonb))`,[expected]);
 for(const name of expected){
   const rows=pairs.rows.filter(x=>x.proname===name);
   assert.equal(rows.length,2,name);
   const api=rows.find(x=>x.nspname==='public');
   assert.ok(api && !api.prosecdef && api.member && api.service && !api.anonymous,name);
   assert.ok(api.proconfig.includes('search_path=""'),name);
   assert.deepEqual(rows.find(x=>x.nspname==='propina_private'),
     {...api,nspname:'propina_private',prosecdef:true},name);
 }
 const worker=randomUUID();
 await db.query(`insert into auth.users(id,email,raw_user_meta_data)
   values($1,'companion@example.test',$2)`,[worker,{turnia_team_setup:'v1',turnia_team_name:'Equipo QA',display_name:'Ana QA'}]);
 const outside=await login(worker);
 const team=()=>val(outside,"select public.turnia_create_worker_team('Equipo QA') value");
 const create=()=>val(outside,"select public.propina_create_restaurant_with_profile('Local QA',$1) value",
   [{city:'Copiapó',region:'Atacama',phone:'+56912345678'}]);
 await denied(team);await denied(create);
 await db.query('update auth.users set email_confirmed_at=now() where id=$1',[worker]);
 await assert.rejects(create,/Necesitas autorización/);
 const own=await team();
 assert.equal(await team(),own);
 const isTeam=c=>val(c,'select public.turnia_is_worker_team($1) value',[own]);
 assert.equal(await isTeam(outside),true);assert.equal(await isTeam(guest),false);
 const area=await val(db,'select id value from public.propina_areas where restaurant_id=$1',[own]);
 const remove=c=>val(c,'select public.turnia_delete_unused_area($1) value',[area]);
 await denied(()=>remove(guest));
 await assert.rejects(()=>remove(outside),/Conserva al menos un área/);

 const profile=c=>val(c,'select public.propina_restaurant_business_profile($1) value',[rid]);
 const before=await profile(guest);
 for(const c of [outside,limited]){
   await denied(()=>profile(c));
   await denied(()=>val(c,"select public.propina_update_restaurant_business_profile($1,'Cambio QA','{}') value",[rid]));
 }
 assert.deepEqual(await profile(guest),before);
 const access=c=>val(c,'select public.turnia_notifications_access() value');
 const overview=c=>val(c,'select public.turnia_owner_support_notification_overview() value');
 for(const c of [outside,limited,guest,a]){
   assert.equal(await access(c),c===a);
   if(c===a)assert.ok(await overview(c));
   else await denied(()=>overview(c));
   assert.equal(await val(c,'select public.turnia_sandbox_checkout_available() value'),false);
   assert.equal(await val(c,'select public.turnia_sandbox_preflight_allowed() value'),false);
 }
 console.log('PASS PostgreSQL: 10 invoker wrappers with matching private permissions, team isolation, business profile, areas, notification delegation and disabled checkout.');
};
