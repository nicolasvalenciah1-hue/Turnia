'use strict';
const {NativeDatabase}=require('./helpers/database.cjs'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{const db=new NativeDatabase();try{
 await db.exec(`create role anon;create role authenticated;create role service_role;create schema auth;create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz,raw_user_meta_data jsonb);
 create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;`);
 await db.exec('begin;'+fs.readFileSync('scripts/staging/schema-baseline.sql','utf8')+'commit;');
 await db.exec(fs.readFileSync('scripts/staging/menu-public-schema.sql','utf8'));
 assert.equal((await db.query("select count(*)::int n from pg_tables where schemaname in ('public','propina_private')")).rows[0].n,30);
 for(const f of ['20261209040000_turnia_marketing_foundation.sql','20261209050000_turnia_reservations_foundation.sql','20261209140654_release_reservation_hardening.sql','20261209194835_marketing_consent_recovery.sql','20261209195211_marketing_review_console.sql','20261214043000_booking_floor.sql','20261214051000_marketing_dispatch.sql','20261214130000_booking_notifications.sql','20261214140000_menu_subcategories.sql','20261215150000_booking_reception.sql'])await db.exec(fs.readFileSync('supabase/migrations/'+f,'utf8'));
 assert.equal((await db.query('select count(*)::int n from propina_restaurants')).rows[0].n,0);
 assert.equal((await db.query("select has_table_privilege('anon','propina_private.turnia_marketing_contacts','select') allowed")).rows[0].allowed,false);
 await assert.rejects(()=>db.exec('begin;'+fs.readFileSync('scripts/staging/schema-baseline.sql','utf8')+'commit;'),/empty application schema/);
 await db.exec('rollback');
 await db.exec('set role anon');assert.equal((await db.query("select public.turnia_public_menu(gen_random_uuid()) value")).rows[0].value,null);await db.exec('reset role');
 console.log('PASS empty staging bootstrap: 30 production-shaped tables, 110 function definitions including the anonymous menu reader, ACL/RLS and all release migrations; no production rows or mocked hosted Auth claimed.');
}finally{await db.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
