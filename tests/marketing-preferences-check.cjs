const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const token='a'.repeat(64),calls=[];
 for(const action of ['confirm','unsubscribe']){
  const dom=new JSDOM(fs.readFileSync('dist/marketing-preferencias.html','utf8'),{url:'https://turnia.test/marketing-preferencias.html#action='+action+'&token='+token,runScripts:'outside-only'});
  const w=dom.window,d=w.document;
  w.AbortSignal.timeout=()=>new w.AbortController().signal;
  w.fetch=async(url,args)=>{calls.push({url,args});return {ok:true};};
  const previous=calls.length;
  w.eval(fs.readFileSync('dist/marketing-preferences.js','utf8'));
  assert.equal(w.location.hash,'');assert.equal(calls.length,previous,'Opening the email link alone must not change consent');
  d.querySelector('#preferenceForm').dispatchEvent(new w.Event('submit',{cancelable:true}));await flush();
  assert.equal(calls.length,previous+1);assert.deepEqual(JSON.parse(calls.at(-1).args.body),{token,action});
  assert.equal(d.querySelector('#preferenceForm').hidden,true);
  assert.match(d.querySelector('#preferenceMessage').textContent,action==='confirm'?/confirmada/:/cancelada/);w.close();
 }
 console.log('PASS email preference links: fragments removed, no GET mutation, explicit confirmation and opt-out.');
})().catch(e=>{console.error(e);process.exitCode=1;});
