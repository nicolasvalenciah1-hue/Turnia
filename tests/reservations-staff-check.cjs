const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const {app,flush}=require('./ui-check.cjs');
(async()=>{
 const dom=new JSDOM('<section class="tab"><div id="root"></div></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#root');
 for(const file of ['menu-common.js','reservations-staff.js'])w.eval(fs.readFileSync('dist/'+file,'utf8'));
 w.confirm=()=>true;
 let deferred,fail=false;const calls=[],access=[];
 const editor=w.TurniaBookingStaff.create({root,onAccess:(ok,c)=>access.push({ok,rid:c.rid}),rpc:async(name,args)=>{
  calls.push({name,args});if(name==='turnia_booking_staff_list')return [{user_id:'staff',worker_name:'<img src=x>',allowed:false}];
  if(name==='turnia_booking_staff_set'){if(fail)throw Error('offline');return true;}
  if(args.p_restaurant==='slow')return new Promise(resolve=>{deferred=resolve;});
  return args.p_restaurant==='a';
 }});
 editor.setContext({rid:'a',userId:'owner',mode:'owner'});await flush();assert(!root.querySelector('img'));
 root.querySelector('[data-reception="toggle"]').click();await flush();assert.equal(calls.at(-1).args.p_allow,true);
 fail=true;root.querySelector('[data-reception="toggle"]').click();await flush();assert.match(root.textContent,/Actualiza antes/);assert(!root.querySelector('[data-reception="toggle"]'));
 editor.setContext({rid:'slow',userId:'worker',mode:'staff'});await flush();
 editor.setContext({rid:'b',userId:'worker',mode:'staff'});await flush();deferred(true);await flush();
 assert(!access.some(a=>a.rid==='slow'&&a.ok));assert.match(root.textContent,/No tienes permiso/);
 editor.reset();editor.setContext({rid:'a',userId:'worker',mode:'staff'});await flush();assert.equal(access.at(-1).ok,true);
 editor.reset();assert.equal(root.textContent,'');w.close();
 // Full app navigation for a personal-scope worker with an explicit grant.
 let authorized=false,requestError=false;
 const a=await app({role:'viewer',platform:false,restaurantContext:{read_scope:'personal',worker_id:'w1'},
 extraScripts:['reservations-admin.js','reservations-schedule.js','reservations-operations.js','reservations-extras.js'],rpcOverrides:{
 turnia_booking_staff_allowed:async()=>({data:authorized}),
 turnia_booking_day:async()=>({data:{rooms:[{id:'r',name:'Salón',active:true}],tables:[{id:'t',room_id:'r',name:'Mesa',active:true,capacity:4,floor_revision:0}],bookings:[]}}),
 turnia_booking_request_list:async()=>requestError?{error:{message:'offline'}}:{data:{requests:[],requests_enabled:false}},turnia_booking_schedule:async()=>({data:{blocks:[]}}),
 turnia_booking_mail_day:async()=>({data:{enabled:false,total:0,messages:[]}}),turnia_booking_waitlist_list:async()=>({data:[]}),
 turnia_booking_save:async()=>({data:{id:'new',revision:1}})
 }});
 await flush();assert(a.d.querySelector('#reservationsNav').classList.contains('hide'));
 a.d.querySelector('[data-tab="access"]').click();await flush();authorized=true;
 a.d.querySelector('#bookingStaffPanel [data-reception="reload"]').click();await flush();await flush();
 assert(!a.d.querySelector('#reservationsNav').classList.contains('hide'));
 assert(a.d.querySelector('#menuNav').classList.contains('hide'));assert(a.d.querySelector('#marketingNav').classList.contains('hide'));
 a.d.querySelector('#reservationsNav').click();await flush();await flush();
 assert(!a.d.querySelector('#reservations').classList.contains('hide'));
 assert(a.d.querySelector('[data-booking="new"]'));assert(!a.d.querySelector('[data-booking="new-room"]'));
 assert.equal(a.d.querySelector('#reservationsSchedule').textContent,'');assert.equal(a.d.querySelector('#reservationsExtras').textContent,'');
 assert(!a.calls.some(c=>c[0]==='turnia_booking_metrics'));
 const day=a.d.querySelector('#bookingDay'),selected=day.value;
 assert(day.min&&day.min<selected);day.value='2000-01-01';day.dispatchEvent(new a.w.Event('change',{bubbles:true}));
 assert.equal(a.d.querySelector('#bookingDay').value,selected);
 requestError=true;a.d.querySelector('[data-booking="reload"]').click();await flush();
 assert.match(a.d.querySelector('#reservationsAgenda').textContent,/No pudimos consultar las solicitudes/);
 assert.doesNotMatch(a.d.querySelector('#reservationsAgenda').textContent,/Recepción pública desactivada/);requestError=false;

 a.d.querySelector('[data-booking="new"]').click();const f=a.d.querySelector('#bookingForm');
 f.elements.guest_name.value='Recepción';f.elements.local_start.value='2099-01-01T19:00';f.querySelector('[name="table_ids"]').checked=true;
 f.dispatchEvent(new a.w.Event('submit',{bubbles:true,cancelable:true}));await flush();assert(a.calls.some(c=>c[0]==='turnia_booking_save'&&c[1].p_restaurant==='r1'));
 authorized=false;a.d.querySelector('[data-tab="access"]').click();await flush();await flush();
 assert(a.d.querySelector('#reservationsNav').classList.contains('hide'));assert.equal(a.d.querySelector('#reservationsAgenda').textContent,'');
 assert.equal(a.d.querySelector('#reservationsOperations').textContent,'');
 a.d.querySelector('#logout').click();await flush();assert.equal(a.d.querySelector('#bookingStaffPanel').textContent,'');assert.equal(a.errors.length,0);a.w.close();
 console.log('PASS reception: owner grant, stale responses, personal navigation, operational forms, restricted configuration, revocation and logout');
})().catch(e=>{console.error(e);process.exitCode=1;});
