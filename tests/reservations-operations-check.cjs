const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section class="tab"><div id="operations"></div></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#operations');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/reservations-operations.js','utf8'));w.confirm=()=>true;
 const calls=[],waiting=[{id:'w',guest_name:'<img src=x>',guest_contact:'',party_size:4,earliest_local:'2099-01-01T19:00:00',latest_local:'2099-01-01T21:00:00',status:'waiting',revision:1}];
 const editor=w.TurniaBookingOperations.create({root,rpc:async(name,args)=>{calls.push({name,args});if(name==='turnia_booking_waitlist_list')return waiting;if(name==='turnia_booking_day')return {rooms:[{id:'r',name:'Salón',active:true}],tables:[{id:'t',room_id:'r',name:'Mesa 1',capacity:4,active:true}]};if(name==='turnia_booking_metrics')return {bookings:10,arrived:8,no_show:2,arrived_guests:30,scheduled_table_minutes:900};if(name==='turnia_booking_waitlist_action'){waiting.splice(0,1);return {status:'booked'};}return 'ok';}});
 editor.setContext({rid:'a',userId:'owner',allowed:true});await flush();assert.equal(root.querySelector('img'),null);assert.match(root.textContent,/20,0%/);
 const f=root.querySelector('[data-wait-id]');f.querySelector('input[name=tables]').checked=true;f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));await flush();
 const action=calls.find(c=>c.name==='turnia_booking_waitlist_action');assert.equal(action.args.p_action,'book');assert.equal(action.args.p_revision,1);assert.deepEqual(JSON.parse(JSON.stringify(action.args.p_tables)),['t']);assert.match(root.textContent,/Sin clientes en espera/);
 const metricsCalls=calls.filter(c=>c.name==='turnia_booking_metrics').length;
 editor.setContext({rid:'a',userId:'reception',allowed:true,manage:false});await flush();
 assert(root.querySelector('[data-wait="new"]'));assert(!root.querySelector('#bookingMetricsDays'));
 assert.equal(calls.filter(c=>c.name==='turnia_booking_metrics').length,metricsCalls);
 editor.setContext({rid:'b',userId:'worker',allowed:false});assert.equal(root.textContent,'');dom.window.close();
 console.log('PASS reservations operations UI: waitlist conversion, safe rendering, no-show metrics and session reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
