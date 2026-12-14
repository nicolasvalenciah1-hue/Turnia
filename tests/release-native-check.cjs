'use strict';
const {NativeDatabase}=require('./helpers/database.cjs'),fs=require('node:fs'),assert=require('node:assert/strict'),{randomUUID:uuid}=require('node:crypto');
(async()=>{
 const db=new NativeDatabase();const connections=[];
 try{
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 await db.exec(`create role service_role;grant usage on schema public to service_role;
 create schema storage;grant usage on schema storage to authenticated;
 create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
 create table storage.objects(id uuid default gen_random_uuid(),bucket_id text,name text);alter table storage.objects enable row level security;grant insert,select,update,delete on storage.objects to authenticated;
 create table propina_private.turnia_worker_teams(restaurant_id uuid);`);
 for(const f of ['20261013212424_special_tips_atomic_closure.sql','20261127230632_turnia_digital_menu.sql','20261209040000_turnia_marketing_foundation.sql','20261209050000_turnia_reservations_foundation.sql','20261209140654_release_reservation_hardening.sql','20261209194835_marketing_consent_recovery.sql','20261209195211_marketing_review_console.sql','20261214043000_booking_floor.sql'])await db.exec(fs.readFileSync('supabase/migrations/'+f,'utf8'));
 const owner=uuid(),admin=uuid(),viewer=uuid(),other=uuid(),r=uuid(),r2=uuid();
 for(const id of [owner,admin,viewer,other])await db.query('insert into auth.users values($1,now())',[id]);
 for(const [rid,uid] of [[r,owner],[r2,other]])await db.query("insert into propina_restaurants(id,owner_id,name) values($1,$2,'Sintético')",[rid,uid]);
 for(const [rid,uid,role] of [[r,owner,'owner'],[r,admin,'admin'],[r,viewer,'viewer'],[r2,other,'owner']])await db.query('insert into propina_access(restaurant_id,user_id,role) values($1,$2,$3)',[rid,uid,role]);
 const login=async(uid)=>{const c=await db.connection();connections.push(c);await c.query("select set_config('request.jwt.claim.sub',$1,false)",[uid]);await c.query('set role authenticated');return c;};
 const a=await login(owner),b=await login(admin),v=await login(viewer),o=await login(other);
 const val=async(c,sql,args)=>(await c.query(sql,args)).rows[0].value;
 await assert.rejects(()=>val(v,'select turnia_booking_day($1,current_date) value',[r]),/Sin permiso/);
 await assert.rejects(()=>val(o,"select turnia_marketing_admin($1,'','all',0) value",[r]),/Sin permiso/);
 // Real menu authorization: admins need membership, not just owner_id in a stub.
 assert.equal((await val(b,'select turnia_menu_admin($1) value',[r])).revision,0);
 const room=await val(a,"select turnia_booking_room_save($1,null,'Salón',true) value",[r]);
 const table=await val(a,"select turnia_booking_table_save($1,null,$2,'Mesa 1',4,true) value",[r,room]);
 const adjacent=await val(a,"select turnia_booking_table_save($1,null,$2,'Mesa 2',2,true) value",[r,room]);
 const move=(client,id,revision,slot)=>val(client,'select turnia_floor_move($1,$2,$3,$4,$5) value',[r,room,id,revision,slot]);
 await assert.rejects(()=>move(v,table,0,1),/Sin permiso/);
 await assert.rejects(()=>move(o,table,0,1),/Sin permiso/);
 await assert.rejects(()=>move(a,table,0,145),/inválida/);
 const race=await Promise.allSettled([move(a,table,0,3),move(b,adjacent,0,3)]);
 assert.equal(race.filter(x=>x.status==='fulfilled').length,1);
 assert.match(race.find(x=>x.status==='rejected').reason.message,/ocupa/);
 const winner=race[0].status==='fulfilled'?table:adjacent;
 await assert.rejects(()=>move(a,winner,0,2),/desactualizada/);
 assert.equal(await move(b,winner,1,null),2);
 await val(a,"select turnia_booking_table_save($1,$2,$3,'Mesa 2',2,false) value",[r,adjacent,room]);
 const placed=await move(a,table,winner===table?2:0,8);
 const side=await val(a,"select turnia_booking_room_save($1,null,'Terraza',true) value",[r]);
 await val(a,"select turnia_booking_table_save($1,$2,$3,'Mesa 1',4,true) value",[r,table,side]);
 const moved=(await val(a,'select turnia_booking_day($1,current_date) value',[r])).tables.find(t=>t.id===table);
 assert.equal(moved.floor_slot,null);assert.equal(moved.floor_revision,placed+1);
 await val(a,"select turnia_booking_table_save($1,$2,$3,'Mesa 1',4,true) value",[r,table,room]);
 await assert.rejects(()=>move(a,table,placed,8),/desactualizada/);
 assert.equal(await val(a,"select has_function_privilege('anon','public.turnia_floor_move(uuid,uuid,uuid,integer,integer)','execute') value"),false);
 const day=await val(a,"select to_char((now() at time zone 'America/Santiago')::date+2,'YYYY-MM-DD') value");
 const doc={table_ids:[table],guest_name:'Persona sintética',guest_contact:'test@example.test',party_size:2,local_start:day+'T19:00',duration_minutes:90,source:'manual',status:'confirmed',note:''};
 const save=(c,request=uuid(),d=doc)=>val(c,'select turnia_booking_save($1,null,0,$2,$3) value',[r,request,d]);
 // First transaction keeps the tenant lock; second connection must wait, then recheck.
 await a.query('begin');const first=await save(a);let settled=false;
 const pending=save(b).then(value=>({value}),error=>({error})).finally(()=>{settled=true;});
 await new Promise(resolve=>setTimeout(resolve,100));assert.equal(settled,false,'Competing transaction waits');
 await a.query('commit');const second=await pending;assert.match(second.error?.message||'',/ya tiene una reserva/);
 assert.equal((await db.query('select count(*)::int n from propina_private.turnia_bookings')).rows[0].n,1);
 const request=uuid(),next={...doc,local_start:day+'T21:00'};
 const duplicate=await Promise.all([save(a,request,next),save(b,request,next)]);assert.equal(duplicate[0].id,duplicate[1].id);
 // A revoked membership must not pass a permission check made before waiting.
 await a.query('begin');await a.query("select pg_advisory_xact_lock(hashtextextended('turnia-booking:'||$1,0))",[r]);
 const waiting=save(b,uuid(),{...doc,local_start:day+'T16:00'}).then(value=>({value}),error=>({error}));
 await new Promise(resolve=>setTimeout(resolve,100));await db.query('update propina_access set active=false where user_id=$1',[admin]);await a.query('commit');
 assert.match((await waiting).error?.message||'',/Sin permiso/);await db.query('update propina_access set active=true where user_id=$1',[admin]);
 const ambiguous=await val(db.client,"select to_char(t at time zone 'America/Santiago','YYYY-MM-DD\"T\"HH24:MI') value from generate_series(now()+interval '1 day',now()+interval '360 days',interval '30 minutes') t where not propina_private.turnia_booking_unambiguous(t) limit 1");
 assert(ambiguous);await assert.rejects(()=>save(a,uuid(),{...doc,local_start:ambiguous}),/Horario ambiguo/);
 // Concurrent coupon redemption uses the production permission helper and one row lock.
 await db.query("insert into propina_private.turnia_marketing_settings(restaurant_id,consent_version,enabled,coupons_enabled,privacy_url,captcha_site_key) values($1,'test-v1',true,true,'https://example.test/privacy','synthetic-test-site-key')",[r]);
 const contact=uuid();await db.query("insert into propina_private.turnia_marketing_contacts(id,restaurant_id,name,email,status,consent_version,confirmed_at) values($1,$2,'Sintético','customer@example.test','subscribed','test-v1',now())",[contact,r]);
 const coupon=await val(a,'select turnia_coupon_issue($1,$2,$3) value',[r,contact,{title:'Prueba',terms:'Solo prueba',offer_key:'audit',discount:10,valid_days:2}]);
 const redeem=c=>val(c,'select turnia_coupon_redeem($1,$2,10000) value',[r,coupon.code]);
 const redemptions=await Promise.all([redeem(a),redeem(b)]);assert.equal(redemptions.filter(x=>x.status==='redeemed').length,1);assert.equal(redemptions.filter(x=>x.status==='unavailable').length,1);
 const counts=await db.query('select count(*)::int n from propina_private.turnia_marketing_coupons where redeemed_at is not null');assert.equal(counts.rows[0].n,1);
 // Approval waits on the content row and rejects a revision changed during that wait.
 const campaignDoc={title:'Review race',subject:'Original',body:'Synthetic',audience:'all',birthday_month:null,cta:'none',accent:'#167566',discount:null,planned_at:'2099-01-01T00:00:00Z'};
 const campaign=await val(a,"select turnia_campaign_save($1,null,0,$2,'planned') value",[r,campaignDoc]);
 await a.query('begin');await val(a,"select turnia_campaign_save($1,$2,1,$3,'planned') value",[r,campaign,{...campaignDoc,subject:'Changed'}]);
 let reviewSettled=false;
 const reviewWaiting=val(b,"select turnia_marketing_review_set($1,'campaign',$2,1,true,null) value",[r,campaign]).then(value=>({value}),error=>({error})).finally(()=>{reviewSettled=true;});
 await new Promise(resolve=>setTimeout(resolve,100));assert.equal(reviewSettled,false);
 await a.query('commit');assert.match((await reviewWaiting).error?.message||'',/desactualizado/);
 assert.equal(await val(a,"select turnia_marketing_review_set($1,'campaign',$2,2,true,null) value",[r,campaign]),true);
 await assert.rejects(()=>val(v,"select turnia_marketing_review_get($1,'campaign',$2) value",[r,campaign]),/Sin permiso/);
 await db.exec('set role anon');assert.equal((await db.query("select has_schema_privilege(current_user,'propina_private','usage') allowed")).rows[0].allowed,false);await db.exec('reset role');
 console.log('PASS PostgreSQL combined release: real menu permissions, cross-tenant denial, concurrent booking exclusion, concurrent idempotency single coupon redemption and concurrent review revision protection. Synthetic auth/storage, no hosted services.');
 }finally{await Promise.all(connections.map(c=>c.end()));await db.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
