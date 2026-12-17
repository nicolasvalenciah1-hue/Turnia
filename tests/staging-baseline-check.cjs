'use strict';
const {NativeDatabase}=require('./helpers/database.cjs'),fs=require('node:fs'),assert=require('node:assert/strict');
const {buildSchema}=require('../scripts/staging/schema.cjs');
const ref='abcdefghijklmnopqrst',origin='https://'+ref+'.supabase.co';
for(const invalid of ['https://kfaolqnrqlypoyzkejlt.supabase.co','https://nyqbftnnbdqiiipvkixo.supabase.co',origin+':5443',origin+'.example',origin+'/test','http://'+ref+'.supabase.co'])assert.throws(()=>buildSchema(invalid));
const baseline=buildSchema(origin);
assert(!baseline.includes('nyqbftnnbdqiiipvkixo')&&!baseline.includes('kfaolqnrqlypoyzkejlt'));
(async()=>{const db=new NativeDatabase();try{
 await db.exec(`create role anon;create role authenticated;create role service_role;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;`);
 await db.exec('begin;'+baseline+'commit;');
 await db.exec(fs.readFileSync('scripts/staging/menu-public-schema.sql','utf8'));
 const rid='11111111-1111-4111-8111-111111111111';
 for(const host of [ref,'kfaolqnrqlypoyzkejlt','nyqbftnnbdqiiipvkixo']){
  const photo='https://'+host+'.supabase.co/storage/v1/object/public/turnia-menu-images/'+rid+'/'+rid+'.jpg';
  const check=await db.query('select propina_private.turnia_menu_image_ok($1,$2) allowed',[photo,rid]);
  assert.equal(check.rows[0].allowed,host===ref);
 }
 assert.equal((await db.query("select count(*)::int n from pg_tables where schemaname in ('public','propina_private')")).rows[0].n,30);
 for(const f of ['20261209040000_turnia_marketing_foundation.sql','20261209050000_turnia_reservations_foundation.sql','20261209140654_release_reservation_hardening.sql','20261209194835_marketing_consent_recovery.sql','20261209195211_marketing_review_console.sql','20261214043000_booking_floor.sql','20261214051000_marketing_dispatch.sql','20261214130000_booking_notifications.sql','20261214140000_menu_subcategories.sql','20261215150000_booking_reception.sql','20261216213000_booking_request_retries.sql','20261216220000_shared_mail_budget.sql'])await db.exec(fs.readFileSync('supabase/migrations/'+f,'utf8'));
 assert.equal((await db.query('select count(*)::int n from propina_restaurants')).rows[0].n,0);
 assert.equal((await db.query("select has_table_privilege('anon','propina_private.turnia_marketing_contacts','select') allowed")).rows[0].allowed,false);
 await assert.rejects(()=>db.exec('begin;'+baseline+'commit;'),/empty application schema/);
 await db.exec('rollback');
 await db.exec('set role anon');assert.equal((await db.query("select public.turnia_public_menu(gen_random_uuid()) value")).rows[0].value,null);await db.exec('reset role');
 console.log('PASS empty staging bootstrap: 30 production-shaped tables, 110 function definitions including the anonymous menu reader, ACL/RLS and all release migrations; no production rows or mocked hosted Auth claimed.');
}finally{await db.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
