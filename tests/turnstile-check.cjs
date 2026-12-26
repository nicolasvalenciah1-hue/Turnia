'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const read=file=>fs.readFileSync('dist/'+file,'utf8');
const tick=()=>new Promise(r=>setImmediate(r));
(async()=>{
  const dom=new JSDOM(read('verificar-turnia.html'),{url:'https://turnia-kkbm.onrender.com/verificar-turnia.html',runScripts:'outside-only'});
  const w=dom.window,$=id=>w.document.getElementById(id);
  const calls=[],widgets=[];
  w.turnstile={render(id,opts){widgets.push(opts);return widgets.length;},remove(){}};
  w.AbortSignal.timeout=()=>new w.AbortController().signal;
  let reply={verified:true,action:'check_booking'};
  w.fetch=async(url,options)=>{
    calls.push({url,options});
    return Response.json(reply);
  };
  w.eval(read('guest-verification.js'));
  w.eval(read('verificar-turnia.js'));
  assert.equal(widgets.length,0);
  $('start').click();await tick();
  assert.equal(widgets[0].action,'check_booking');
  widgets[0].callback('a');widgets[0].callback('stale');await tick();
  assert.equal(calls.length,1);
  assert.equal($('booking').dataset.state,'ok');
  assert.equal(widgets[1].action,'check_club');
  assert.equal(widgets[1].sitekey,widgets[0].sitekey);
  widgets[1].callback('b');await tick();
  assert.equal($('club').dataset.state,'error');
  $('start').click();await tick();
  reply={verified:true,action:'check_club'};
  widgets[2].callback('c');await tick();
  assert.equal($('club').dataset.state,'ok');
  assert.equal($('start').hidden,false);
  assert.deepEqual(calls.map(({url})=>new URL(url).pathname.split('/').pop()),['turnia-booking-guest','turnia-marketing-signup','turnia-marketing-signup']);
  for(const {url,options} of calls){
    assert.equal(new URL(url).search,'?check=turnstile');
    assert.deepEqual(Object.keys(JSON.parse(options.body)),['captcha']);
    assert.equal(options.credentials,'omit');
  }
  w.close();
  console.log('PASS Turnstile check: separate actions, retry, no customer payload');
})().catch(e=>{console.error(e);process.exitCode=1;});
