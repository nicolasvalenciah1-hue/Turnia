const {app,flush}=require('./ui-check.cjs');
const assert=require('node:assert/strict');
(async()=>{
 for(const role of ['owner','admin','viewer']){
  const editable=role==='owner';
  let failed=false;
  const a=await app({role,platform:false,rpcOverrides:{
    turnia_campaign_list:async()=>({data:{campaigns:[],total:0}}),
    turnia_opening_review:async()=>({data:{checks:{menu:true,bookingMail:false},editable,revision:0,draft:null}}),
    turnia_save_privacy_draft:async()=>failed?{error:{code:'PT409'}}:{data:{revision:1,updated:'2026-12-28T10:00:00Z'}}
  }});
  const {d,w,calls}=a,root=d.getElementById('openingReview'),section=root.closest('details');
  const q=s=>root.querySelector(s);
  d.getElementById('marketingNav').click();await flush();
  assert(!calls.some(([name])=>name==='turnia_opening_review'));
  section.open=true;await flush();
  assert.equal(calls.some(([name])=>name==='turnia_opening_review'),role!=='viewer');
  assert.equal(!!q('form'),editable);
  if(role!=='viewer'){
    assert.match(root.textContent,/Configurado/);
    assert.match(root.textContent,/En pausa/);
    assert.match(root.textContent,/Sin verificar/);
  }
  if(editable){
    const name=q('[name=responsible]'),input=new w.Event('input',{bubbles:true});
    name.value='<img src=x> Local de prueba';name.dispatchEvent(input);
    assert(!q('img'));assert.match(q('[data-preview]').textContent,/<img src=x>/);
    let copied;
    w.navigator.clipboard={writeText:async value=>{copied=value;}};
    const purpose=q('[data-purpose]');
    const select=value=>{purpose.value=value;purpose.dispatchEvent(new w.Event('change',{bubbles:true}));};
    q('[data-copy]').click();await flush();
    assert.match(copied,/\nReservas\n/);assert.doesNotMatch(copied,/Club de beneficios/);
    select('club');q('[data-copy]').click();await flush();
    assert.match(copied,/Club de beneficios/);assert.doesNotMatch(copied,/\nReservas\n/);
    assert.match(copied,/sin guardar/);assert.equal(name.value,'<img src=x> Local de prueba');
    assert(!calls.some(([k])=>k==='turnia_save_privacy_draft'));
    select('booking');
    section.open=false;await flush();section.open=true;await flush();
    assert.equal(calls.filter(([k])=>k==='turnia_opening_review').length,1);
    q('[name=email]').value='contacto@example.test';
    q('form').requestSubmit();await flush();
    const save=calls.find(([k])=>k==='turnia_save_privacy_draft')[1];
    assert.equal(save.p_restaurant,'r1');assert.equal(save.p_revision,0);
    assert.equal(save.p_document.email,'contacto@example.test');
    assert.deepEqual(Object.keys(save.p_document).sort(),['email','minors','providers','requests','responsible','retention']);
    assert.match(q('[data-feedback]').textContent,/Versión 1 guardada/);
    failed=true;name.value='Cambio pendiente';name.dispatchEvent(input);q('form').requestSubmit();await flush();
    assert.match(q('[data-feedback]').textContent,/Otra sesión/);
    assert.equal(name.value,'Cambio pendiente');assert(!q('fieldset').disabled);
    w.confirm=()=>false;q('[data-refresh]').click();await flush();assert.equal(name.value,'Cambio pendiente');
  }
  assert(!calls.some(([k])=>/dispatch|marketing_save|booking_settings|coupon_issue/.test(k)));
  d.getElementById('logout').click();await flush();
  assert.equal(root.textContent,'');assert(!section.open);assert.equal(a.errors.length,0);w.close();
 }
 const a=await app({role:'owner',platform:false});
 const root=a.d.querySelector('#openingReview'),section=root.closest('details');
 let resolve;
 const module=a.w.TurniaOpeningReview.create({root,rpc:()=>new Promise(r=>{resolve=r;})});
 module.setContext({allowed:true,userId:'1',rid:'A',name:'A'});
 section.open=true;await flush();
 module.setContext({allowed:true,userId:'1',rid:'B',name:'B'});
 resolve({checks:{},editable:true,revision:1,draft:{responsible:'Otro restaurante'}});await flush();
 assert.equal(root.textContent,'');assert(!section.open);a.w.close();
 console.log('PASS private opening review, authoring restrictions, no activation, XSS, conflicts, late replies and logout');
})().catch(e=>{console.error(e);process.exitCode=1;});
