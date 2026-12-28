const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="reservations"></section>',{url:'https://turnia.test',runScripts:'outside-only'});
 const w=dom.window,root=w.document.querySelector('#reservations'),q=s=>root.querySelector(s);
 for(const f of ['menu-common','reservations-admin'])w.eval(fs.readFileSync('dist/'+f+'.js','utf8'));
 const rooms=['A','B'].map(id=>({id,name:id,active:true}));
 const tables=['1','2','3','4','5','6'].map(id=>({id,room_id:id==='6'?'B':'A',name:'Mesa '+id,capacity:3,active:true}));
 const calls=[];let groups=[],offline=false;
 const editor=w.TurniaReservations.create({root,manualOnly:true,rpc:async(name,p)=>{
  calls.push(name);
  if(name==='turnia_booking_day')return {tables,rooms,bookings:[]};
  if(name==='turnia_booking_group_list'){if(offline)throw Error('offline');return groups;}
  if(name==='turnia_booking_group_save'){
    assert.equal(p.p_restaurant,'local');assert.deepEqual(Array.from(p.p_tables),['1','2']);
    groups=[{id:'g1',active:p.p_active,table_ids:p.p_tables,label:p.p_label}];return 'g1';
  }
  return {blocks:[]};
 }});
 const ctx={rid:'local',userId:'owner',allowed:true,manage:true};
 editor.setContext(ctx);await flush();
 const click=key=>q('[data-booking="'+key+'"]').click();
 click('new-group');
 const form=q('#bookingGroup'),toggle=id=>form.querySelector('[value="'+id+'"]').click();
 form.elements.label.value='<img src=x> Familiar';
 toggle('1');toggle('6');form.requestSubmit();
 assert.match(form.querySelector('[role="alert"]').textContent,/mismo salón/);
 toggle('6');for(const id of ['2','3','4','5'])toggle(id);
 form.requestSubmit();assert.equal(groups.length,0);
 for(const id of ['3','4','5'])toggle(id);
 form.requestSubmit();await flush();assert.equal(groups.length,1);assert(!q('img'));
 click('new');const guest=q('[name="guest_name"]');guest.value='Prueba';
 const picker=q('#bookingGroupPicker');picker.value='g1';picker.dispatchEvent(new w.Event('change',{bubbles:true}));
 assert.equal(guest.value,'Prueba');assert.equal(root.querySelectorAll('[name="table_ids"]:checked').length,2);
 assert.match(q('#bookingCapacity').textContent,/6 cupos/);
 q('[name="table_ids"]').click();assert.equal(picker.value,'');
 click('edit-group');q('#bookingGroup [name="active"]').click();q('#bookingGroup').requestSubmit();await flush();
 assert(!groups[0].active);assert(!q('#bookingGroupPicker'));assert.equal(q('[name="guest_name"]').value,'Prueba');
 offline=true;await editor.open(true);assert(q('[data-booking="new"]'));assert(!q('[data-booking="new-group"]'));
 const count=calls.filter(n=>n==='turnia_booking_group_list').length;
 editor.setContext({...ctx,userId:'staff',manage:false});await flush();
 assert.equal(calls.filter(n=>n==='turnia_booking_group_list').length,count);
 assert(!q('[data-booking="new-group"]'));assert(!calls.some(n=>/mail|request_list|guarantee|booking_save/.test(n)));
 w.close();console.log('PASS saved table groups, room and count constraints, capacity, edit, deactivation, offline fallback and reception isolation');
})().catch(e=>{console.error(e);process.exitCode=1;});
