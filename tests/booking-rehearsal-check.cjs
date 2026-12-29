'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const tick=()=>new Promise(resolve=>setTimeout(resolve,20));
(async()=>{
 const dom=new JSDOM('<section></section>',{url:'https://turnia.test/',runScripts:'outside-only'});
 const w=dom.window,root=w.document.querySelector('section'),calls=[];
 try{
 w.HTMLDialogElement.prototype.showModal=function(){this.open=true;};
 w.HTMLDialogElement.prototype.close=function(){this.open=false;this.dispatchEvent(new w.Event('close'));};
 for(const name of ['vendor/qrcode','menu-common','reservations-admin'])w.eval(fs.readFileSync('dist/'+name+'.js','utf8'));
 let response,resolve;
 const editor=w.TurniaReservations.create({root,rpc:async(name,args)=>{
   calls.push([name,args]);
   if(name==='turnia_booking_day')return {rooms:[],tables:[],bookings:[]};
   if(name==='turnia_booking_request_list')return {requests:[],requests_enabled:false,code:'33333333-3333-4333-8333-333333333333'};
   if(name==='turnia_booking_availability')return response;
   return {blocks:[]};
 }});
 const q=s=>root.querySelector(s),click=s=>q(s).click(),submit=async()=>{click('dialog [type=submit]');await tick();};
 const who={userId:'owner',rid:'a',allowed:true,manage:true,name:'Demo <img src=x>'};
 editor.setContext(who);await tick();q('.res-link').open=true;await tick();
 click('[data-res-link=demo]');assert(q('dialog').open);assert(!q('dialog img,dialog [type=email]'));
 const date=q('dialog [name=date]').value,guests=q('dialog [name=guests]');
 guests.value='41';await submit();assert(!calls.some(([k])=>k==='turnia_booking_availability'));
 guests.value='3';response={configured:false,slots:[]};await submit();
 assert.match(q('[data-result]').textContent,/Activa los horarios/);
 response={configured:true,slots:[]};await submit();assert.match(q('[data-result]').textContent,/No hay horarios/);
 response={configured:true,slots:['19:30','19:00','19:00','25:00'].map(t=>({local_start:date+'T'+t,tables:[{name:'Privado'}]}))};await submit();
 assert.equal(JSON.stringify(calls.at(-1)[1]),JSON.stringify({p_restaurant:'a',p_date:date,p_guests:3,p_minutes:90}));
 assert.equal(q('dialog select').textContent,'19:0019:30');assert(!q('dialog').textContent.includes('Privado'));
 click('[data-edit]');assert(q('[data-sample]').hidden);assert(!q('dialog form').hidden);
 await submit();q('dialog select').selectedIndex=1;click('[data-simulate]');
 assert.match(q('[data-summary]').textContent,/19:30 · 3 personas · 90 min/);
 assert(!q('[data-finish]').hidden);click('[data-again]');assert(q('[data-finish]').hidden);
 response=new Promise(r=>{resolve=r;});await submit();assert(q('dialog fieldset').disabled);
 click('[data-close]');resolve({configured:true,slots:[]});await tick();assert(!q('dialog'));
 click('[data-res-link=demo]');response=new Promise(r=>{resolve=r;});await submit();
 editor.setContext({...who,rid:'b'});resolve({configured:true,slots:[{local_start:date+'T19:00'}]});await tick();
 assert(!q('dialog'));assert(!root.textContent.includes('19:00'));
 editor.setContext({...who,manage:false});await tick();assert(!q('[data-res-link=demo]'));
 assert(calls.every(([name])=>['turnia_booking_day','turnia_booking_request_list','turnia_booking_schedule','turnia_booking_availability','turnia_booking_groups','turnia_booking_group_list','turnia_booking_mail_day'].includes(name)),calls.map(x=>x[0]).join(', '));
 console.log('PASS internal rehearsal: read-only, no customer input, empty slots, invalid times, reset, late responses and role isolation');
 }finally{w.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
