const {app,flush}=require('./ui-check.cjs'),{JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const page=new JSDOM(fs.readFileSync('dist/registro.html','utf8'),{runScripts:'outside-only',url:'https://turnia.test/registro.html'});
 const site=page.window.document;
 assert.match(site.body.textContent,/90 días gratis/);
 assert.match(site.body.textContent,/Precio mensual por confirmar/);
 assert(!/\$5\.000|39\.990|pendiente de pago/.test(site.body.textContent));
 assert(!site.querySelector('form,input[type=email]'));
 page.window.eval(fs.readFileSync('dist/registro.js','utf8'));
 const input=site.querySelector('#amount');
 input.value='100000';input.dispatchEvent(new page.window.Event('input'));
 assert.match(site.querySelector('#kitchen').textContent,/20\.000/);
 assert.match(site.querySelector('#salon').textContent,/80\.000/);
 const link=site.querySelector('a[href*="acceso=invitacion"]').href;
 page.window.close();
 const guest=await app({loggedIn:false,platform:false,initialUrl:link});
 assert(!guest.d.querySelector('#inviteBox').classList.contains('hide'));
 assert(!guest.calls.find(([name])=>name==='signup'));
 guest.w.close();
 const email='prueba@example.test';
 for(const allowed of [true,false]){
  const {w,d,calls,errors,sb}=await app({platform:true,rpcOverrides:{
   turnia_notifications_access:async()=>({data:allowed}),
   turnia_owner_memberships:async()=>({data:{restaurants:[{access:'active',status:'current',payment:'trial',name:'<img src=x>',expires_at:'2027-03-20T12:00:00Z'}]}}),
   turnia_issue_trial:async()=>({data:{duration_days:90,price_clp:0,payment_status:'trial',email,token:'a'.repeat(64),expires_at:'2027-01-04T00:00:00Z'}})
  }});
  const id=k=>d.getElementById(k);
  assert.equal(id('trial90Option').disabled,!allowed);
  assert.equal(id('trialOverview').classList.contains('hide'),!allowed);
  id('trialOverview').open=true;await flush();
  assert.equal(calls.some(c=>c[0]==='turnia_owner_memberships'),allowed);
  if(allowed){assert.match(id('trialRows').textContent,/1 en curso/);assert(!id('trialRows').querySelector('img'));}
  const change=(k,x)=>{id(k).value=x;id(k).dispatchEvent(new w.Event('change'));};
  change('membershipDuration','trial90');change('adminRole','viewer');
  assert.equal(id('membershipDuration').value,'30');
  change('adminRole','restaurant_owner');id('adminEmail').value=email;
  if(allowed){change('membershipDuration','trial90');assert(!id('trial90Hint').classList.contains('hide'));}
  else id('membershipDuration').value='trial90';
  const mail=[];
  sb.functions={invoke:async(name)=>{mail.push(name);return {data:{status:'accepted_by_smtp'}};}};
  id('adminInvite').click();await flush();
  assert.equal(calls.filter(c=>c[0]==='turnia_issue_trial').length,Number(allowed));
  assert(!calls.some(c=>c[0]==='propina_issue_membership_invitation'));
  assert.equal(mail.length,Number(allowed));
  if(allowed)assert.match(id('inviteResult').textContent,/Prueba gratuita de 90 días/);
  id('logout').click();await flush();assert.equal(id('trialRows').textContent,'');
  assert.equal(errors.length,0);w.close();
 }
 const a=await app({platform:false,rpcOverrides:{
  turnia_booking_day:async()=>({data:{tables:[],rooms:[],bookings:[]}}),
  turnia_booking_mail_day:async()=>({data:{total:0,enabled:false,messages:[]}}),
  turnia_booking_request_list:async()=>({data:{requests:[],requests_enabled:false}}),
  turnia_coupon_staff_list:async()=>({data:[]})
 }});
 a.d.getElementById('reservationsNav').click();await flush();
 assert(a.d.querySelector('#bookingMail'));
 assert.match(a.d.querySelector('#reservationsAgenda').textContent,/Recepción pública desactivada/);
 a.d.querySelector('[data-tab="access"]').click();await flush();
 assert(a.calls.some(c=>c[0]==='turnia_coupon_staff_list'));
 assert(!a.calls.some(c=>c[0].includes('dispatch')||c[0].includes('request_review')));
 assert.equal(a.errors.length,0);a.w.close();
 console.log('PASS trial presentation, registration, role checks, invitation, owner overview, paused booking inbox and coupon permissions');
})().catch(e=>{console.error(e);process.exitCode=1;});
