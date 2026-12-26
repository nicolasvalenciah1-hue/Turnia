'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const load=file=>fs.readFileSync('dist/'+file,'utf8');
const tick=()=>new Promise(resolve=>setImmediate(resolve));
const token='a'.repeat(64);
const cases=[
 ['reservar','booking','verify','Verificar correo','Correo verificado'],
 ['reservar','booking','cancel','Confirmar cancelación','Reserva cancelada'],
 ['marketing','marketing','confirm','Confirmar suscripción','Suscripción confirmada'],
 ['marketing','marketing','unsubscribe','Cancelar suscripción','Suscripción cancelada']
];
(async()=>{
 for(const [page,section,action,label,heading] of cases){
  const path='/'+page+'-preferencias.html';
  const valid='action='+action+'&token='+token;
  for(const hash of [valid,'',valid+'&token='+token,valid+'&action='+action,valid.replace(action,section==='booking'?'confirm':'cancel'),valid.slice(1)]){
    const dom=new JSDOM(load(path.slice(1)),{url:'https://example.test'+path+'#'+hash,runScripts:'outside-only'});
    const w=dom.window,d=w.document,button=d.getElementById('action');
    let calls=0,result={ok:false},status=200;
    w.AbortSignal.timeout=()=>new w.AbortController().signal;
    w.fetch=async(url,args)=>{
      calls++;
      assert.equal(new URL(url).pathname,'/functions/v1/turnia-'+section+'-preferences');
      assert(!url.includes(token));assert.equal(args.credentials,'omit');
      assert.equal(args.method,'POST');assert.equal(args.cache,'no-store');
      assert.deepEqual(JSON.parse(args.body),{token,action});
      return Response.json(result,{status});
    };
    w.eval(load('gestion-correo.js'));
    assert.equal(w.location.hash,'');assert.equal(calls,0);
    assert(!d.body.textContent.includes(token));
    assert.equal(w.localStorage.length+w.sessionStorage.length,0);
    if(hash!==valid){assert(button.hidden);button.click();assert.equal(calls,0);w.close();continue;}
    assert(!button.hidden);assert.equal(button.textContent,label);
    button.click();button.click();await tick();
    assert.equal(calls,1);assert.equal(d.getElementById('status').dataset.state,'error');
    assert(!button.disabled);
    result={ok:true};button.click();await tick();
    assert.equal(d.getElementById('title').textContent,heading);
    assert.equal(d.getElementById('status').dataset.state,'done');
    assert(button.hidden);button.click();assert.equal(calls,2);
    w.close();
  }
 }
 console.log('PASS four mail actions: explicit POST, fragment cleanup, duplicate parameters, failed responses, double clicks and no token storage.');
})().catch(e=>{console.error(e);process.exitCode=1});
