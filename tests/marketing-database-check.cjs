const {PGlite}=require('@electric-sql/pglite');
const assert=require('node:assert/strict'),fs=require('node:fs'),{randomUUID:uuid}=require('node:crypto');
(async()=>{
 const db=new PGlite();
 try {
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 await db.exec("create role service_role; create table propina_private.turnia_worker_teams(restaurant_id uuid); create table propina_private.turnia_menus(restaurant_id uuid primary key,public_code uuid unique,published jsonb); create function propina_private.turnia_can_manage_menu(rid uuid) returns boolean language sql stable security definer set search_path='' as $ select exists(select 1 from public.propina_restaurants where id=rid and owner_id=auth.uid() and active and archived_at is null) $;");
 await db.exec(fs.readFileSync('supabase/migrations/20261209040000_turnia_marketing_foundation.sql','utf8'));
 const owner=uuid(),other=uuid(),r1=uuid(),r2=uuid();
 await db.query('insert into auth.users values($1,$2)',[owner,new Date().toISOString()]);
 await db.query('insert into auth.users values($1,$2)',[other,new Date().toISOString()]);
 for(const [r,u] of [[r1,owner],[r2,other]])await db.query('insert into propina_restaurants(id,owner_id,name) values($1,$2,$3)',[r,u,'Prueba']);
 await db.query('insert into propina_private.turnia_marketing_settings(restaurant_id) values($1)',[r1]);
 assert.equal((await db.query('select enabled from propina_private.turnia_marketing_settings')).rows[0].enabled,false);
 await assert.rejects(()=>db.query('update propina_private.turnia_marketing_settings set enabled=true'),/check constraint/);
 const code=uuid();
 await db.query("insert into propina_private.turnia_menus values($1,$2,'{}'::jsonb)",[r1,code]);
 assert.equal((await db.query('select turnia_marketing_config($1) cfg',[code])).rows[0].cfg,null);
 await db.query("update propina_private.turnia_marketing_settings set enabled=true,privacy_url='https://example.test/privacy',consent_version='test-v1',captcha_site_key='test-site-key' where restaurant_id=$1",[r1]);
 assert.equal((await db.query('select turnia_marketing_config($1) cfg',[code])).rows[0].cfg.consent_version,'test-v1');
 const request=(consent,version='test-v1')=>db.query("select turnia_marketing_request($1,'Cliente',' NEW@example.test ',2::smallint,28::smallint,$2,$3) ok",[code,consent,version]);
 await db.exec('set role anon');await assert.rejects(()=>request(true),/permission denied/);await db.exec('reset role');
 await db.exec('grant usage on schema public to service_role; set role service_role');
 assert.equal((await request(false)).rows[0].ok,false);
 assert.equal((await request(true,'stale')).rows[0].ok,false);
 assert.equal((await request(true)).rows[0].ok,true);
 assert.equal((await request(true)).rows[0].ok,true);
 await db.exec('reset role');
 assert.equal((await db.query("select count(*)::int n from propina_private.turnia_marketing_contacts where email='new@example.test'")).rows[0].n,1);
 assert.equal((await db.query('select count(*)::int n from propina_private.turnia_marketing_consent_events')).rows[0].n,1);
 const insert=(r,email,month,day)=>db.query("insert into propina_private.turnia_marketing_contacts(restaurant_id,name,email,birthday_month,birthday_day,consent_version) values($1,'Prueba',$2,$3,$4,'test-v1') returning id,status",[r,email,month,day]);
 const c=(await insert(r1,'test@example.test',2,29)).rows[0];
 assert.equal(c.status,'pending');
 await assert.rejects(()=>insert(r1,'test@example.test',2,29),/unique constraint/);
 await insert(r2,'test@example.test',2,29);
 await assert.rejects(()=>insert(r1,'invalid@example.test',2,30),/check constraint/);
 await assert.rejects(()=>db.query("update propina_private.turnia_marketing_contacts set status='subscribed' where id=$1",[c.id]),/check constraint/);
 await assert.rejects(()=>db.query("insert into propina_private.turnia_marketing_tokens(token_hash,restaurant_id,contact_id,purpose,expires_at) values($1,$2,$3,'confirm',now()+interval '1 day')",['a'.repeat(64),r2,c.id]),/foreign key constraint/);
 for(const role of ['anon','authenticated']){
   await db.exec('set role '+role);
   await assert.rejects(()=>db.query('select * from propina_private.turnia_marketing_contacts'),/permission denied/);
   await db.exec('reset role');
 }
 await db.query("select set_config('request.jwt.claim.sub',$1,false)",[owner]);
 await db.exec('set role authenticated');
 const read=(r=r1,q='',status='all',page=0)=>db.query('select turnia_marketing_admin($1,$2,$3,$4) result',[r,q,status,page]);
 const data=(await read()).rows[0].result;
 assert.equal(data.counts.total,2);assert.equal(data.counts.subscribed,0);
 assert.equal((await read(r1,'new')).rows[0].result.total_filtered,1);
 await assert.rejects(()=>read(r2),/Sin permiso/);
 await assert.rejects(()=>db.query('select turnia_marketing_save($1,15,5,false)',[r2]),/Sin permiso/);
 await db.query('select turnia_marketing_save($1,15,5,true)',[r1]);
 assert.equal((await read()).rows[0].result.settings.birthday_discount_percent,15);
 assert.equal((await read()).rows[0].result.settings.enabled,false);
 await db.exec('reset role');
 await db.exec('set role anon');await assert.rejects(()=>read(),/permission denied/);await db.exec('reset role');
 console.log('PASS marketing foundation: disabled by default, consent state, tenant uniqueness, valid birthday, cross-tenant token rejection, private access.');
 }finally{await db.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
