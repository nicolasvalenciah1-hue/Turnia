const assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom');
const pause=()=>new Promise(resolve=>setTimeout(resolve,35));
(async()=>{
 const dom=new JSDOM('<section id="reservations"></section>',{url:'https://turnia.test/',runScripts:'outside-only'});
 const w=dom.window,d=w.document,root=d.querySelector('section');
 try{
 w.structuredClone=structuredClone;w.confirm=()=>true;
 w.HTMLDialogElement.prototype.showModal=function(){this.open=true;};
 w.HTMLDialogElement.prototype.close=function(){this.open=false;};
 for(const module of ['menu-common','plan-symbols','room-plan','reservations-admin'])w.eval(fs.readFileSync('dist/'+module+'.js','utf8'));
 const room={id:'a',active:true,name:'Salón <img src=x>',plan_revision:2,floor_plan:{rows:4,cols:6,marks:{4:'bar'}}};
 const table={id:'t',name:'Prueba 01',active:true,room_id:room.id,capacity:4,floor_slot:1,floor_revision:7};
 const calls=[];
 const editor=w.TurniaReservations.create({root,rpc:async(name,args)=>{
  if(name==='turnia_booking_day')return {rooms:[room],tables:[table],bookings:[]};
  if(name==='turnia_plan_save'){
   calls.push(args);
   const item=args.p_tables[0];table.floor_slot=item.slot;table.plan_shape=item.shape;table.floor_revision++;
   room.floor_plan=args.p_plan;room.plan_revision++;return room.plan_revision;
  }
  return {blocks:[],requests:[]};
 }});
 const q=s=>root.querySelector(s),click=s=>{assert(q(s),s);q(s).click();};
 const account={userId:'x',rid:'one',allowed:true,manage:true};
 editor.setContext(account);await pause();q('#bookingFloor').open=true;await pause();
 assert(!q('img'));assert.equal(q('.tp-desk strong').textContent,'01');click('[data-cmd=edit]');click('dialog [data-pos="1"]');
 click('dialog [data-shape=round]');click('dialog [data-pos="2"]');
 click('dialog [data-tool=door]');click('dialog [data-pos="3"]');
 click('dialog [data-cmd=undo]');assert(!q('dialog .tp-door'));click('dialog [data-cmd=redo]');
 click('dialog [data-tool=pillar]');click('dialog [data-pos="5"]');
 click('dialog [data-pos="5"]');click('dialog [data-pos="6"]');
 click('dialog [data-tool=window]');click('dialog [data-pos="7"]');
 assert(q('dialog [data-pos="6"] .tp-pillar svg'));assert(!q('dialog [data-pos="5"] .tp-pillar'));
 assert.equal(q('dialog [data-pos="6"]').getAttribute('aria-label'),'Pilar');
 assert.equal(q('dialog [data-pos="6"]').textContent,'');
 click('dialog [data-cmd=save]');await pause();
 assert.equal(calls.length,1);const [payload]=calls;
 assert.equal(payload.p_revision,2);assert.equal(payload.p_restaurant,'one');assert.equal(payload.p_room,'a');
 assert.equal(payload.p_plan.marks[6],'pillar');assert.equal(payload.p_plan.marks[7],'window');
 assert.deepEqual({...payload.p_tables[0]},{id:'t',slot:2,revision:7,shape:'round'});
 assert(q('[data-pos="2"] .tp-round'));assert(q('[data-pos="3"] .tp-door'));
 assert.equal(q('.tp-desk strong').textContent,'01');click('[data-cmd=edit]');click('dialog [data-pos="2"]');click('dialog [data-cmd=remove]');
 click('dialog [data-cmd=cancel]');assert(q('[data-pos="2"] .tp-round'));
 editor.setContext({...account,manage:false});await pause();q('#bookingFloor').open=true;await pause();
 assert(!q('[data-cmd=edit]'));assert(q('.tp-bar'));assert.equal(calls.length,1);
 editor.reset();assert(!q('.tp'));
 console.log('PASS room editor: read-only reception, move, shape, markers, undo, redo, cancellation, save and reset.');
 }finally{w.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
