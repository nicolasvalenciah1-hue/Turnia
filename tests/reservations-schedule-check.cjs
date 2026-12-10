const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section class="tab"><div id="schedule"></div></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#schedule');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/reservations-schedule.js','utf8'));
 const calls=[],schedule={enabled:false,week:Array.from({length:7},()=>[]),special:null,blocks:[]};
 const editor=w.TurniaBookingSchedule.create({root,rpc:async(name,args)=>{calls.push({name,args});if(name==='turnia_booking_schedule')return schedule;if(name==='turnia_booking_day')return {tables:[{id:'t',name:'Mesa 1',capacity:4}]};if(name==='turnia_booking_availability')return {configured:true,slots:[{local_start:'2099-01-01T19:00',tables:[{room:'<img src=x>',name:'Mesa 1',capacity:4}]}]};return true;}});
 const submit=id=>root.querySelector('#'+id).dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));
 editor.setContext({rid:'a',userId:'owner',allowed:true});await flush();
 let f=root.querySelector('#bookingHours');f.elements.day0.value='12:00-16:00, 19:00-01:00';f.elements.enabled.checked=true;submit('bookingHours');await flush();
 const saved=calls.find(c=>c.name==='turnia_booking_hours_save');assert(saved);assert.deepEqual(JSON.parse(JSON.stringify(saved.args.p_week[0])),[[720,960],[1140,1500]]);
 submit('bookingSpecial');await flush();assert(calls.some(c=>c.name==='turnia_booking_special_save'&&c.args.p_windows.length===0));
 f=root.querySelector('#bookingFind');f.elements.guests.value='4';submit('bookingFind');await flush();assert.match(root.textContent,/19:00/);assert.equal(root.querySelector('img'),null);
 editor.setContext({rid:'b',userId:'worker',allowed:false});assert.equal(root.textContent,'');dom.window.close();
 console.log('PASS reservation schedule UI: split service, special closures, search and workspace isolation');
})().catch(e=>{console.error(e);process.exitCode=1;});
