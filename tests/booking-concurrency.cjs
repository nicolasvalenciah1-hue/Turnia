const {Client}=require('pg'),assert=require('node:assert/strict'),fs=require('node:fs'),{randomUUID:uuid}=require('node:crypto');
(async()=>{
 assert.equal(process.env.PGHOST,'127.0.0.1');
 assert.equal(process.env.PGDATABASE,'turnia_lab');
 assert.equal(process.env.TURNIA_TEMP_CLUSTER,'yes');
 const db=new Client();await db.connect();db.exec=s=>db.query(s);
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 await db.exec(fs.readFileSync('supabase/migrations/20261013212424_special_tips_atomic_closure.sql','utf8'));
 await db.exec(`create schema storage;grant usage on schema storage to authenticated;
 create table propina_private.turnia_worker_teams(restaurant_id uuid);
 create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
 create table storage.objects(id uuid default gen_random_uuid(),bucket_id text,name text);
 alter table storage.objects enable row level security;grant insert,select,update,delete on storage.objects to authenticated;`);
 await db.exec("do $role$ begin if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role;end if;end $role$;grant usage on schema public,propina_private to service_role;");
 for (const name of [
  '20261127230632_turnia_digital_menu.sql',
  '20261209040000_turnia_marketing_foundation.sql',
  '20261209050000_turnia_reservations_foundation.sql',
  '20261209194835_marketing_consent_recovery.sql',
  '20261209195211_marketing_review_console.sql',
  '20261214043000_booking_floor.sql',
  '20261214051000_marketing_dispatch.sql',
  '20261214130000_booking_notifications.sql',
  '20261214140000_menu_subcategories.sql',
  '20261215150000_booking_reception.sql',
  '20261216213000_booking_request_retries.sql',
  '20261216220000_shared_mail_budget.sql',
  '20261223053500_guest_notice_receipts.sql',
  '20261223133000_confirmation_notice.sql',
  '20261228220446_restaurant_opening_review.sql',
  '20261229131000_room_plans.sql',
  '20261231145407_room_plan_fixtures.sql',
  '20261229192000_booking_link_preview.sql',
  '20261230033730_booking_web_receipts.sql',
  '20261230155030_booking_guest_contact_and_hours.sql',
  '20270102161757_turnia_floor_service.sql'
 ]) await db.exec(fs.readFileSync('supabase/migrations/'+name,'utf8'));

 const owner=uuid(),rid=uuid(),code=uuid();
 const call=async(sql,args=[])=> (await db.query(sql,args)).rows[0]?.result;
 await db.query('insert into auth.users values($1,now())',[owner]);
 await db.query("insert into public.propina_restaurants(id,owner_id,name) values($1,$2,'Demo')",[rid,owner]);
 await db.query("insert into public.propina_access(user_id,restaurant_id,role,read_scope) values($1,$2,'owner','shared')",[owner,rid]);
 await db.query("insert into propina_private.turnia_menus(restaurant_id,public_code,published,draft,updated_by) values($1,$2,'{}','{}',$3)",[rid,code,owner]);
 await db.query("select set_config('request.jwt.claim.sub',$1,false)",[owner]);
 await db.exec('set role authenticated');
 const room=await call("select turnia_booking_room_save($1,null,'Piso',true) result",[rid]);
 const tables=[];
 for(const [number,capacity,slot,shape] of [[1,4,49,"square"],[2,4,47,"long"],[4,2,40,"round"],[5,2,39,"round"],[6,4,31,"round"],[7,8,27,"tall"],[8,2,19,"round"],[9,2,17,"round"],[10,4,16,"round"],[11,4,13,"round"],[12,2,12,"round"],[13,2,10,"round"],[14,5,5,"round"],[15,2,3,"round"],[16,5,8,"round"],[17,5,22,"round"],[18,5,36,"round"],[19,5,50,"round"],[20,5,51,"round"]]){
   const id=await call("select turnia_booking_table_save($1,null,$2,$3,$4,true) result",[rid,room,String(number),capacity]);
   tables.push({id,revision:0,shape,slot,capacity});
 }
 const week=Array.from({length:7},()=>[[720,960],[1080,1560]]);
 const testDay=await call("select to_char((now() at time zone 'America/Santiago')::date+3,'YYYY-MM-DD') result");
 await db.query('select turnia_booking_hours_save($1,true,$2)',[rid,JSON.stringify(week)]);
 await db.query('select turnia_plan_save($1,$2,0,$3,$4)',[rid,room,{cols:7,rows:8,marks:{25:'pillar',56:'door'}},JSON.stringify(tables)]);
 await db.exec('reset role');
 await db.query("update propina_private.turnia_booking_settings set requests_enabled=true,receipt_until=now()+interval '1 hour',privacy_url='https://example.test/notice', captcha_site_key='test' where restaurant_id=$1",[rid]);
 const webCode=await call("select request_code result from propina_private.turnia_booking_settings where restaurant_id=$1",[rid]);
 const webCfg=()=>call('select turnia_booking_web_config($1) result',[webCode]);
 const receiptOptions=()=>call('select turnia_booking_web_slots($1,$2,4) result',[webCode,testDay]);
 await db.exec('set role service_role');
 const cfg=await webCfg();assert(cfg?.notice);
 const clients=await Promise.all(Array.from({length:20},async()=>{const c=new Client();await c.connect();await c.query('set role service_role');return c;}));

 const book=async(c,id,t,at='19:00',size=t.capacity)=> (await c.query('select turnia_booking_web_request($1,$2,$3,$4,$5,$6,$7,$8,$9) result',[webCode,id,'Prueba local',size,testDay+'T'+at,t.id,cfg.notice,null,null])).rows[0].result;
 const first=tables[0];
 assert.equal(await book(db,uuid(),first,'19:00',5),false);
 const ids=clients.map(()=>uuid());
 const batch=await Promise.all(clients.map((c,i)=>book(c,ids[i],first,i%2?'19:30':'19:00')));
 assert.equal(batch.filter(Boolean).length,1);
 const i=batch.indexOf(true);
 const retries=await Promise.all(clients.map(c=>book(c,ids[i],first,i%2?'19:30':'19:00')));
 assert(retries.every(Boolean));
 const fill=await Promise.all(tables.slice(1).map((t,j)=>book(clients[j],uuid(),t)));
 assert(fill.every(Boolean));
 const extra=await Promise.all(tables.map((t,j)=>book(clients[j],uuid(),t,'19:30',1)));
 assert(extra.every(v=>v===false));
 assert(!((await receiptOptions()).choices[testDay+'T19:30']||[]).length);
 await db.exec('reset role');
 const total=await call("select json_build_array(count(*),sum(party_size)) result from propina_private.turnia_booking_requests where restaurant_id=$1 and status='pending'",[rid]);
 assert.deepEqual(total,[19,72]);
 console.log('PASS 20 overlapping requests, 20 retries, 19 occupied tables, 72 seats, 19 additional requests refused');
 await Promise.all(clients.map(c=>c.end()));await db.end()
})().catch(e=>{console.error(e.message,e.where,e.stack.slice(-280));process.exit(1)})
