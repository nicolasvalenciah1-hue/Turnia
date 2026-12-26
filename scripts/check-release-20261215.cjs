'use strict';
// Offline release verification. No credentials, database connections or deployments.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..');
const manifest=JSON.parse(fs.readFileSync(path.join(root,'docs/release-20261209/candidate-20261215.json'),'utf8'));
const full=p=>path.resolve(root,p);
const files=p=>fs.readdirSync(full(p),{withFileTypes:true}).flatMap(e=>{
 const name=p+'/'+e.name;
 assert(!e.isSymbolicLink(),'Enlace no permitido en '+name);
 return e.isDirectory()?files(name):[name];
});
const all=[...files('dist'),...files('supabase/functions'),...files('supabase/migrations'),'render.yaml','package-lock.json','package.json'].sort();
assert.deepEqual(all,Object.keys(manifest.sha256).sort(),'El conjunto de archivos cambió desde la validación');
for(const file of all){
 const bytes=fs.readFileSync(full(file));
 assert.equal(crypto.createHash('sha256').update(bytes).digest('hex'),manifest.sha256[file],file+' cambió desde la validación');
 if(file.startsWith('dist/')){
  assert(!bytes.includes('nyqbftnnbdqiiipvkixo')&&!bytes.includes('ugcmnzhgxxomyzlscfjp')&&!bytes.includes('srxwrfzdkyibbnjtxezk')&&!bytes.includes('data-turnia-staging')&&!bytes.includes('sb_secret_'),file+' contiene referencias no publicables');
 }
}
const sql=all.filter(p=>p.startsWith('supabase/migrations/202612'));
// Production batches delivered in #55, #56 and #57, in actual deployment order.
assert.deepEqual(manifest.appliedSQL,[
  "supabase/migrations/20261214140000_menu_subcategories.sql",
  "supabase/migrations/20261209050000_turnia_reservations_foundation.sql",
  "supabase/migrations/20261209140654_release_reservation_hardening.sql",
  "supabase/migrations/20261214043000_booking_floor.sql",
  "supabase/migrations/20261214130000_booking_notifications.sql",
  "supabase/migrations/20261215150000_booking_reception.sql",
  "supabase/migrations/20261216213000_booking_request_retries.sql",
  "supabase/migrations/20261209040000_turnia_marketing_foundation.sql",
  "supabase/migrations/20261209194835_marketing_consent_recovery.sql",
  "supabase/migrations/20261209195211_marketing_review_console.sql",
  "supabase/migrations/20261214051000_marketing_dispatch.sql",
  "supabase/migrations/20261216220000_shared_mail_budget.sql",
  "supabase/migrations/20261223053500_guest_notice_receipts.sql",
  "supabase/migrations/20261223133000_confirmation_notice.sql"
]);
assert.deepEqual(sql.filter(file=>!manifest.appliedSQL.includes(file)),manifest.pendingSQL);
assert.equal(sql.length,19);
assert.equal(manifest.pendingSQL.length,5);
assert.equal(manifest.pendingEdge.length,9);
for(const slug of manifest.pendingEdge)assert(all.includes('supabase/functions/'+slug+'/index.ts'));
console.log('Integridad local verificada.',all.length,'archivos,',manifest.pendingSQL.length,'migraciones y',manifest.pendingEdge.length,'funciones pendientes. Publicación bloqueada hasta completar los controles externos.');
