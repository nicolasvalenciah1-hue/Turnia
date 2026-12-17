'use strict';
const {PGlite}=require('./helpers/database.cjs'),fs=require('node:fs'),assert=require('node:assert/strict'),{randomUUID:uuid,randomBytes}=require('node:crypto');
(async()=>{
 const db=new PGlite();
 try {
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 await db.exec(`create role service_role; grant usage on schema public to service_role;
 create table propina_private.turnia_worker_teams(restaurant_id uuid);
 create table propina_private.turnia_menus(restaurant_id uuid primary key,public_code uuid unique,published jsonb);
 create function propina_private.turnia_can_manage_menu(rid uuid) returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.propina_restaurants where id=rid and owner_id=auth.uid() and active and archived_at is null) $$;`);
 for(const file of ['20261209040000_turnia_marketing_foundation.sql','20261209194835_marketing_consent_recovery.sql','20261209195211_marketing_review_console.sql'])await db.exec(fs.readFileSync('supabase/migrations/'+file,'utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261214051000_marketing_dispatch.sql','utf8'));
 await db.exec("insert into propina_private.turnia_mail_budget(per_minute,per_day,per_31_days,promo_per_day) values(50,100,500,80)");
 const owner=uuid(),r=uuid(),r2=uuid(),code=uuid(),code2=uuid();
 await db.query('insert into auth.users values($1,now())',[owner]);
 for(const [rid,menuCode] of [[r,code],[r2,code2]]){
  await db.query("insert into propina_restaurants(id,owner_id,name) values($1,$2,'Local sintético')",[rid,owner]);
  await db.query("insert into propina_private.turnia_menus values($1,$2,'{}')",[rid,menuCode]);
  await db.query("insert into propina_private.turnia_marketing_settings(restaurant_id,enabled,privacy_url,consent_version,captcha_site_key) values($1,true,'https://example.test/privacy','v1','synthetic-captcha')",[rid]);
 }
 const value=async(sql,args)=>(await db.query(sql,args)).rows[0].v;
 const hash=()=>randomBytes(32).toString('hex');
 const signup=async(email='recovery@example.test',c=code,name='Original')=>{
  await db.exec('set role service_role');
  try{return await value("select turnia_marketing_request($1,$2,$3,null::smallint,null::smallint,true,'v1') v",[c,name,email]);}finally{await db.exec('reset role');}
 };
 const contact=()=>value("select to_jsonb(c) v from propina_private.turnia_marketing_contacts c where restaurant_id=$1 and email='recovery@example.test'",[r]);
 const events=()=>value("select count(*)::int v from propina_private.turnia_marketing_consent_events where contact_id=$1 and event_type='requested'",[cid]);
 const cooldown=()=>db.query("update propina_private.turnia_marketing_contacts set consent_requested_at=now()-interval '11 minutes' where id=$1",[cid]);
 const consume=(token,action)=>value('select turnia_marketing_consume($1,$2) v',[token,action]);
 const claim=()=>value('select turnia_confirmation_claim() v');
 async function prepare(job){const tokens={confirm:hash(),unsubscribe:hash()};assert.equal(await value('select turnia_confirmation_prepare($1,$2,$3,$4) v',[job.contact_id,job.attempt_id,tokens.confirm,tokens.unsubscribe]),true);return tokens;}
 const finish=(job,state,id)=>value('select turnia_confirmation_finish($1,$2,$3,$4,null) v',[job.contact_id,job.attempt_id,state,id]);
 assert.equal(await signup(),true);const cid=(await contact()).id;
 const initial=await claim(),old=await prepare(initial);assert.equal(await finish(initial,'accepted','provider-old'),true);
 await cooldown();assert.equal(await signup(),true);assert.equal(await events(),1,'A valid link is not replaced by repeated public requests');
 // Expired accepted link: explicit signup queues one new request, keeps old opt-out and provider history.
 await db.query("update propina_private.turnia_marketing_tokens set created_at=now()-interval '3 days',expires_at=now()-interval '1 hour' where token_hash=$1",[old.confirm]);
 await signup('recovery@example.test',code,'Unverified overwrite');
 assert.equal(await events(),2);assert.equal((await contact()).name,'Original');assert.equal((await contact()).status,'pending');
 assert.equal(await value('select count(*)::int v from propina_private.turnia_confirmation_history'),1);
 assert.equal(await consume(old.confirm,'confirm'),false);
 for(let i=0;i<4;i++)await signup();assert.equal(await events(),2,'A queued request is deduplicated');
 const recovered=await claim(),fresh=await prepare(recovered);assert.notEqual(recovered.attempt_id,initial.attempt_id);
 assert.equal(await finish(initial,'failed',null),false,'Stale worker cannot finish a new attempt');
 assert.equal(await finish(recovered,'accepted','provider-fresh'),true);
 assert.equal(await consume(fresh.confirm,'confirm'),true);assert.equal((await contact()).status,'subscribed');
 assert.equal(await consume(old.unsubscribe,'unsubscribe'),true,'Original unsubscribe remains valid');
 assert.equal(await consume(fresh.confirm,'confirm'),false,'Used confirm cannot undo opt-out');
 await cooldown();await signup();assert.equal(await events(),3);assert.equal((await contact()).status,'pending','Rejoining still requires a fresh verification');
 const rejoin=await claim(),rejoinTokens=await prepare(rejoin);await finish(rejoin,'accepted','provider-rejoin');
 assert.equal(await consume(fresh.confirm,'confirm'),false);assert.equal(await consume(rejoinTokens.confirm,'confirm'),true);
 assert.equal(await consume(rejoinTokens.unsubscribe,'unsubscribe'),true);
 await cooldown();await signup();assert.equal(await events(),3,'At most 3 explicit requests per rolling day');assert.equal((await contact()).status,'unsubscribed');
 // A late bounce from an archived attempt must still suppress all future sends.
 assert.equal(await value("select turnia_delivery_record('late-bounce','provider-old','bounced',now()) v"),'recorded');
 assert((await contact()).mail_suppressed_at);
 await db.query("update propina_private.turnia_marketing_consent_events set occurred_at=now()-interval '2 days' where contact_id=$1",[cid]);
 await signup();assert.equal((await contact()).status,'unsubscribed');assert.equal(await events(),3);
 // Tenant separation: the same email in another restaurant starts with separate consent.
 await signup('recovery@example.test',code2);assert.equal(await value('select count(*)::int v from propina_private.turnia_marketing_contacts'),2);
 assert.equal(await value('select count(*)::int v from propina_private.turnia_marketing_contacts where restaurant_id=$1 and status=\'pending\'',[r2]),1);
 // Failure recovery retains the provider error and never resets a processing/uncertain attempt.
 await signup('failed@example.test');let job=await claim(); // Earlier second-restaurant request may be first.
 if(job.restaurant_id===r2){await prepare(job);await finish(job,'accepted','provider-r2');job=await claim();}
 assert.equal(job.email,'failed@example.test');await prepare(job);await finish(job,'failed',null);
 await db.query("update propina_private.turnia_marketing_contacts set consent_requested_at=now()-interval '11 minutes' where id=$1",[job.contact_id]);
 await signup('failed@example.test');let retry=await claim();assert.equal(retry.contact_id,job.contact_id);await prepare(retry);
 await signup('failed@example.test');assert.equal(await value('select status v from propina_private.turnia_marketing_confirmation_queue where contact_id=$1',[job.contact_id]),'processing');
 await finish(retry,'uncertain',null);await signup('failed@example.test');assert.equal(await value('select status v from propina_private.turnia_marketing_confirmation_queue where contact_id=$1',[job.contact_id]),'uncertain');
 // Capacity allows pending recovery but refuses reactivation/new contacts without revealing identity.
 await db.query("insert into propina_private.turnia_marketing_entitlements(restaurant_id,plan_code,plan_version,valid_from,valid_until) values($1,'pilot',1,now()-interval '1 day',now()+interval '1 day')",[r]);
 await db.query('update propina_private.turnia_marketing_plan_catalog set contact_limit=1 where plan_code=\'pilot\'');
 await db.query('update propina_private.turnia_marketing_settings set plan_enforcement=true where restaurant_id=$1',[r]);
 const count=await value('select count(*)::int v from propina_private.turnia_marketing_contacts where restaurant_id=$1',[r]);
 assert.equal(await signup('over-quota@example.test'),true);assert.equal(await value('select count(*)::int v from propina_private.turnia_marketing_contacts where restaurant_id=$1',[r]),count);
 await db.query("select set_config('request.jwt.claim.sub',$1,false)",[owner]);await db.exec('set role authenticated');
 const summary=await value('select turnia_confirmation_summary($1) v',[r]);assert.equal(summary.accepted,3);assert.equal(summary.failed,1);assert.equal(summary.uncertain,1);
 await assert.rejects(()=>db.query('select * from propina_private.turnia_confirmation_attempts'),/permission denied/);
 await assert.rejects(()=>db.query('select turnia_confirmation_claim()'),/permission denied/);
 await db.exec('reset role');await db.exec('set role anon');await assert.rejects(()=>db.query('select * from propina_private.turnia_confirmation_history'),/permission denied/);await db.exec('reset role');
 if(typeof db.connection==='function'){
  await db.query('update propina_private.turnia_marketing_settings set plan_enforcement=false where restaurant_id=$1',[r]);
  const one=await db.connection(),two=await db.connection();
  try{
   for(const c of [one,two])await c.query('set role service_role');
   const register=c=>c.query("select turnia_marketing_request($1,'Concurrent','race@example.test',null::smallint,null::smallint,true,'v1')",[code]);
   await Promise.all([register(one),register(two)]);
   assert.equal(await value("select count(*)::int v from propina_private.turnia_marketing_consent_events e join propina_private.turnia_marketing_contacts c on c.id=e.contact_id where c.email='race@example.test'"),1,'Concurrent requests create only one consent event');
  }finally{await one.end();await two.end();}
 }
 console.log('PASS consent recovery: expired/failed links, explicit rejoin, rate limits, identity preservation, tenant isolation, archived attempts/late bounces and stale worker rejection. Synthetic data only.');
 }finally{await db.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
