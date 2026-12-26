'use strict';
// Local-only rehearsal. Provide the verified data.json over a private pipe.
// Never print rows, credentials, SQL errors or tenant identifiers.
const {NativeDatabase}=require('../tests/helpers/database.cjs');
const fs=require('node:fs');
const manifest=require('../docs/release-20261209/candidate-20261215.json');
const read=p=>fs.readFileSync(p,'utf8');
function requireCondition(ok){if(!ok)throw Error('invalid');}
async function main(){
 process.chdir(require('node:path').resolve(__dirname,'..'));
 require('./check-release-20261215.cjs');
 if(process.stdin.isTTY)throw Error('pipe required');
 let raw='';process.stdin.setEncoding('utf8');for await(const chunk of process.stdin)raw+=chunk;
 const db=new NativeDatabase();
 let phase='structure';
 try{
  const base=read('scripts/staging/schema-baseline.sql').split('\n'),late=[],early=[];
  for(const line of base){
   if(/^alter table .* add constraint .* FOREIGN KEY .*;$/i.test(line)||/^create trigger .*;$/i.test(line))late.push(line);
   else early.push(line);
  }
  requireCondition(late.filter(l=>/FOREIGN KEY/i.test(l)).length===50&&late.length===54);
  await db.exec(`set time zone 'UTC';create role anon;create role authenticated;create role service_role;create schema extensions;create extension pgcrypto with schema extensions;
    create schema auth;create table auth.users(id uuid primary key,email text,created_at timestamptz,email_confirmed_at timestamptz,
    raw_user_meta_data jsonb,encrypted_password text);
    create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    begin;`+early.join('\n'));
  phase='snapshot';
  await db.exec('create temporary table recovery_payload(doc jsonb not null)');
  await db.query('insert into recovery_payload values($1::jsonb)',[raw]);
  requireCondition((await db.query(`select jsonb_typeof(doc->'tables')='object' and jsonb_typeof(doc->'auth_refs')='array'
   and jsonb_typeof(doc->'sequences')='array' and not exists(select 1 from jsonb_each(doc->'tables') t where jsonb_typeof(t.value)<>'array') ok from recovery_payload`)).rows[0].ok);
  const tables=(await db.query(`select schemaname||'.'||tablename as name from pg_tables where schemaname in ('public','propina_private') order by 1`)).rows.map(x=>x.name);
  const names=(await db.query("select jsonb_object_keys(doc->'tables') name from recovery_payload order by 1")).rows.map(x=>x.name);
  requireCondition(tables.length===30&&tables.every(t=>names.includes(t)));
  const legacy=names.length===tables.length;
  requireCondition(legacy||names.length===49||names.length===67);
  await db.exec("insert into auth.users select * from jsonb_populate_recordset(null::auth.users,(select doc->'auth_refs' from recovery_payload))");
  let total=0;
  const restoreTable=async name=>{
   requireCondition(/^(public|propina_private)\.[a-z_0-9]+$/.test(name));
   const result=await db.query(`insert into ${name} overriding system value select * from jsonb_populate_recordset(null::${name},(select doc->'tables'->$1::text from recovery_payload))`,[name]);
   total+=result.rowCount;
  };
  for(const name of tables)await restoreTable(name);
  phase='relations';
  await db.exec(late.join('\n')+'\n'+read('scripts/staging/menu-public-schema.sql'));
  // The December 22 snapshot predates #56. For newer snapshots restore bookings in
  // creation order so that parent rows exist before FK checks on child rows.
  for(const entry of manifest.appliedSQL) await db.exec(read(entry));
  // #57 keeps the unused mail usage procedure closed until pilot_access_indexes.
  await db.exec('revoke execute on function public.turnia_owner_mail_usage() from authenticated');
  const booking=(await db.query("select 'propina_private.'||relname as name from pg_class where relnamespace='propina_private'::regnamespace and relkind='r' and relname ~ '^turnia_booking' order by oid")).rows.map(x=>x.name);
  requireCondition(booking.length===19);
  if(!legacy){
   requireCondition(booking.every(t=>names.includes(t)));
   for(const name of booking){
    requireCondition(/^propina_private[.]turnia_booking[a-z_]*$/.test(name));
    // Avoid sending messages or generating duplicate audit events on a local replay.
    // Keep FK checks and constraints active.
    await db.exec(`alter table ${name} disable trigger user`);
    await restoreTable(name);
    await db.exec(`alter table ${name} enable trigger user`);
   }
   tables.push(...booking);
  }
  if(names.length===67){
   const club=(await db.query("select 'propina_private.'||relname as name from pg_class where relnamespace='propina_private'::regnamespace and relkind='r' order by oid")).rows.map(x=>x.name).filter(t=>!tables.includes(t));
   requireCondition(club.length===18&&club.every(t=>names.includes(t)));
   for(const name of club){
    requireCondition(/^propina_private[.]turnia_[a-z_]+$/.test(name));
    // The migration seeds the plan catalog. Only replace those rows in this isolated database.
    if(name==='propina_private.turnia_marketing_plan_catalog')await db.exec('delete from propina_private.turnia_marketing_plan_catalog');
    await db.exec(`alter table ${name} disable trigger user`);
    await restoreTable(name);
    await db.exec(`alter table ${name} enable trigger user`);
   }
   tables.push(...club);
  }
  const sequence=await db.query(`select setval(s.oid,(seq->>'last_value')::bigint,true) from recovery_payload,
    lateral jsonb_array_elements(doc->'sequences') seq,pg_class s join pg_namespace n on n.oid=s.relnamespace
    where n.nspname in ('public','propina_private') and s.relkind='S' and s.relname=seq->>'sequencename' and n.nspname=seq->>'schemaname'`);
  requireCondition(sequence.rowCount===1);
  await db.exec('commit');
  const compare=async()=>{
   for(const name of tables){
    // Compare as multisets in both directions, including duplicates. New default columns must not disguise a change.
    const res=await db.query(`with expected as (select jsonb_array_elements(doc->'tables'->$1::text) v from recovery_payload),
       actual as (select to_jsonb(t) v from ${name} t),
       projected as (select (select jsonb_object_agg(k,a.v->k) from jsonb_object_keys((select v from expected limit 1)) k where a.v ? k) v from actual a)
       select not exists((select * from expected except all select * from projected) union all
                         (select * from projected except all select * from expected)) ok`,[name]);
    requireCondition(res.rows[0].ok);
   }
  };
  async function reconcile(){
   const result=(await db.query(read('scripts/reconcile-tip-ledger.sql'))).rows[0];
   requireCondition(result.full_visibility);
   return result;
  }
  phase='restore comparison';await compare();
  const initial=await reconcile();
  console.log('Ledger checks:',initial);
  if(!initial.has_ledger||!initial.closures_match||!initial.beneficiaries_match||!initial.payouts_match||!initial.daily_shares_match){
    console.error('Ledger review required.');process.exitCode=1;
  }
  phase='upgrade';await db.exec('begin');
  for(const entry of manifest.pendingSQL){
   requireCondition(/^supabase\/migrations\/\d{14}_[a-z_0-9]+\.sql$/.test(entry));
   await db.exec(read(entry));
  }
  phase='upgrade comparison';await compare();requireCondition(JSON.stringify(await reconcile())===JSON.stringify(initial));
  requireCondition((await db.query("select count(*)=0 ok from propina_private.turnia_plan_evaluation")).rows[0].ok);
  phase='internal controls';
  const flags=(await db.query(read('scripts/check-internal-pilot.sql'))).rows[0];
  const blockers=Object.keys(flags).filter(k=>flags[k]!==true);
  if(blockers.length||Object.keys(flags).length!==10){
   console.error('Internal pilot blocked by',blockers.join(', '));process.exitCode=1;
  }else console.log('PASS ten internal controls in the isolated database.');
  // Measure the effect of detaching a test identity only in the restored, isolated
  // database. The original verdict above stays blocked, including pending checkouts.
  if(flags.sandbox_identity_clear===false && flags.payments_off && flags.registration_off){
   phase='sandbox isolation';
   await db.exec('savepoint detach_test');
   await db.exec('update propina_private.turnia_runtime_flags set sandbox_test_user_id=null,sandbox_test_buyer_mp_user_id=null where id=1');
   const simulated=(await db.query(read('scripts/check-internal-pilot.sql'))).rows[0];
   requireCondition(simulated.sandbox_identity_clear===true &&
     Object.keys(flags).every(k=>k==='sandbox_identity_clear'||simulated[k]===flags[k]));
   await db.exec('rollback to savepoint detach_test');
   await compare();
   console.log('PASS local detachment and reversal. Remaining blockers:',blockers.filter(k=>k!=='sandbox_identity_clear').join(', ')||'none');
  }
  phase='rollback';await db.exec('rollback');
  requireCondition((await db.query("select to_regclass('propina_private.turnia_plan_evaluation') is null and to_regclass('propina_private.turnia_marketing_contacts') is not null ok")).rows[0].ok);
  await compare();
  requireCondition(JSON.stringify(await reconcile())===JSON.stringify(initial));
  console.log('PASS local restore, upgrade and rollback, original fields unchanged.',tables.length,'tables,',total,'rows,',manifest.pendingSQL.length,'migrations.');
 }catch(e){
  console.error('Rehearsal stopped during',phase,/^[0-9A-Z]{5}$/.test(e.code)?e.code:'validation');
  process.exitCode=1;
 }finally{await db.close();}
}
main().catch(()=>{console.error('Could not finish isolated rehearsal.');process.exitCode=1;});
