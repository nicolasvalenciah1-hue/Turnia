const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const token='a'.repeat(64),calls=[];
 for(const [action,ok] of [['confirm',true],['unsubscribe',true],['confirm',false],['unsubscribe',false]]){
  const dom=new JSDOM(fs.readFileSync('dist/marketing-preferencias.html','utf8'),{url:'https://turnia.test/marketing-preferencias.html#action='+action+'&token='+token,runScripts:'outside-only'});
  const w=dom.window,d=w.document;
  w.AbortSignal.timeout=()=>new w.AbortController().signal;
  w.fetch=async(url,args)=>{calls.push({url,args});return {ok,status:ok?200:400};};
  const previous=calls.length;
  w.eval(fs.readFileSync('dist/marketing-preferences.js','utf8'));
  assert.equal(w.location.hash,'');assert.equal(calls.length,previous,'Opening the email link alone must not change consent');
  d.querySelector('#preferenceForm').dispatchEvent(new w.Event('submit',{cancelable:true}));await flush();
  assert.equal(calls.length,previous+1);assert.deepEqual(JSON.parse(calls.at(-1).args.body),{token,action});
  assert.equal(d.querySelector('#preferenceForm').hidden,true);
  const shown=d.querySelector('#preferenceMessage').textContent;
  assert.match(shown,ok?(action==='confirm'?/confirmada/:/cancelada/):(action==='confirm'?/cambió el aviso/:/no es válido/));
  assert(!shown.includes(token));w.close();
 }
 console.log('PASS email preference links: fragments removed, no GET mutation, explicit confirmation and opt-out.');
})().catch(e=>{console.error(e);process.exitCode=1;});
