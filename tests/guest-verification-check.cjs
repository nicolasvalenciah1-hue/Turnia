'use strict';
const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const dom=new JSDOM('<div id="check"></div>',{url:'https://turnia.test/',runScripts:'outside-only'});
 const w=dom.window,d=w.document,values=[],options=[];
 w.eval(fs.readFileSync('dist/guest-verification.js','utf8'));
 assert(!d.querySelector('script'));
 const step=()=>new Promise(r=>setImmediate(r));
 const check=w.TurniaVerification.create('check','fixture','booking_slots',v=>values.push(v));
 const retry=d.querySelector('button[data-verify]');
 assert.equal(retry.type,'button');
 d.querySelector('script').onerror();await step();
 assert(!retry.hidden);assert.equal(values.at(-1),'');
 retry.click();
 w.turnstile={render:(el,opts)=>{options.push(opts);return options.length;},remove:()=>{}};
 d.querySelector('script').onload();await step();
 assert.equal(options[0].action,'booking_slots');
 options[0].callback('first');assert.equal(values.at(-1),'first');
 for(const reason of ['expired','error','timeout','unsupported']){
  const last=options.at(-1);
  last[reason+'-callback']();
  assert(!retry.hidden);assert.equal(values.at(-1),'');
  retry.click();assert(retry.hidden);
  last.callback('stale');assert.equal(values.at(-1),'');
  options.at(-1).callback('current');assert.equal(values.at(-1),'current');
 }
 await check.reset();options.at(-1).callback('a'.repeat(2049));
 assert(!retry.hidden);assert.equal(values.at(-1),'');
 check.remove();options.at(-1).callback('removed');assert.equal(values.at(-1),'');
 assert(!d.querySelector('button'));w.close();
 console.log('PASS guest verification: lazy script, loader failure, retry, expired challenge, unsupported client and stale tokens');
})().catch(e=>{console.error(e);process.exitCode=1;});
