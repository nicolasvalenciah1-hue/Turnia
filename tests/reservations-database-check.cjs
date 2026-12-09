const {PGlite}=require('@electric-sql/pglite'),assert=require('node:assert/strict'),fs=require('node:fs'),{randomUUID:uuid}=require('node:crypto');
(async()=>{
 const db=new PGlite();
 try{
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 await db.exec("create table propina_private.turnia_worker_teams(restaurant_id uuid); create function propina_private.turnia_can_manage_menu(rid uuid) returns boolean language sql stable security definer set search_path='' as $fn$ select exists(select 1 from public.propina_restaurants r join auth.users u on u.id=auth.uid() where r.id=rid and r.owner_id=u.id and u.email_confirmed_at is not null and r.active and r.archived_at is null) $fn$;");
 await db.exec(fs.readFileSync('supabase/migrations/20261209050000_turnia_reservations_foundation.sql','utf8'));
 const owner=uuid(),other=uuid(),r1=uuid(),r2=uuid();
 for(const [r,u] of [[r1,owner],[r2,other]]){await db.query('insert into auth.users values($1,$2)',[u,new Date().toISOString()]);await db.query('insert into public.propina_restaurants(id,owner_id,name) values($1,$2,$3)',[r,u,'Local de prueba']);}
 const identity=u=>db.query("select set_config('request.jwt.claim.sub',$1,false)",[u]);
 const call=async(sql,args=[])=> (await db.query(sql,args)).rows[0]?.result;
 const room=(r,id,name,active=true)=>call('select turnia_booking_room_save($1,$2,$3,$4) result',[r,id,name,active]);
 const table=(r,id,roomId,name,cap,active=true)=>call('select turnia_booking_table_save($1,$2,$3,$4,$5,$6) result',[r,id,roomId,name,cap,active]);
 const save=(r,id,rev,req,doc)=>call('select turnia_booking_save($1,$2,$3,$4,$5) result',[r,id,rev,req,doc]);
 const status=(r,id,rev,state)=>call('select turnia_booking_status($1,$2,$3,$4) result',[r,id,rev,state]);
 const day=await call("select to_char((now() at time zone 'America/Santiago')::date+1,'YYYY-MM-DD') result");
 const agenda=(r)=>call('select turnia_booking_day($1,$2) result',[r,day]);
 await identity(other);await db.exec('set role authenticated');const room2=await room(r2,null,'Otro salón'),table2=await table(r2,null,room2,'Mesa 1',4);await db.exec('reset role');
 await identity(owner);await db.exec('set role authenticated');
 const room1=await room(r1,null,'Salón'),table1=await table(r1,null,room1,'Mesa 1',4);
 assert.equal((await agenda(r1)).public_enabled,false);
 await assert.rejects(()=>agenda(r2),/Sin permiso/);
 await assert.rejects(()=>table(r1,null,room2,'Intrusa',4),/Salón no disponible/);
 const doc={table_id:table1,guest_name:'Cliente prueba',guest_contact:'test@example.test',party_size:4,local_start:day+'T19:00',duration_minutes:90,source:'manual',status:'confirmed',note:'Prueba'};
 const req=uuid(),b=await save(r1,null,0,req,doc);
 assert.equal((await save(r1,null,0,req,doc)).id,b.id);
 assert.equal((await agenda(r1)).bookings.length,1);
 await assert.rejects(()=>save(r1,null,0,uuid(),{...doc,party_size:5}),/capacidad/);
 await assert.rejects(()=>save(r1,null,0,uuid(),{...doc,table_id:table2}),/Mesa no disponible/);
 await assert.rejects(()=>save(r1,null,0,uuid(),{...doc,local_start:day+'T20:00'}),/ya tiene una reserva/);
 const later=await save(r1,null,0,uuid(),{...doc,local_start:day+'T20:30',status:'pending'});
 await assert.rejects(()=>table(r1,table1,room1,'Mesa 1',2),/incompatibles/);
 await assert.rejects(()=>room(r1,room1,'Salón',false),/reservas activas/);
 const edit=await save(r1,b.id,1,uuid(),{...doc,guest_name:'Cliente actualizado'});assert.equal(edit.revision,2);
 await assert.rejects(()=>save(r1,b.id,1,uuid(),doc),/desactualizada/);
 await assert.rejects(()=>status(r1,b.id,2,'seated'),/no está lista/);
 await assert.rejects(()=>status(r1,b.id,2,'no_show'),/todavía no comienza/);
 assert.equal(await status(r1,b.id,2,'cancelled'),3);
 assert.equal(await status(r1,later.id,1,'confirmed'),2);
 await assert.rejects(()=>status(r1,later.id,1,'cancelled'),/desactualizada/);
 const replacement=await save(r1,null,0,uuid(),doc);assert(replacement.id);
 assert.equal((await agenda(r1)).bookings.length,3);
 await assert.rejects(()=>db.query('select * from propina_private.turnia_bookings'),/permission denied/);
 await db.exec('reset role');
 assert.equal(await call('select count(*)::int result from propina_private.turnia_booking_events where restaurant_id=$1',[r1]),6);
 await db.exec('set role anon');await assert.rejects(()=>agenda(r1),/permission denied/);await db.exec('reset role');
 console.log('PASS reservations DB: tenant privacy, table capacity, overlap, idempotency, revision conflicts and state transitions');
 }finally{await db.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
