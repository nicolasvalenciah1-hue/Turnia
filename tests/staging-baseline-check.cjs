'use strict';
const {NativeDatabase}=require('./helpers/database.cjs'),fs=require('node:fs'),assert=require('node:assert/strict');
const {buildSchema}=require('../scripts/staging/schema.cjs');
const ref='abcdefghijklmnopqrst',origin='https://'+ref+'.supabase.co';
for(const invalid of ['https://kfaolqnrqlypoyzkejlt.supabase.co','https://nyqbftnnbdqiiipvkixo.supabase.co','https://ugcmnzhgxxomyzlscfjp.supabase.co','https://srxwrfzdkyibbnjtxezk.supabase.co',origin+':5443',origin+'.example',origin+'/test','http://'+ref+'.supabase.co'])assert.throws(()=>buildSchema(invalid));
const baseline=buildSchema(origin);
assert(!baseline.includes('nyqbftnnbdqiiipvkixo')&&!baseline.includes('kfaolqnrqlypoyzkejlt'));
(async()=>{const db=new NativeDatabase();try{
 await db.exec(`create role anon;create role authenticated;create role service_role;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;`);
 const owner=require('node:crypto').randomUUID(),admin=require('node:crypto').randomUUID();
 await db.exec("create schema extensions;create extension pgcrypto with schema extensions;alter table auth.users add column encrypted_password text;");
 await db.query("insert into auth.users(id,email,email_confirmed_at) values($1,'owner@example.test',now()),($2,'admin@example.test',now())",[owner,admin]);
 await db.exec('begin;'+baseline+'commit;');
 await db.exec(fs.readFileSync('scripts/staging/menu-public-schema.sql','utf8'));
 const rid='11111111-1111-4111-8111-111111111111';
 for(const host of [ref,'kfaolqnrqlypoyzkejlt','nyqbftnnbdqiiipvkixo']){
  const photo='https://'+host+'.supabase.co/storage/v1/object/public/turnia-menu-images/'+rid+'/'+rid+'.jpg';
  const check=await db.query('select propina_private.turnia_menu_image_ok($1,$2) allowed',[photo,rid]);
  assert.equal(check.rows[0].allowed,host===ref);
 }
 assert.equal((await db.query("select count(*)::int n from pg_tables where schemaname in ('public','propina_private')")).rows[0].n,30);
 const delivered=require('../docs/release-20261209/candidate-20261215.json').appliedSQL;
 for(const file of delivered)await db.exec(fs.readFileSync(file,'utf8'));
 for(const f of ['20261209040000_turnia_marketing_foundation.sql','20261209050000_turnia_reservations_foundation.sql','20261209140654_release_reservation_hardening.sql','20261209194835_marketing_consent_recovery.sql','20261209195211_marketing_review_console.sql','20261214043000_booking_floor.sql','20261214051000_marketing_dispatch.sql','20261214130000_booking_notifications.sql','20261215150000_booking_reception.sql','20261216213000_booking_request_retries.sql','20261216220000_shared_mail_budget.sql']) {
  const path='supabase/migrations/'+f;
  if(!delivered.includes(path))await db.exec(fs.readFileSync(path,'utf8'));
 }
 assert.equal((await db.query('select count(*)::int n from propina_restaurants')).rows[0].n,0);
 assert.equal((await db.query("select has_table_privilege('anon','propina_private.turnia_marketing_contacts','select') allowed")).rows[0].allowed,false);
 await assert.rejects(()=>db.exec('begin;'+baseline+'commit;'),/empty application schema/);
 await db.exec('rollback');
 await db.exec('set role anon');assert.equal((await db.query("select public.turnia_public_menu(gen_random_uuid()) value")).rows[0].value,null);await db.exec('reset role');
 // Run the additive migration first inside a reversible transaction on existing synthetic data.
 const membershipSQL=fs.readFileSync('supabase/migrations/20261217163000_owner_memberships.sql','utf8');
 await db.exec('begin');
 await db.query("insert into public.propina_restaurants(id,name,owner_id) values($1,'Sede existente',$2)",[rid,owner]);
 await db.query("insert into propina_private.memberships(restaurant_id,starts_at,expires_at,duration_days,payment_status) values($1,now(),now()+interval '30 days',30,'paid')",[rid]);
 await db.query("insert into public.propina_days(restaurant_id,work_date,amount_clp) values($1,current_date,40000)",[rid]);
 const readExisting=async()=> (await db.query("select to_jsonb(m) as membership,to_jsonb(d) as ledger from propina_private.memberships m join public.propina_days d using(restaurant_id)")).rows;
 const before=await readExisting();assert.equal(before.length,1);
 await db.exec(membershipSQL);
 await db.exec(fs.readFileSync('supabase/migrations/20261217174000_membership_requests.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261217190000_plan_review_operations.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261222052000_pilot_access_indexes.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261222214000_private_rpc_implementations.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261223053500_guest_notice_receipts.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261223133000_confirmation_notice.sql','utf8'));
 assert.deepEqual(await readExisting(),before);
 await db.exec('rollback');
 assert.equal((await db.query("select to_regprocedure('public.turnia_issue_trial(text)') is null as gone")).rows[0].gone,true);
 await db.exec(membershipSQL);
 await db.exec(fs.readFileSync('supabase/migrations/20261217174000_membership_requests.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261217190000_plan_review_operations.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261222052000_pilot_access_indexes.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261222214000_private_rpc_implementations.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261223053500_guest_notice_receipts.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261223133000_confirmation_notice.sql','utf8'));
 for(const fn of ['public.propina_membership_context()','public.turnia_owner_mail_usage()']){
   const result=await db.query("select prosecdef,has_function_privilege('anon',oid,'execute') as guest,has_function_privilege('authenticated',oid,'execute') as member,has_function_privilege('service_role',oid,'execute') as service from pg_proc where oid=$1::regprocedure",[fn]);
   assert.deepEqual(result.rows,[{prosecdef:false,guest:false,member:true,service:false}]);
 }
 const preflight=async()=> (await db.query(fs.readFileSync('scripts/check-internal-pilot.sql','utf8'))).rows[0];
 const clean={club_off:true,public_booking_off:true,dispatch_off:true,queues_clear:true,evaluation_off:true,
   payments_off:true,sandbox_identity_clear:true,registration_off:true,checkout_clear:true,unrestricted_audit:true};
 assert.deepEqual(await preflight(),clean);
 await db.exec('begin');
 try{
   await db.query('insert into propina_private.turnia_runtime_flags(sandbox_test_user_id) values($1)',[owner]);
   assert.deepEqual(await preflight(),{...clean,sandbox_identity_clear:false});
   await db.exec('insert into propina_private.turnia_mail_budget(per_minute,per_day,per_31_days,promo_per_day) values(1,1,1,0)');
   assert.deepEqual(await preflight(),{...clean,sandbox_identity_clear:false,dispatch_off:false});
   await db.exec('update propina_private.turnia_runtime_flags set sandbox_test_user_id=null,self_registration_enabled=true');
   assert.deepEqual(await preflight(),{...clean,registration_off:false,dispatch_off:false});
   await db.exec('update propina_private.turnia_runtime_flags set self_registration_enabled=false');
   await db.query("insert into propina_private.turnia_checkout_attempts(user_id,external_reference,price_clp) values($1,'qa-incomplete',5000)",[owner]);
   assert.deepEqual(await preflight(),{...clean,checkout_clear:false,dispatch_off:false});
   await db.exec("update propina_private.turnia_checkout_attempts set status='cancelled' where external_reference='qa-incomplete'");
   assert.deepEqual(await preflight(),{...clean,dispatch_off:false});
   await db.exec('set local role anon');
   await assert.rejects(preflight,{code:'42501'});
 }finally{await db.exec('rollback');}
 assert.deepEqual(await preflight(),clean);
 console.log('PASS internal preflight: ten controls, configured test user, mail budget and restricted role.');
 await require('./helpers/owner-memberships.cjs')(db,owner,admin);
 console.log('PASS empty staging bootstrap: 30 production-shaped tables, 110 function definitions including the anonymous menu reader, ACL/RLS and all release migrations; no production rows or mocked hosted Auth claimed.');
}finally{await db.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
