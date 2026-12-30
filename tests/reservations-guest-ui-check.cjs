const {JSDOM}=require('jsdom');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const code='11111111-1111-4111-8111-111111111111';
const tick=()=>new Promise(resolve=>setImmediate(resolve));
(async()=>{
 const dom=new JSDOM(fs.readFileSync('dist/reservar.html','utf8'),{url:'https://turnia.test/reservar.html?c='+code,runScripts:'outside-only'});
 const w=dom.window,d=w.document,$=id=>d.getElementById(id);
 const search=$('bookingGuestSearch'),request=$('bookingGuestRequest');
 const calls=[],widgets=new Map();
 w.turnstile={
  render(id,opts){widgets.set(id,opts);opts.callback('synthetic');return id;},
  reset(id){widgets.get(id).callback('synthetic');}
 };
 let failOnce=true,conflict=false;
 w.fetch=async(url,opts)=>{
  const b=JSON.parse(opts.body);
  calls.push(b);
  const result={
   config:{notice:{code,purpose:'booking',restaurant:'Local de prueba',url:'https://example.test/privacy',version:'test',text:'Aviso de reserva'},name:'Local de prueba',privacy_url:'https://example.test/privacy',advance_days:30,captcha_site_key:'test'},
   slots:{duration_minutes:90,slots:[b.date+'T19:00',b.date+'T19:00',b.date+'T24:70','2001-01-01T10:00',null]},
   request:{received:true,confirmed:false}
  };
  if(b.action==='request'&&failOnce){failOnce=false;throw Error('offline');}
  if(b.action==='request'&&conflict)return {ok:false,status:409};
  return {ok:true,json:async()=>result[b.action]};
 };
 w.eval(fs.readFileSync('dist/guest-verification.js','utf8'));
 w.eval(fs.readFileSync('dist/reservations-guest.js','utf8'));await tick();
 assert.equal($('bookingGuestContent').hidden,false);
 assert.match(search.elements.date.value,/^\d{4}-\d{2}-\d{2}$/);
 const submit=async form=>{form.querySelector('button[type=submit]').click();await tick();};
 await submit(search);
 assert.match($('bookingSelection').textContent,/2 personas/);
 assert.equal(d.activeElement,$('bookingSelection'));
 assert.equal(request.elements.start.options.length,1);
 assert.match($('bookingReview').textContent,/19:00.*90 min/);
 request.elements.privacy.checked=true;
 search.elements.date.dispatchEvent(new w.Event('input',{bubbles:true}));
 assert(!request.elements.privacy.checked&&request.hidden);
 assert.equal($('bookingReview').textContent,'');
 search.elements.guests.value='3';
 search.elements.guests.dispatchEvent(new w.Event('input',{bubbles:true}));
 assert(request.hidden);
 assert.equal(request.elements.start.options.length,0);
 await submit(search);
 assert.match($('bookingSelection').textContent,/3 personas/);
 request.elements.name.value='Persona de prueba';
 request.elements.email.value='test@example.test';
 await submit(request);
 assert.equal(calls.length,3);
 request.elements.privacy.checked=true;
 await submit(request);
 assert.equal(d.activeElement,$('bookingGuestNotice'));
 assert.match(d.activeElement.textContent,/sin confirmar/);
 assert.equal(request.hidden,false);
 request.elements.email.value='otro@example.test';
 await submit(request);
 assert.equal(calls.length,4,'Changed details cannot silently reuse the first request');
 assert.match($('bookingGuestNotice').textContent,/cambiaste/i);
 request.elements.email.value='test@example.test';
 await submit(search);
 assert.equal(request.elements.privacy.autocomplete,'off');
 assert(!request.elements.privacy.checked);
 request.elements.privacy.checked=true;
 w.dispatchEvent(new w.PageTransitionEvent('pageshow',{persisted:true}));
 assert(!request.elements.privacy.checked);
 request.elements.privacy.checked=true;
 conflict=true;
 await submit(request);
 assert.equal(calls[5].request_id,calls[3].request_id,'Keep original ID even after refreshing availability');
 assert.equal(request.hidden,true);
 assert.match($('bookingGuestNotice').textContent,/horarios/i);
 conflict=false;
 await submit(search);
 assert(!request.elements.privacy.checked);
 request.elements.privacy.checked=true;
 await submit(request);
 assert.notEqual(calls[7].request_id,calls[5].request_id);
 assert.equal(calls[7].guests,3);
 assert.equal(calls[7].privacy_ack,true);assert.equal(calls[7].notice.text,$('bookingConsentText').textContent);
 assert(!('consent' in calls[7]));
 assert.equal($('bookingGuestResend').hidden,false);
 assert.match($('bookingGuestNotice').textContent,/espera la confirmación/);
 dom.window.close();
 const openPage=async(extra)=>{
  const screen=new JSDOM(fs.readFileSync('dist/reservar.html','utf8'),{url:'https://turnia.test/reservar.html?c='+code+extra,runScripts:'outside-only'});
  const client=screen.window,doc=client.document;
  const requests=[];
  client.fetch=async(url,opts)=>{requests.push(JSON.parse(opts.body));return {ok:false,status:503};};
  client.eval(fs.readFileSync('dist/reservations-guest.js','utf8'));await tick();
  return {client,doc,requests};
 };
 const closed=await openPage('');
 assert.deepEqual(closed.requests,[{code,action:'config'}]);
 assert(closed.doc.querySelector('#bookingGuestContent').hidden);
 assert(!closed.doc.querySelector('#bookingUnavailable').hidden);
 assert(closed.doc.querySelector('#bookingDemo').hidden);
 assert.equal(closed.doc.querySelector('#bookingDemoLink').href,'https://turnia.test/reservar.html?c='+code+'&demo=1');
 closed.client.close();
 const demo=await openPage('&demo=1');
 const form=demo.doc.querySelector('#bookingGuestSearch'),choice=demo.doc.querySelector('#bookingGuestRequest');
 assert.equal(demo.doc.querySelector('#bookingDemo').hidden,false);
 assert(!demo.doc.querySelector('[name=email],[name=name],[name=privacy]'));
 assert.equal(demo.doc.querySelector('#bookingLiveLink').href,'https://turnia.test/reservar.html?c='+code);
 form.elements.guests.value='3';form.querySelector('button').click();await tick();
 assert.equal(choice.hidden,false);choice.elements.start.selectedIndex=1;choice.elements.start.dispatchEvent(new demo.client.Event('change'));
 choice.querySelector('button').click();await tick();
 assert.match(demo.doc.querySelector('#bookingGuestNotice').textContent,/Simulación terminada.*3 personas.*19:00.*No se envió/);
 assert.equal(choice.hidden,true);assert.equal(demo.requests.length,0);
 assert.equal(demo.client.localStorage.length,0);assert.equal(demo.client.sessionStorage.length,0);
 demo.client.close();
 console.log('PASS public booking UI: changed party, privacy, retry with same ID and pending confirmation');
})().catch(e=>{console.error(e);process.exitCode=1;});
