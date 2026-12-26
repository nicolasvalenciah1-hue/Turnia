'use strict';
// Offline evidence checklist. No network, database, git writes or deployment.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'..');
const manifest=fs.readFileSync(path.join(root,'docs/release-20261209/candidate-20261215.json'));
const fingerprint=crypto.createHash('sha256').update(manifest).digest('hex');
const shared=['ci','hostedSQL','authRLS','managedRestore','backup','devices','legal','rollback'];
const scopes={
 internal:['disabledExternalServices','manualBookings','membershipIsolation','tipReconciliation'],
 public:['captcha','sender','deliveryEvents','optOut','publicConcurrency','consent']
};
const controls=scope=>Object.hasOwn(scopes,scope)?[...shared,...scopes.internal,...(scope==='public'?scopes.public:[]),'authorization']:null;
function review(record,scope){
 const checks=controls(scope);
 if(!checks)return ['scope'];
 if(!record||record.scope!==scope||record.fingerprint!==fingerprint||
    record.live!==JSON.parse(manifest).live||record.payments!==false)return ['candidate'];
 return checks.filter(id=>{
   const row=record.checks?.[id];
   return row?.passed!==true||typeof row.evidence!=='string'||!row.evidence.trim();
 });
}
if(require.main===module){
 const [scope,file]=process.argv.slice(2);
 if(!controls(scope))throw Error('Indica internal o public y, opcionalmente, el archivo de revisión.');
 require('./check-release-20261215.cjs');
 console.log('SHA-256 del manifiesto',fingerprint);
 const record=file?JSON.parse(fs.readFileSync(file,'utf8')):null;
 const missing=file?review(record,scope):controls(scope);
 if(missing.length){
  console.error('Salida bloqueada. Pendiente:',missing.join(', '));process.exitCode=1;
 }else console.log('Referencias completas. Contrastar su autenticidad, vigencia, autorización y versión desplegada antes de actuar. Este control no publica.');
}
module.exports={review,controls,fingerprint};
