const {PGlite}=require('./helpers/database.cjs');
const fs=require('node:fs'),assert=require('node:assert/strict');
const {randomUUID:uuid}=require('node:crypto');
(async()=>{
 const db=new PGlite();
 await db.exec(fs.readFileSync('tests/fixtures/production-ledger-20261208.sql','utf8'));
 const r=uuid(),r2=uuid(),owner=uuid(),u1=uuid(),u2=uuid(),area=uuid(),w1=uuid(),w2=uuid();
 for(const id of [owner,u1,u2]) await db.query('insert into auth.users values($1,now())',[id]);
 await db.query("insert into propina_restaurants(id,name,owner_id) values($1,'Local A',$3),($2,'Local B',$3)",[r,r2,owner]);
 await db.query("insert into propina_areas(id,restaurant_id,name,percentage) values($1,$2,'Garzones',100)",[area,r]);
 await db.query("insert into propina_workers(id,restaurant_id,area_id,name) values($1,$3,$4,'Uno'),($2,$3,$4,'Dos')",[w1,w2,r,area]);
 await db.query("insert into propina_access(restaurant_id,user_id,worker_id,role,read_scope) values($1,$2,null,'owner','shared'),($1,$3,$5,'viewer','personal'),($1,$4,$6,'viewer','shared')",[r,owner,u1,u2,w1,w2]);
 const login=async user=>{await db.exec('reset role');await db.query("select set_config('request.jwt.claim.sub',$1,false)",[user]);await db.exec('set role authenticated');};
 await login(owner);
 // Seed a genuine legacy close through the production implementation before migration.
 const legacyWorkers=[w1,w2].map(worker_id=>({worker_id,hours:8,participation:1}));
 await db.query("select propina_save_day($1,'2026-09-30',54321,8,$2)",[r,legacyWorkers]);
 await db.exec('reset role');
 const ledger=async()=> (await db.query(`select jsonb_build_object(
  'days',(select jsonb_agg(to_jsonb(d) order by id) from propina_days d),
  'settlements',(select jsonb_agg(to_jsonb(s) order by day_id,worker_id) from propina_day_settlements s),
  'shifts',(select jsonb_agg(to_jsonb(s) order by id) from propina_shifts s),
  'flex',(select jsonb_agg(to_jsonb(f) order by id) from propina_flex_shifts f)) snapshot`)).rows[0].snapshot;
 const beforeMigration=await ledger();
 await db.exec(fs.readFileSync('supabase/migrations/20261013212424_special_tips_atomic_closure.sql','utf8'));
 assert.deepEqual(await ledger(),beforeMigration,'Migration preserves existing ledger byte-for-byte at JSON level');
 await login(owner);
 const sorted=[w1,w2].sort();
 const tip={id:uuid(),reference:'terminal-2026-10-15-001',amount:20001,method:'equal',payment:'debito',allocations:sorted.map((worker_id,i)=>({worker_id,amount:i?10000:10001}))};
 const payload={gross:250000,hours:8,tips:[tip],workers:[w1,w2].map(worker_id=>({worker_id,hours:8,participation:1}))};
 const close=async(p=payload,{date='2026-10-15',scope='DAY',revision=0,request=uuid(),confirmed=true,reason='',restaurant=r}={})=>(await db.query('select turnia_close_day($1,$2,$3,$4,$5,$6,$7,$8) as result',[restaurant,date,scope,p,revision,request,confirmed,reason])).rows[0].result;
 const bad=async(p,opts,pattern)=>assert.rejects(()=>close(p,opts),pattern);
 await bad(payload,{confirmed:false},/conciliación/);
 await bad({...payload,gross:1000},{},/Monto especial/);
 await bad({...payload,tips:[tip,tip]},{},/duplicada/);
 await bad({...payload,tips:[{...tip,allocations:[tip.allocations[0],tip.allocations[0]]}]},{},/duplicados/);
 await bad({...payload,tips:[{...tip,allocations:tip.allocations.map(a=>({...a,amount:1}))}]},{},/igualitario/);
 await bad({...payload,tips:[{...tip,method:'custom',allocations:tip.allocations.map(a=>({...a,amount:1}))}]},{},/no suman/);
 await bad({...payload,workers:[payload.workers[0]]},{},/presente/);
 await bad(payload,{restaurant:r2},/Acceso/);
 const request=uuid(),first=await close(payload,{request});assert.equal(first.shared,229999);
 assert.deepEqual(await close(payload,{request}),first,'Network retry returns original closure');
 await bad({...payload,gross:250001},{request},/duplicada/);
 await bad(payload,{revision:0},/actualizó/);
 await bad(payload,{revision:1},/motivo/);
 await bad(payload,{date:'2026-10-16'},/Comprobante/);
 const corrected={...payload,tips:[{...tip,method:'custom',allocations:[{worker_id:w1,amount:1},{worker_id:w2,amount:20000}]}]};
 const second=await close(corrected,{revision:1,reason:'Corrección acordada por el equipo'});assert.equal(second.revision,2);
 await login(u1);assert.equal((await db.query('select * from propina_day_settlements')).rows.length,0,'Personal worker cannot query general settlements');let rows=(await db.query('select * from turnia_special_allocations')).rows;assert.equal(rows.length,1);assert.equal(rows[0].worker_id,w1);assert.equal(Number(rows[0].amount_clp),1);
 assert.equal((await db.query('select * from turnia_tip_closures')).rows.length,0,'No closure JSON leaks other beneficiaries');
 await assert.rejects(()=>db.query('delete from turnia_special_allocations'),/permission denied/);
 await bad(payload,{revision:2,reason:'Intento sin permisos'},/Acceso/);
 await login(u2);rows=(await db.query('select * from turnia_special_allocations')).rows;assert.equal(rows.length,1);assert.equal(rows[0].worker_id,w2);
 await login(owner);
 for(const scope of ['AM','PM']){const p={gross:10000,workers:[w1,w2].map(worker_id=>({worker_id,weight:1})),modes:[{area_id:area,mode:'daily_unique'}],tips:scope==='AM'?[{...tip,id:uuid(),reference:'flex-AM-17-001',amount:10000,payment:'efectivo',method:'custom',allocations:[{worker_id:w1,amount:10000}]}]:[]};assert.equal((await close(p,{date:'2026-10-17',scope})).shared,scope==='AM'?0:10000);}
 await close({...payload,tips:[],gross:0},{date:'2026-10-18'});
 await db.exec('reset role');
 assert.equal(Number((await db.query("select sum(calculated_clp) n from propina_flex_payouts where work_date='2026-10-17'")).rows[0].n),10000,'Daily-unique AM/PM net pool excludes special once');
 assert.equal(Number((await db.query('select sum(calculated_clp) as n from propina_day_settlements where work_date=$1',['2026-10-15'])).rows[0].n),229999);
 assert.equal(Number((await db.query('select count(*) n from propina_private.special_closure_audit')).rows[0].n),5);
 const reconcile=async()=> (await db.query(fs.readFileSync('scripts/reconcile-tip-ledger.sql','utf8'))).rows[0];
 const balanced={full_visibility:true,has_ledger:true,has_closures:true,closures_match:true,beneficiaries_match:true,payouts_match:true,daily_shares_match:true};
 assert.deepEqual(await reconcile(),balanced);
 await db.exec('begin');
 try{
   // Recalculate the base distribution even if the net pool still balances.
   await db.query("update propina_day_settlements set calculated_clp=calculated_clp+case when worker_id=$1 then 1 else -1 end where work_date='2026-10-15'",[w1]);
   assert.deepEqual(await reconcile(),{...balanced,daily_shares_match:false});
   await db.exec('rollback;begin');
   await db.exec("update public.turnia_special_allocations set payment_method='credito' where scope='DAY'");
   assert.deepEqual(await reconcile(),{...balanced,beneficiaries_match:false});
   await db.exec('rollback;begin');
   await db.exec("update public.turnia_tip_closures set payload=jsonb_set(payload,'{tips,0,amount}','20000') where work_date='2026-10-15'");
   assert.deepEqual(await reconcile(),{...balanced,closures_match:false});
   await db.exec('rollback;begin');
   await db.exec("update propina_areas set percentage=80,name='Nueva área'");
   assert.deepEqual(await reconcile(),balanced,'Historical settlements ignore later changes to the area');
   await db.exec('rollback;begin');
   // Move one peso between two people. The daily total still balances.
   await db.query("update turnia_special_allocations set amount_clp=amount_clp+case when worker_id=$1 then 1 else -1 end where scope='DAY'",[w1]);
   assert.deepEqual(await reconcile(),{...balanced,beneficiaries_match:false});
   await db.exec("update propina_days set amount_clp=amount_clp+1 where work_date='2026-10-15'");
   assert.deepEqual(await reconcile(),{...balanced,beneficiaries_match:false,closures_match:false,payouts_match:false,daily_shares_match:false});
 }finally{await db.exec('rollback');}
 assert.deepEqual(await reconcile(),balanced);
 await db.query("insert into propina_days(restaurant_id,work_date,amount_clp,hours_per_shift) values($1,'2026-10-01',123,8)",[r]);
 await login(owner);await bad({...payload,tips:[]},{date:'2026-10-01'},/históricos/);
 await bad({...payload,tips:[]},{date:'2026-09-30'},/históricos/);
 await assert.rejects(()=>db.query("update propina_days set amount_clp=1 where restaurant_id=$1",[r]),/permission denied/,'No direct ledger write bypass');
 await assert.rejects(()=>db.query("select propina_private.propina_save_day($1,'2026-10-19',100,8,$2)",[r,legacyWorkers]),/permission denied/,'No private save bypass');
 await assert.rejects(()=>db.query("select propina_save_day($1,'2026-10-19',100,8,$2)",[r,payload.workers]),/conciliación/);
 await db.exec('reset role;set role anon');await assert.rejects(()=>db.query('select * from turnia_special_allocations'),/permission denied/);
 await db.close();console.log('PASS production-schema integration: existing records unchanged, personal/shared RLS, no direct/private bypass; atomic close, exact-peso splits, retries, duplicates, stale revisions, audit, DAY/AM/PM, historical guard, own-only RLS and anonymous denial.');
})().catch(e=>{console.error(e);process.exitCode=1});
