const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="reservations"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#reservations');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/reservations-admin.js','utf8'));w.confirm=()=>true;
 const calls=[],sample={rooms:[{id:'r',name:'<img src=x>',active:true}],tables:[{id:'t',room_id:'r',name:'Mesa 1',capacity:4,active:true}],bookings:[]};
 const editor=w.TurniaReservations.create({root,rpc:async(name,args)=>{calls.push({name,args});return name==='turnia_booking_day'?sample:{id:'b',revision:1};}});
 editor.setContext({rid:'local-a',userId:'owner',name:'Local A',allowed:true});await flush();
 assert.equal(root.querySelector('img'),null);
 root.querySelector('[data-booking="new"]').click();let f=root.querySelector('#bookingForm');f.elements.guest_name.value='Cliente prueba';f.elements.party_size.value='3';f.elements.local_start.value='2099-01-01T19:00';f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));await flush();
 const sent=calls.find(c=>c.name==='turnia_booking_save');assert(sent);assert.equal(sent.args.p_document.party_size,3);assert.equal(sent.args.p_document.local_start,'2099-01-01T19:00');assert.equal(sent.args.p_restaurant,'local-a');
 assert.equal(root.querySelector('#bookingForm'),null);
 root.querySelector('[data-booking="new-room"]').click();f=root.querySelector('#bookingRoom');f.elements.name.value='Terraza';f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));await flush();assert(calls.some(c=>c.name==='turnia_booking_room_save'&&c.args.p_name==='Terraza'));
 editor.setContext({rid:'local-b',userId:'worker',allowed:false});assert.equal(root.textContent,'');dom.window.close();
 console.log('PASS reservations UI: room configuration, manual booking, safe rendering and tenant reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
