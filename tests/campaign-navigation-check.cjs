const {app,flush}=require('./ui-check.cjs'),assert=require('node:assert/strict');
(async()=>{
 for(const role of ['owner','viewer']){
  const a=await app({role,platform:false,rpcOverrides:{turnia_campaign_list:async()=>({data:{campaigns:[],total:0}})}});
  const nav=a.d.getElementById('marketingNav');
  assert.equal(nav.classList.contains('hide'),role==='viewer');
  nav.click();await flush();
  assert.equal(!!a.d.querySelector('#campaignForm'),role==='owner');
  assert.equal(a.calls.some(c=>c[0]==='turnia_campaign_list'),role==='owner');
  assert(!a.calls.some(c=>c[0].includes('dispatch')));
  a.d.querySelector('#logout').click();await flush();assert.equal(a.d.querySelector('#campaigns').textContent,'');
  assert.equal(a.errors.length,0);a.w.close();
 }
 console.log('PASS internal campaigns: menu access, viewer denial, no dispatch and cleanup');
})().catch(e=>{console.error(e);process.exitCode=1;});
