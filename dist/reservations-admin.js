'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const labels={pending:'Pendiente',confirmed:'Confirmada',seated:'En mesa',completed:'Finalizada',cancelled:'Cancelada',no_show:'No llegó'};
 const localParts=d=>Object.fromEntries(new Intl.DateTimeFormat('en-CA',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',hourCycle:'h23'}).formatToParts(d).map(p=>[p.type,p.value]));
 const localDate=d=>{const p=localParts(d);return p.year+'-'+p.month+'-'+p.day;};
 const localTime=d=>{const p=localParts(d);return p.hour+':'+p.minute;};
 const firstReceptionDay=()=>{
  const d=new Date(localDate(new Date())+'T12:00:00Z');
  d.setUTCDate(d.getUTCDate()-1);return d.toISOString().slice(0,10);
 };
 const newId=()=>crypto.randomUUID();
 const idsFor=b=>Array.isArray(b.table_ids)&&b.table_ids.length?b.table_ids:[b.table_id];
 function create({root,rpc,manualOnly=false,onSessionError=()=>{}}){
 const desk=window.TurniaDesk?.create({root,rpc,onSessionError,today:()=>localDate(new Date()),selectDay:value=>{
  if(busy||!canDiscard())return false;
  day=value;filter=emptyFilter();clearBooking();void open(true);return true;
 }});
 const board=window.TurniaServiceBoard?.create({root,rpc,onSessionError});
 let ctx={allowed:false},version=0,busy=false,data=null,day=localDate(new Date()),notice='',draft=null,roomDraft=null,tableDraft=null,requests=null;
 const valid=v=>version===v&&ctx.allowed;
 const manualAgenda=()=>manualOnly||ctx.manage===false;
 const emptyFilter=()=>({search:'',room:'',status:''});
 let filter=emptyFilter();
 // Floor positions and bookings are independent. Never infer availability from a blank time line.
 const freshFloor=()=>({room:'',selected:'',expanded:false,rows:4,blocks:null,view:null});
 let floor=freshFloor();
 async function readBlocks(v){
   floor.blocks=null;
   try{
     const s=await rpc('turnia_booking_schedule',{p_restaurant:ctx.rid,p_date:day});
     if(valid(v)&&Array.isArray(s?.blocks))floor.blocks=s.blocks;
   }catch(e){if(valid(v))onSessionError(e);}
 }
 function floorPanel(){
   if(!active().length||draft||roomDraft||tableDraft)return '';
   return '<details class="panel" id="bookingFloor" '+(floor.expanded?'open':'')+'><summary>Plano de mesas</summary><div id="roomPlan"></div></details>';
 }
 function showFloor(focus){
   const panel=root.querySelector('#roomPlan');
   if(!panel||!data||!ctx.allowed)return;
   const all=active(),rooms=data.rooms.filter(r=>all.some(t=>t.room_id===r.id));
   if(!rooms.some(r=>r.id===floor.room))floor.room=rooms[0].id;
   const list=all.filter(t=>t.room_id===floor.room);
   if(!floor.view)floor.view=ctx.manage===false&&window.matchMedia?.('(max-width: 700px)').matches?'list':'map';
   const compact=floor.view==='list';
   const chosen=list.find(t=>t.id===floor.selected);
   const placed=new Map(list.filter(t=>t.floor_slot).map(t=>[t.floor_slot,t]));
   const rows=Math.max(floor.rows,Math.ceil(Math.max(0,...placed.keys())/6));
   const editable=!compact&&ctx.manage!==false&&list.every(t=>Number.isInteger(t.floor_revision));
   const period=b=>[b.starts_at,b.ends_at].map(stamp=>{
     const d=new Date(stamp),date=localDate(d);
     return (date===day?'':date.slice(5)+' ')+localTime(d);
   }).join('–');
   function tile(t){
     const bookings=data.bookings.filter(b=>states[b.status]&&idsFor(b).includes(t.id));
     const blocks=(floor.blocks||[]).filter(b=>!b.table_id||b.table_id===t.id);
     const state=bookings.some(b=>b.status==='seated')?'seated':blocks.length?'blocked':bookings.length?'planned':'idle';
     return '<button type="button" data-floor-table="'+esc(t.id)+'" data-kind="'+state+'" aria-pressed="'+(chosen===t)+'" '+(busy?'disabled':'')+'>'+
       '<strong>'+esc(t.name)+'</strong><span>'+esc(t.capacity)+' plazas</span><small>'+
       [bookings.length?bookings.length+' res.':'',blocks.length?'Bloqueo':'',state==='seated'?'En mesa':''].filter(Boolean).join(' · ')+'</small></button>';
   }
   const unplaced=list.filter(t=>!t.floor_slot);
   const slots=compact?'':Array.from({length:rows*6},(_,i)=>{
     const n=i+1,t=placed.get(n);
     if(t)return tile(t);
     return '<button type="button" data-slot="'+n+'" aria-label="Fila '+(Math.floor(i/6)+1)+', columna '+(i%6+1)+'" '+(!chosen||!editable||busy?'disabled':'')+'>'+(chosen&&editable?'+':'·')+'</button>';
   }).join('');
   let detail='';
   if(chosen){
     const lines=data.bookings.filter(b=>idsFor(b).includes(chosen.id)&&states[b.status])
       .map(b=>[b.starts_at,period(b)+' · '+labels[b.status]+' · '+b.party_size+' personas']);
     for(const block of floor.blocks||[])if(!block.table_id||block.table_id===chosen.id)
       lines.push([block.starts_at,period(block)+' · Bloqueo']);
     lines.sort((a,b)=>Date.parse(a[0])-Date.parse(b[0]));
     detail='<h3>'+esc(chosen.name)+' · '+esc(chosen.capacity)+' plazas</h3>'+
       (lines.length?'<ul>'+lines.map(([,s])=>'<li>'+esc(s)+'</li>').join('')+'</ul>':'<p>Sin reservas activas para esta fecha.</p>')+
       (editable?'<p>Elige una casilla vacía para guardar la posición de esta mesa en el salón para todas las fechas.</p>':'')+
       (chosen.floor_slot&&editable?'<button type="button" class="secondary small" data-slot="">Quitar del plano</button> ':'')+
       '<button type="button" class="ghost small" data-floor-cancel>Cancelar selección</button>';
   }
   const scroll=panel.querySelector('.floor-scroll');
   const previous=scroll&&{room:scroll.dataset.room,left:scroll.scrollLeft,top:scroll.scrollTop};
   const views=['list','map'].map(v=>'<button type="button" class="secondary small" data-floor-view="'+v+'" aria-pressed="'+(floor.view===v)+'">'+(v==='list'?'Lista':'Plano')+'</button>').join('');
   const room=rooms.find(r=>r.id===floor.room);
   const enhanced=window.TurniaPlan&&room?.floor_plan&&Number.isInteger(room.plan_revision);
   const custom=!compact&&enhanced;
   const layout=custom?'<div data-plan-host></div>':compact?'<div class="floor-list">'+list.map(t=>'<div>'+tile(t)+(chosen===t?'<div aria-live="polite" class="floor-info">'+detail+'</div>':'')+'</div>').join('')+'</div>':
     (unplaced.length?'<h3>Sin ubicar</h3><div class="floor-tray">'+unplaced.map(tile).join('')+'</div>':'')+
     '<div aria-live="polite">'+detail+'</div><div class="floor-scroll" tabindex="0" aria-label="Distribución de mesas"><div class="floor-grid">'+slots+'</div></div>'+
     (rows<24&&editable?'<button type="button" class="secondary small" data-more-row="'+rows+'">Añadir fila</button>':'');
   panel.innerHTML='<label>Salón del plano<select id="floorRoom">'+rooms.map(r=>option(r.id,r.name,floor.room)).join('')+'</select></label>'+
     '<div class="floor-views" role="group" aria-label="Vista de mesas">'+views+'</div>'+
     (custom?'':'<p class="state-text">Selecciona una mesa para ver sus horarios en Chile. La vista no confirma disponibilidad.</p>')+
     (floor.blocks===null?'<p role="alert">No se pudieron verificar los bloqueos. Actualiza la agenda.</p>':'')+
     (!compact&&ctx.manage!==false&&!editable?'<p>La edición del plano requiere la actualización de la base de datos.</p>':'')+layout;
   if(custom){
     const rid=ctx.rid,gen=version;
     const tables=list.map(t=>{
       const activeBookings=data.bookings.filter(b=>states[b.status]&&idsFor(b).includes(t.id));
       const blocks=(floor.blocks||[]).filter(b=>!b.table_id||b.table_id===t.id);
       const kind=activeBookings.some(b=>b.status==='seated')?'seated':blocks.length?'blocked':activeBookings.length?'planned':'idle';
       const details=activeBookings.map(b=>period(b)+' · '+labels[b.status]+' · '+b.party_size+' personas');
       details.push(...blocks.map(b=>period(b)+' · Bloqueo'));
       return {...t,kind,details:details.length?details:['Sin reservas activas para esta fecha.']};
     });
     window.TurniaPlan.mount(panel.querySelector('[data-plan-host]'),{room,tables,editable:editable&&!busy,
       save:async({plan,tables})=>{
         if(!valid(gen)||busy||ctx.rid!==rid||ctx.manage===false||floor.room!==room.id)throw Error('Actualiza el salón');
         try{return await rpc('turnia_plan_save',{p_restaurant:rid,p_room:room.id,p_revision:room.plan_revision,p_plan:plan,p_tables:tables});}
         catch(e){if(valid(gen))onSessionError(e);throw e;}
       },
       afterSave:()=>{if(valid(gen)){floor.expanded=true;void open(true);}}
     });
   }
   const next=panel.querySelector('.floor-scroll');
   if(next&&previous&&previous.room===floor.room){
     next.scrollLeft=previous.left;
     next.scrollTop=previous.top;
   }
   if(next)next.dataset.room=floor.room;
   if(focus)Array.from(panel.querySelectorAll('[data-floor-table]')).find(b=>b.dataset.floorTable===focus)?.focus({preventScroll:true});
 }
 root.addEventListener('change',e=>{
   if(e.target.id!=='floorRoom'||!ctx.allowed||!data)return;
   floor.room=e.target.value;floor.selected='';floor.rows=4;showFloor();
   root.querySelector('#floorRoom')?.focus();
 });
 root.addEventListener('click',e=>{
   const b=e.target.closest('#roomPlan button');
   if(!b||busy||!ctx.allowed||!data||b.disabled||b.closest("[data-plan-host]"))return;
   if(b.dataset.floorView){
     const mode=b.dataset.floorView;
     if(!['map','list'].includes(mode)||mode===floor.view)return;
     floor.view=mode;floor.selected='';showFloor();
     root.querySelector('[data-floor-view="'+mode+'"]')?.focus({preventScroll:true});
     return;
   }
   if(b.hasAttribute('data-slot')){
     if(ctx.manage===false||floor.view!=='map')return;
     const t=active().find(t=>t.room_id===floor.room&&t.id===floor.selected);
     if(!t||!Number.isInteger(t.floor_revision))return;
     const slot=b.dataset.slot?Number(b.dataset.slot):null;
     void act('turnia_floor_move',{p_room:t.room_id,p_table:t.id,p_revision:t.floor_revision,p_slot:slot},()=>{floor.selected='';});
     return;
   }
   const focus=b.dataset.floorTable||floor.selected;
   if(b.dataset.moreRow)floor.rows=Math.min(24,Number(b.dataset.moreRow)+1);
   else floor.selected=b.dataset.floorTable===floor.selected?'':b.dataset.floorTable||'';
   showFloor(focus);
 });
 let mail=null,mailExpanded=false;
 const mailKinds={verify:'Verificación de correo',accepted:'Confirmación o actualización',declined:'Solicitud rechazada',reminder:'Recordatorio',cancelled:'Cancelación'};
 const mailStates={queued:'Pendiente de envío',scheduled:'Previsto para más adelante',processing:'En proceso',accepted:'Aceptado por el proveedor',failed:'Falló el envío',uncertain:'Resultado por comprobar',skipped:'Omitido',expired:'Venció sin enviarse',obsolete:'Ya no corresponde enviar'};
 const stamp=value=>{
   if(!value)return '—';
   const date=new Date(value);
   return Number.isFinite(date.getTime())?new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',dateStyle:'short',timeStyle:'short'}).format(date):'—';
 };
 async function readMail(v){
   mail=null;
   try{
     const value=await rpc('turnia_booking_mail_day',{p_restaurant:ctx.rid,p_date:day});
     if(valid(v)&&Array.isArray(value?.messages)&&Number.isFinite(value.total))mail=value;
   }catch(e){if(valid(v))onSessionError(e);}
 }
 function mailPanel(){
   if(!data)return '';
   if(!mail)return '<div class="panel desk-web"><h2>Correos de reservas</h2><p role="status">No pudimos consultar los correos. Pulsa Actualizar para volver a comprobarlos.</p></div>';
   const cards=mail.messages.map(m=>{
     const outcome=mailStates[m.display_status]||'Estado por comprobar';
     const warning=['uncertain','failed','expired'].includes(m.display_status)?
       '<p>Comprueba el envío antes de contactar al cliente. Un resultado incierto puede corresponder a un correo enviado.</p>':'';
     return '<article class="booking-room"><h3>'+esc(m.guest_name)+'</h3><p>'+esc(mailKinds[m.kind]||'Correo de reserva')+' · <strong>'+esc(outcome)+'</strong></p>'+
       '<p class="state-text">'+(m.booking_revision!=null?'Versión de reserva '+esc(String(m.booking_revision))+' · ':'')+
       (m.previous_version?'Versión anterior · ':'')+'Intento de mensaje '+esc(String(m.generation))+'</p>'+
       '<p class="state-text">Previsto '+esc(stamp(m.due_at))+
       (m.attempted_at?' · Inicio del intento '+esc(stamp(m.attempted_at)):'')+
       (m.finished_at?' · Registro del resultado '+esc(stamp(m.finished_at)):'')+'</p>'+warning+'</article>';
   }).join('');
   return '<details class="panel" id="bookingMail" '+(mailExpanded?'open':'')+'><summary style="cursor:pointer;font-weight:700;padding:8px 0">Correos de reservas · '+Number(mail.total)+' registros</summary>'+
     '<p>Horarios en Chile continental. La aceptación del proveedor no acredita entrega ni lectura del cliente.</p>'+
     (!mail.enabled?'<p class="notice">Los correos transaccionales están deshabilitados para este restaurante.</p>':'<p class="state-text">El restaurante tiene habilitados estos correos. Su salida depende también de la configuración del servicio.</p>')+
     '<p class="state-text">Incluye solicitudes web con correo verificado para la fecha seleccionada. Las reservas manuales no generan correo automáticamente. Actualiza la agenda para consultar cambios.</p>'+
     (mail.total>mail.messages.length?'<p>Mostrando los últimos '+mail.messages.length+' de '+Number(mail.total)+' registros.</p>':'')+
     (cards||'<p>No hay correos asociados a solicitudes verificadas para esta fecha.</p>')+'</details>';
 }

 // In-memory only. Never carry a guest draft across changes of user, role or restaurant.
 let bookingDirty=false;
 const canDiscard=()=>!draft||!bookingDirty||window.confirm('Hay cambios sin guardar en la reserva. ¿Descartarlos?');
 function clearBooking(){draft=null;bookingDirty=false;}
 function captureBooking(form){
   const fd=new FormData(form);
   draft={...draft,table_ids:fd.getAll('table_ids').map(String)};
   for(const k of ['guest_name','guest_contact','party_size','local_start','duration_minutes','source','status','note']){
     if(fd.has(k))draft[k]=String(fd.get(k));
   }
   bookingDirty=true;
 }
 function showCapacity(){
   const hint=root.querySelector('#bookingCapacity');
   if(!draft||!hint)return false;
   const selected=active().filter(t=>draft.table_ids.includes(t.id));
   const seats=selected.reduce((sum,t)=>sum+Number(t.capacity),0);
   const missing=Number(draft.party_size)-seats;
   let problem='';
   if(selected.length!==draft.table_ids.length)problem='Una mesa ya no está habilitada. Revisa la selección.';
   else if(!selected.length||selected.length>4)problem='Selecciona entre una y cuatro mesas.';
   else if(new Set(selected.map(t=>t.room_id)).size!==1)problem='Selecciona mesas del mismo salón.';
   else if(missing>0)problem=(missing===1?'Falta 1 cupo':'Faltan '+missing+' cupos')+'. Agrega otra mesa o cambia la selección.';
   hint.textContent=problem||selected.length+(selected.length===1?' mesa':' mesas')+' · '+seats+(seats===1?' cupo':' cupos')+'. El horario se verifica al guardar.';
   hint.className=problem?'notice error':'state-text';
   return !problem;
 }
 // Saved combinations are shortcuts. Availability is checked atomically on booking save.
 let groups=null,groupDraft=null;
 async function readGroups(v){
   groups=null;
   if(ctx.manage!==true)return;
   try{
     const rows=await rpc('turnia_booking_group_list',{p_restaurant:ctx.rid});
     if(valid(v)&&Array.isArray(rows))groups=rows.filter(g=>Array.isArray(g.table_ids));
   }catch(e){if(valid(v))onSessionError(e);}
 }
 function groupTables(g){
   const selected=active().filter(t=>g.table_ids.includes(t.id));
   if(selected.length!==g.table_ids.length||selected.length<2||selected.length>4||
      new Set(selected.map(t=>t.room_id)).size!==1)return [];
   return selected;
 }
 function groupText(g){
   const tables=groupTables(g);
   return esc(g.label)+' · '+(tables.length?tables.reduce((n,t)=>n+Number(t.capacity),0)+' cupos':'Mesas no disponibles');
 }
 function groupPicker(){
   const rows=groups?.filter(g=>g.active&&groupTables(g).length);
   if(!rows?.length||ctx.manage!==true)return '';
   return '<label>Usar una combinación guardada<select id="bookingGroupPicker"><option value="">Elegir mesas</option>'+
     rows.map(g=>'<option value="'+esc(g.id)+'">'+groupText(g)+'</option>').join('')+'</select></label>';
 }
 function groupPanel(labelTable){
   if(ctx.manage!==true)return '';
   if(!groups)return '<p class="muted">No se pudieron consultar las combinaciones. Puedes seleccionar las mesas manualmente.</p>';
   const form=groupDraft,available=active();
   const editor=form?'<form id="bookingGroup"><fieldset '+(busy?'disabled':'')+'><legend>Selecciona de 2 a 4 mesas del mismo salón</legend>'+
     '<label>Nombre de la combinación<input name="label" maxlength="80" required value="'+esc(form.label)+'"></label>'+
     data.tables.filter(t=>available.includes(t)||form.table_ids.includes(t.id)).map(t=>
       '<label><input type="checkbox" name="tables" value="'+esc(t.id)+'" '+(form.table_ids.includes(t.id)?'checked':'')+'> '+
       esc(labelTable(t.id))+' · '+Number(t.capacity)+' cupos'+(available.includes(t)?'':' (inactiva)')+'</label>').join('')+
     '<label><input type="checkbox" name="active" '+(form.active?'checked':'')+'> Habilitada</label>'+
     '<p role="alert" class="state-text"></p><button type="submit">Guardar combinación</button> '+
     '<button type="button" class="secondary" data-booking="clear-group">Cancelar</button></fieldset></form>':
     '<button type="button" class="secondary" data-booking="new-group" '+(busy||available.length<2?'disabled':'')+'>Nueva combinación</button>';
   return '<div class="booking-room"><h3>Combinaciones de mesas</h3><p class="muted">Guarda mesas que puedas juntar físicamente. Elegir una combinación reemplaza la selección manual. El horario se verifica al guardar la reserva.</p>'+
     (available.length<2?'<p>Habilita al menos dos mesas en un salón.</p>':'')+editor+
     groups.map(g=>'<p><strong>'+groupText(g)+'</strong> · '+(g.active?'Habilitada':'Desactivada')+'<br>'+
       g.table_ids.map(id=>esc(labelTable(id))).join(' + ')+' <button type="button" class="ghost small" data-booking="edit-group" data-id="'+esc(g.id)+'" '+(busy||form?'disabled':'')+'>Editar combinación</button></p>').join('')+'</div>';
 }
 function captureGroup(form){
   const fields=new FormData(form);
   groupDraft={...groupDraft,label:String(fields.get('label')||''),active:fields.has('active'),table_ids:fields.getAll('tables').map(String)};
 }
 function saveGroup(form){
   if(!groupDraft||ctx.manage!==true||!groups||!data)return;
   captureGroup(form);
   const {id,label,active:enabled,table_ids:ids}=groupDraft;
   const issue=form.querySelector('[role="alert"]');
   if(!label.trim()){issue.textContent='Escribe un nombre para la combinación.';return;}
   const tables=data.tables.filter(t=>ids.includes(t.id));
   if(ids.length<2||ids.length>4||tables.length!==ids.length||new Set(tables.map(t=>t.room_id)).size!==1){
     issue.textContent='Selecciona de 2 a 4 mesas del mismo salón.';return;
   }
   if(enabled&&!groupTables(groupDraft).length){issue.textContent='Elige mesas habilitadas.';return;}
   if(groups.some(g=>g.id!==id&&ids.length===g.table_ids.length&&ids.every(k=>g.table_ids.includes(k)))){
     issue.textContent='Esta combinación ya existe. Puedes editarla en la lista.';return;
   }
   void act('turnia_booking_group_save',{p_id:id,p_label:label.trim(),p_tables:ids,p_active:enabled},()=>{groupDraft=null;});
 }
 function keepChanges(e){
   const form=e.target.form;
   if(!ctx.allowed||busy||!form||!root.contains(form))return;
   if(form.id==='bookingGroup'&&groupDraft&&ctx.manage===true)captureGroup(form);
   if(form.id==='bookingForm'&&draft){
     if(e.target.id==='bookingGroupPicker'&&ctx.manage===true){
       const group=groups?.find(g=>g.id===e.target.value&&g.active);
       if(!group||!groupTables(group).length)return;
       for(const box of form.querySelectorAll('[name="table_ids"]'))box.checked=group.table_ids.includes(box.value);
     }else if(e.target.name==='table_ids'&&form.querySelector('#bookingGroupPicker')){
       form.querySelector('#bookingGroupPicker').value='';
     }
     captureBooking(form);showCapacity();
   }
   if(form.id==='bookingRoom'&&roomDraft)roomDraft={...roomDraft,name:form.elements.name.value,active:form.elements.active.checked};
   if(form.id==='bookingTable'&&tableDraft)tableDraft={...tableDraft,room_id:form.elements.room.value,name:form.elements.name.value,capacity:form.elements.capacity.value,active:form.elements.active.checked};
 }
 root.addEventListener('input',keepChanges);
 root.addEventListener('change',keepChanges);
 let linkExpanded=false;
 // Rehearsal is scoped to the current agenda. Only the existing read-only
 // availability RPC is used. No guest details, consent, holds or mail.
 function rehearse(panel){
   if(!ctx.allowed||manualAgenda()||!root.contains(panel)||panel.querySelector('dialog'))return;
   const rid=ctx.rid,gen=version;
   const dialog=document.createElement('dialog');
   dialog.className='booking-rehearsal';
   dialog.setAttribute('aria-labelledby','rehearsal-title');
   dialog.innerHTML='<header><span>Prueba interna</span><button type="button" class="secondary small" data-close>Cerrar</button></header>'+
     '<h2 id="rehearsal-title">'+esc(ctx.name||'Reservas')+'</h2>'+
     '<p>Consulta horarios del local. No se guarda una reserva ni se envían correos.</p>'+
     '<form autocomplete="off"><fieldset><label>Fecha<input type="date" name="date" required></label>'+
     '<div class="rehearsal-pair"><label>Personas<input name="guests" type="number" min="1" max="40" required value="2"></label>'+
     '<label>Duración (min)<input type="number" name="minutes" min="15" max="360" required value="90"></label></div>'+
     '<button type="submit">Buscar horarios</button></fieldset></form>'+
     '<p role="status" data-result></p>'+
     '<section hidden data-sample><p data-selection></p><label>Horario de Chile<select aria-label="Horario de Chile"></select></label>'+
     '<dl><dt>Nombre</dt><dd>Cliente de prueba</dd><dt>Correo</dt><dd>cliente@example.test</dd></dl>'+
     '<p>El cliente deberá leer el aviso de privacidad. La reserva no lo inscribe en promociones.</p>'+
     '<button type="button" data-simulate>Simular solicitud</button>'+
     '<button type="button" class="secondary" data-edit>Cambiar búsqueda</button></section>'+
     '<section hidden data-finish tabindex="-1"><h3>Simulación completada</h3><p data-summary></p>'+
     '<p>En una reserva real, el cliente verificaría su correo y esperaría la confirmación del local. No se ha ocupado ninguna mesa.</p>'+
     '<button type="button" class="secondary" data-again>Probar otro horario</button></section>';
   panel.append(dialog);
   const q=s=>dialog.querySelector(s),form=q('form'),fields=q('fieldset'),date=form.elements.date;
   const sample=q('[data-sample]'),finish=q('[data-finish]'),status=q('[data-result]'),times=q('select');
   const today=localDate(new Date()),last=new Date(today+'T12:00:00Z');
   last.setUTCDate(last.getUTCDate()+365);
   date.min=today;date.max=last.toISOString().slice(0,10);
   date.value=day>=today&&day<=date.max?day:today;
   let seq=0;
   const current=()=>valid(gen)&&ctx.rid===rid&&!manualAgenda()&&root.contains(dialog)&&dialog.open;
   function clear(){
     seq++;fields.disabled=false;times.replaceChildren();sample.hidden=true;
     finish.hidden=true;form.hidden=false;status.textContent='';
   }
   dialog.addEventListener('close',()=>{seq++;dialog.remove();});
   q('[data-close]').onclick=()=>dialog.close();
   form.oninput=clear;
   form.onsubmit=async e=>{
     e.preventDefault();
     if(!current()||fields.disabled||!form.reportValidity())return;
     clear();
     const n=seq,selected=date.value,guests=Number(form.elements.guests.value),minutes=Number(form.elements.minutes.value);
     fields.disabled=true;status.textContent='Consultando horarios…';
     try{
       const result=await rpc('turnia_booking_availability',{p_restaurant:rid,p_date:selected,p_guests:guests,p_minutes:minutes});
       if(!current()||n!==seq)return;
       if(result?.configured===false){status.textContent='Activa los horarios de servicio en la agenda para hacer esta prueba.';return;}
       if(result?.configured!==true||!Array.isArray(result.slots))throw Error('availability');
       const options=[...new Set(result.slots.map(s=>s?.local_start).filter(s=>typeof s==='string'&&s.slice(0,10)===selected&&/^T(?:[01]\d|2[0-3]):[0-5]\d$/.test(s.slice(10))))].sort();
       if(result.slots.length&&!options.length)throw Error('availability');
       if(!options.length){status.textContent='No hay horarios para ese grupo y duración. Prueba otra fecha.';return;}
       for(const s of options)times.add(new Option(s.slice(11),s));
       q('[data-selection]').textContent=selected.split('-').reverse().join('/')+' · '+guests+(guests===1?' persona · ':' personas · ')+minutes+' min';
       form.hidden=true;sample.hidden=false;status.textContent='';times.focus();
     }catch(e){
       if(current()&&n===seq){status.textContent='No pudimos consultar los horarios. Inténtalo de nuevo.';onSessionError(e);}
     }finally{if(current()&&n===seq)fields.disabled=false;}
   };
   q('[data-simulate]').onclick=()=>{
     if(!current()||sample.hidden||!times.value)return;
     q('[data-summary]').textContent=date.value.split('-').reverse().join('/')+' · '+times.value.slice(11)+' · '+
       form.elements.guests.value+(Number(form.elements.guests.value)===1?' persona · ':' personas · ')+form.elements.minutes.value+' min';
     status.textContent='';form.hidden=true;sample.hidden=true;finish.hidden=false;finish.focus();
   };
   q('[data-edit]').onclick=q('[data-again]').onclick=()=>{clear();date.focus();};
   dialog.showModal();date.focus();
 }
 function bookingURL(){
   const code=requests?.code;
   if(manualAgenda()||typeof code!=='string'||!/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(code))return '';
   const url=new URL('reservar.html',location.href);
   url.searchParams.set('c',code);
   return url.href;
 }
 function linkPanel(){
   if(manualAgenda())return '';
   const url=bookingURL(),live=requests?.requests_enabled===true;
   const tag=!requests?'Sin verificar':!live?'En pausa':url?'Activo':'Sin enlace';
   const actions='<button type="button" class="small" data-res-link="demo">Probar reserva</button>'+
     '<a href="'+esc(url)+'" target="_blank" rel="noopener noreferrer">Abrir enlace</a>'+
     '<button type="button" class="secondary small" data-res-link="copy">Copiar enlace</button>'+
     '<button type="button" class="secondary small" data-res-link="png">Descargar QR</button>'+
     (typeof navigator.share==='function'?'<button type="button" class="secondary small" data-res-link="share">Compartir</button>':'');
   return '<details class="panel res-link" '+(linkExpanded?'open':'')+'><summary>Enlace y QR de reservas <span class="'+(live&&url?'rl-live':'')+'">'+tag+'</span></summary>'+
     (url?'<div class="rl-body"><div class="rl-code"></div><div><strong>'+esc(ctx.name||'Reservas')+'</strong>'+
     '<p>'+(live?'Este enlace lleva al formulario de reservas del local. La mesa se confirma al aceptar la solicitud.':'Recepción pública desactivada. Puedes probar el enlace y preparar el QR. Al abrirlo ahora, el cliente verá que las reservas no están disponibles.')+'</p>'+
     '<input aria-label="Enlace directo de reservas" readonly value="'+esc(url)+'"><div class="rl-actions">'+actions+'</div>'+
     '<p class="rl-note" role="status" aria-live="polite"></p></div></div>':
     '<p>'+(requests?'Este local aún no tiene un enlace disponible. Revisa la configuración de reservas y actualiza la agenda.':'No se pudo consultar el enlace. Pulsa Actualizar para reintentar.')+'</p>')+'</details>';
 }
 function bindLink(){
   const panel=root.querySelector('.res-link');
   if(!panel)return;
   const url=bookingURL(),note=panel.querySelector('.rl-note');
   let qr;
   function draw(){
     if(!url||qr||!panel.open)return;
     try{
       const code=window.qrcode(0,'M');code.addData(url);code.make();
       panel.querySelector('.rl-code').innerHTML=code.createSvgTag({cellSize:5,margin:20,scalable:true});
       const svg=panel.querySelector('svg');
       svg.setAttribute('role','img');svg.setAttribute('aria-label','QR de reservas de '+(ctx.name||'este local'));
       qr=code;
     }catch{
       panel.querySelector('[data-res-link="png"]').disabled=true;
       note.textContent='No se pudo crear el QR. Puedes copiar el enlace o recargar Turnia.';
     }
   }
   panel.ontoggle=()=>{if(root.contains(panel)){linkExpanded=panel.open;draw();}};
   draw();
   if(!url)return;
   const input=panel.querySelector('input');
   input.onclick=()=>input.select();
   panel.addEventListener('click',async e=>{
     const b=e.target.closest('[data-res-link]');
     if(!b||!root.contains(panel)||!ctx.allowed||url!==bookingURL()||b.disabled)return;
     const cmd=b.dataset.resLink;
     if(cmd==='demo'){rehearse(panel);return;}
     const current=()=>ctx.allowed&&root.contains(panel)&&url===bookingURL();
     note.textContent='';
     try{
       if(cmd==='copy'){
         await navigator.clipboard.writeText(url);
         if(current())note.textContent='Enlace de reservas copiado.';
       }else if(cmd==='share'){
         if(!requests.requests_enabled&&!window.confirm('Las reservas web están en pausa. ¿Compartir el enlace solo para pruebas?'))return;
         await navigator.share({title:'Reservas · '+ctx.name,url});
       }else if(cmd==='png'){
         draw();
         const n=qr.getModuleCount(),step=Math.floor(1600/(n+8));
         const canvas=document.createElement('canvas');canvas.width=canvas.height=step*(n+8);
         const g=canvas.getContext('2d');
         g.fillStyle='#fff';g.fillRect(0,0,canvas.width,canvas.height);g.fillStyle='#000';
         for(let y=0;y<n;y++)for(let x=0;x<n;x++)if(qr.isDark(y,x))g.fillRect((x+4)*step,(y+4)*step,step,step);
         const save=document.createElement('a');
         save.href=canvas.toDataURL('image/png');
         save.download='turnia-reservas-'+(String(ctx.name||'local').replace(/[^a-z0-9]+/gi,'-').slice(0,50))+'.png';
         panel.append(save);save.click();save.remove();
       }
     }catch(err){
       if(!current()||err?.name==='AbortError')return;
       input.focus();input.select();
       note.textContent=cmd==='png'?'No se pudo descargar la imagen. Intenta desde otro navegador.':'Seleccioné el enlace. Usa la opción Copiar de tu dispositivo.';
     }
   });
 }
 function reset(){desk?.reset();board?.reset();linkExpanded=false;groups=null;groupDraft=null;bookingDirty=false;mail=null;mailExpanded=false;floor=freshFloor();filter=emptyFilter();version++;busy=false;data=null;day=localDate(new Date());notice='';draft=null;roomDraft=null;tableDraft=null;requests=null;root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed||next.manage!==ctx.manage){reset();ctx=next;if(!root.classList.contains('hide'))void open();}else ctx=next;}
 const option=(id,label,selected)=>'<option value="'+esc(id)+'" '+(id===selected?'selected':'')+'>'+esc(label)+'</option>';
 const active=()=>data?.tables.filter(t=>t.active&&data.rooms.some(r=>r.id===t.room_id&&r.active))||[];
 const states={pending:['confirmed','cancelled'],confirmed:['seated','cancelled','no_show'],seated:['completed']};
 const normalize=value=>String(value||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
 function agendaControls(rooms){
   if(!rooms.some(r=>r.id===filter.room))filter.room='';
   return '<div class="grid two">'+
     '<label>Buscar cliente, teléfono o mesa<input id="agendaSearch" type="search" autocomplete="off" maxlength="100" value="'+esc(filter.search)+'"></label>'+
     '<label>Salón<select id="agendaRoom">'+option('','Todos los salones',filter.room)+rooms.map(r=>option(r.id,r.name,filter.room)).join('')+'</select></label>'+
     '<label>Estado<select id="agendaStatus">'+option('','Todos los estados',filter.status)+Object.entries(labels).map(([s,label])=>option(s,label,filter.status)).join('')+'</select></label>'+
     '<div><button type="button" class="secondary" id="agendaClear">Limpiar filtros</button></div></div>'+
     '<p id="agendaCount" role="status" class="state-text"></p>';
 }
 function applyFilters(){
   const count=root.querySelector('#agendaCount');
   if(!ctx.allowed||!data||!count)return;
   const query=normalize(filter.search),phone=/^[+()0-9 .-]+$/.test(query)?query.replace(/\D/g,''):'';
   const tables=new Map(data.tables.map(t=>[t.id,t]));
   let visible=0,people=0;
   root.querySelectorAll('.booking-agenda tbody tr').forEach((tr,i)=>{
     const b=data.bookings[i],assigned=idsFor(b).map(id=>tables.get(id)).filter(Boolean);
     const match=(!filter.status||filter.status===b.status)&&
       (!filter.room||assigned.some(t=>t.room_id===filter.room))&&
       (!query||[b.guest_name,b.guest_contact,...assigned.map(t=>t.name)].some(s=>normalize(s).includes(query))||
        (phone&&String(b.guest_contact||'').replace(/\D/g,'').includes(phone)));
     tr.style.display=match?'':'none';
     if(match){visible++;people+=Number(b.party_size);}
   });
   count.textContent=visible?visible+' de '+data.bookings.length+' reservas · '+people+(people===1?' persona':' personas')+' en los registros visibles':'Sin resultados. Prueba con otro nombre o limpia los filtros.';
   root.querySelector('.booking-agenda').parentElement.style.display=visible?'':'none';
 }
 root.addEventListener('input',e=>{
   if(e.target.id==='agendaSearch'){filter.search=e.target.value;applyFilters();}
 });
 root.addEventListener('change',e=>{
   if(e.target.id==='agendaRoom'){filter.room=e.target.value;applyFilters();}
   if(e.target.id==='agendaStatus'){filter.status=e.target.value;applyFilters();}
 });
 root.addEventListener('click',e=>{
   if(e.target.id!=='agendaClear')return;
   filter=emptyFilter();
   for(const id of ['agendaSearch','agendaRoom','agendaStatus'])root.querySelector('#'+id).value='';
   applyFilters();
   root.querySelector('#agendaSearch').focus();
 });
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 const webState=manualAgenda()?'Registro manual, sin correos automáticos.':!requests?'Estado de solicitudes web sin verificar.':requests.requests_enabled?'Solicitudes web habilitadas.':'Solicitudes web desactivadas.';
 const rows=data?.bookings||[],live=rows.filter(b=>['pending','confirmed','seated'].includes(b.status)),rooms=data?.rooms||[],tables=data?.tables||[];
 const labelTable=id=>{const t=tables.find(x=>x.id===id);return t?(rooms.find(r=>r.id===t.room_id)?.name||'')+' · '+t.name:'Mesa';};
 root.innerHTML='<div class="page-heading"><div><p class="eyebrow">TURNIA RESERVAS</p><h1>Reservas</h1><p class="muted">'+esc(ctx.name||'Tu restaurante')+' · Agenda interna. '+esc(webState)+'</p></div></div><p role="status" class="notice" aria-live="polite">'+esc(notice)+'</p>'+
 (data?'<div data-service-board></div>'+linkPanel():'')+
 '<div class="panel booking-service"><label>Fecha de servicio<input type="date" id="bookingDay" '+(ctx.manage===false?'min="'+firstReceptionDay()+'"':'')+'  value="'+esc(day)+'" '+(busy?'disabled':'')+'></label><button type="button" class="secondary" data-booking="reload" '+(busy?'disabled':'')+'>Actualizar</button> <button type="button" class="secondary" data-booking="today" '+(busy?'disabled':'')+'>Hoy</button> <button type="button" data-booking="new" '+(busy||!data||!active().length?'disabled':'')+'>Nueva reserva</button>'+(ctx.manage===false?'<small class="state-text">Recepción puede consultar desde ayer, en hora de Chile.</small>':'')+'</div>'+
 (!data?'':'<div class="booking-summary">'+[['Reservas activas del día',live.length],['Comensales previstos',live.reduce((sum,b)=>sum+b.party_size,0)],['Mesas habilitadas',active().length],['En mesa (registros del día)',rows.filter(b=>b.status==='seated').length]].map(([k,v])=>'<div class="panel"><p class="muted">'+k+'</p><h2>'+esc(String(v))+'</h2></div>').join('')+'</div>'+
 floorPanel()+
 (draft?'<div class="panel desk-draft"><h2>'+(draft.id?'Editar reserva':'Nueva reserva')+'</h2><form id="bookingForm"><fieldset '+(busy?'disabled':'')+'><fieldset><legend>Mesas (1 a 4 del mismo salón)</legend><p class="muted">Selecciona solo mesas que puedan unirse físicamente.</p>'+groupPicker()+active().map(t=>'<label><input type="checkbox" name="table_ids" value="'+esc(t.id)+'" '+((draft.table_ids||[draft.table_id]).includes(t.id)?'checked':'')+'> '+esc(labelTable(t.id)+' ('+t.capacity+' personas)')+'</label>').join('')+'<p id="bookingCapacity" role="status" aria-live="polite" tabindex="-1"></p></fieldset><label>Nombre<input name="guest_name" required maxlength="100" value="'+esc(draft.guest_name)+'"></label><label>Contacto (opcional)<input name="guest_contact" maxlength="200" value="'+esc(draft.guest_contact)+'"></label><label>Comensales<input type="number" name="party_size" min="1" max="40" required value="'+esc(String(draft.party_size))+'"></label><label>Fecha y hora Chile continental<input type="datetime-local" name="local_start" required value="'+esc(draft.local_start)+'"></label><label>Duración estimada (minutos)<input type="number" name="duration_minutes" min="15" max="360" required value="'+esc(String(draft.duration_minutes))+'"></label>'+(!draft.id?'<label>Origen<select name="source">'+option('manual','Reserva manual',draft.source)+option('walk_in','Cliente sin reserva',draft.source)+'</select></label><label>Estado inicial<select name="status">'+option('confirmed','Confirmada',draft.status)+option('pending','Pendiente',draft.status)+'</select></label>':'')+'<label>Observaciones (opcional)<textarea name="note" maxlength="300">'+esc(draft.note)+'</textarea></label><button type="submit">Guardar reserva</button> <button type="button" class="ghost" data-booking="clear-booking">Cancelar</button></fieldset></form></div>':'')+
 '<div class="panel desk-day"><h2>Agenda del día</h2>'+(rows.length?agendaControls(rooms)+'<div style="overflow-x:auto"><table class="booking-agenda"><thead><tr><th>Horario Chile</th><th>Cliente</th><th>Mesa</th><th>Estado</th><th>Acciones</th></tr></thead><tbody>'+rows.map(b=>'<tr><td>'+esc(localTime(new Date(b.starts_at)))+'–'+esc(localTime(new Date(b.ends_at)))+'</td><td>'+esc(b.guest_name)+'<small class="state-text booking-party">'+esc(String(b.party_size))+(b.party_size===1?' persona':' personas')+(b.guest_contact?' · '+esc(b.guest_contact):'')+'</small></td><td>'+esc(idsFor(b).map(labelTable).join(' + '))+'</td><td><span class="desk-status status-'+esc(b.status)+'">'+esc(labels[b.status]||b.status)+'</span>'+(b.status==='confirmed'?'<small data-arrival="'+esc(b.starts_at)+'"></small>':'')+'</td><td>'+(['pending','confirmed'].includes(b.status)?'<button type="button" class="ghost small" data-booking="edit" data-id="'+esc(b.id)+'">Editar</button> ':'')+(states[b.status]||[]).map(s=>'<button type="button" class="secondary small" data-booking="status" data-id="'+esc(b.id)+'" data-state="'+s+'"'+(board&&s==='no_show'?' disabled':'')+'>'+labels[s]+'</button>').join(' ')+'</td></tr>').join('')+'</tbody></table></div>':'<p>No hay reservas para esta fecha.</p>')+'</div>'+
 (manualAgenda()?'':( mailPanel()+
 '<div class="panel desk-web"><h2>Solicitudes web</h2><p class="muted">Al aceptar, se confirma la mesa. Las solicitudes con seguimiento web se consultan en un enlace. Si la solicitud usa correo, comprueba la entrega de la notificación.</p>'+(requests?.requests_enabled&&requests.code?'<p>Enlace del restaurante: <a href="reservar.html?c='+encodeURIComponent(requests.code)+'" target="_blank" rel="noopener noreferrer">Abrir página de solicitudes</a></p>':!requests?'<p role="status">No pudimos consultar las solicitudes. Pulsa Actualizar para volver a intentarlo.</p>':requests.requests_enabled?'<p class="muted">Enlace de solicitudes sin verificar.</p>':'<p class="muted">Recepción pública desactivada.</p>')+(requests?.requests||[]).map(q=>'<form data-request-id="'+esc(q.id)+'" class="booking-room"><p><strong>'+esc(q.guest_name)+'</strong> · '+esc(String(q.party_size))+' personas</p><p>'+esc(q.local_start.replace('T',' ').slice(0,16))+' · '+esc(q.web_table_id?['Seguimiento web',labelTable(q.web_table_id),q.web_phone,q.web_contact_email].filter(Boolean).join(' · '):q.email)+'</p>'+(q.web_table_id?'<button type="submit" data-auto="true" '+(busy?'disabled':'')+'>Confirmar '+esc(labelTable(q.web_table_id))+'</button>':'<fieldset><legend>Mesas para asignar</legend>'+active().map(t=>'<label><input type="checkbox" name="request_tables" value="'+esc(t.id)+'"> '+esc(labelTable(t.id)+' ('+t.capacity+')')+'</label>').join('')+'</fieldset><button type="submit" '+(busy?'disabled':'')+'>Aceptar con selección</button> <button type="submit" data-auto="true" '+(busy?'disabled':'')+'>Asignar automáticamente</button>')+' <button type="button" class="secondary" data-booking="decline-request"  data-id="'+esc(q.id)+'">Rechazar</button></form>').join('')+'</div>'))+
 (ctx.manage===false?'':'<div class="panel desk-rooms"><h2>Salones y mesas</h2><p class="muted">Configura la capacidad de cada mesa. Desactivar conserva el historial.</p><button type="button" class="secondary" data-booking="new-room">Nuevo salón</button> <button type="button" class="secondary" data-booking="new-table" '+(!rooms.some(r=>r.active)?'disabled':'')+'>Nueva mesa</button>'+
 (roomDraft?'<form id="bookingRoom"><fieldset '+(busy?'disabled':'')+'><label>Nombre del salón<input name="name" required maxlength="80" value="'+esc(roomDraft.name)+'"></label><label><input type="checkbox" name="active" '+(roomDraft.active?'checked':'')+'> Habilitado</label><button type="submit">Guardar salón</button> <button type="button" class="ghost" data-booking="clear-room">Cancelar</button></fieldset></form>':'')+
 (tableDraft?'<form id="bookingTable"><fieldset '+(busy?'disabled':'')+'><label>Salón<select name="room" required>'+rooms.filter(r=>r.active).map(r=>option(r.id,r.name,tableDraft.room_id)).join('')+'</select></label><label>Nombre de mesa<input name="name" required maxlength="40" value="'+esc(tableDraft.name)+'"></label><label>Capacidad<input type="number" name="capacity" min="1" max="40" required value="'+esc(String(tableDraft.capacity))+'"></label><label><input type="checkbox" name="active" '+(tableDraft.active?'checked':'')+'> Habilitada</label><button type="submit">Guardar mesa</button> <button type="button" class="ghost" data-booking="clear-table">Cancelar</button></fieldset></form>':'')+
 groupPanel(labelTable)+
 rooms.map(r=>'<div class="booking-room"><h3>'+esc(r.name)+' '+(!r.active?'(Inactivo)':'')+'</h3><button type="button" class="ghost small" data-booking="edit-room" data-id="'+esc(r.id)+'">Editar salón</button><div class="booking-table-grid">'+tables.filter(t=>t.room_id===r.id).map(t=>{const b=live.find(x=>idsFor(x).includes(t.id)&&x.status==='seated'),count=live.filter(x=>idsFor(x).includes(t.id)).length;return '<div class="booking-table-card"><strong>'+esc(t.name)+'</strong><small>'+t.capacity+' personas · '+(!t.active||!r.active?'Inactiva':b?'Ocupada':count?count+' reserva(s) del día':'Sin reservas del día')+'</small><button type="button" class="ghost small" data-booking="edit-table" data-id="'+esc(t.id)+'" '+(!r.active?'disabled':'')+'>Editar</button></div>';}).join('')+'</div></div>').join('')+'</div>'));
 bindLink();if(data&&!busy)board?.mount(ctx);
 applyFilters();
 if(draft)showCapacity();
 const mailDetails=root.querySelector('#bookingMail');
 if(mailDetails)mailDetails.ontoggle=()=>{if(root.contains(mailDetails))mailExpanded=mailDetails.open;};
 const plan=root.querySelector('#bookingFloor');
 if(plan){
   if(plan.open)showFloor();
   plan.ontoggle=()=>{if(!root.contains(plan))return;floor.expanded=plan.open;if(plan.open&&!plan.querySelector('#floorRoom'))showFloor();};
 }
 if(!busy){
  desk?.mount(ctx,day,requests?.requests?.length);
  if(draft)desk?.show('day');
 }
 }
 async function readRequests(v){try{const q=await rpc('turnia_booking_request_list',{p_restaurant:ctx.rid});if(valid(v))requests=Array.isArray(q?.requests)?q:null;}catch(e){if(valid(v)){requests=null;onSessionError(e);}}}
 async function open(force=false){if(!ctx.allowed||!ctx.rid||busy||(!force&&data))return;const v=++version;busy=true;data=null;requests=null;notice='Cargando agenda…';paint();try{const r=await rpc('turnia_booking_day',{p_restaurant:ctx.rid,p_date:day});if(!valid(v))return;if(!Array.isArray(r?.bookings)||!Array.isArray(r.rooms)||!Array.isArray(r.tables))throw Error('invalid');data=r;floor.selected='';await Promise.all([readGroups(v),readBlocks(v),...(manualAgenda()?[]:[readRequests(v),readMail(v)])]);if(valid(v))notice='';}catch(e){if(valid(v)){onSessionError(e);notice='No pudimos cargar las reservas.';}}finally{if(valid(v)){busy=false;paint();}}}
 async function act(name,args,onDone){if(busy||!ctx.allowed)return;const v=++version;let saved=false;busy=true;notice='Guardando…';paint();try{await rpc(name,{p_restaurant:ctx.rid,...args});if(!valid(v))return;saved=true;onDone();const r=await rpc('turnia_booking_day',{p_restaurant:ctx.rid,p_date:day});if(!valid(v))return;if(!Array.isArray(r?.bookings)||!Array.isArray(r.rooms)||!Array.isArray(r.tables))throw Error('invalid');data=r;floor.selected='';await Promise.all([readGroups(v),readBlocks(v),...(manualAgenda()?[]:[readRequests(v),readMail(v)])]);if(valid(v))notice=name==='turnia_floor_move'?'Plano guardado. Las reservas no cambiaron.':'Cambios guardados.';}catch(e){if(valid(v)){onSessionError(e);
 if(saved){
   data=null;requests=null;
   notice='Cambio guardado. No pudimos actualizar la agenda. Pulsa Actualizar para ver el resultado.';
   return;
 }
 const m=String(e?.message||'');notice=/mesa|salón|reserva|horario|capacidad|versión|fecha|desactualizada/i.test(m)?m:'No pudimos completar la operación. Actualiza antes de repetir.';}}finally{if(valid(v)){busy=false;paint();}}}
 root.addEventListener('change',e=>{if(e.target.id==='bookingDay'&&!busy&&e.target.value){if(ctx.manage===false&&e.target.value<firstReceptionDay()){e.target.value=day;notice='Recepción puede consultar desde ayer.';paint();return;}if(e.target.value===day)return;if(!canDiscard()){e.target.value=day;return;}day=e.target.value;filter=emptyFilter();clearBooking();void open(true);}});
 root.addEventListener('click',e=>{const b=e.target.closest('[data-booking]');if(!b||busy||!ctx.allowed||b.disabled)return;const a=b.dataset.booking,id=b.dataset.id;
 if(a==='reload'||a==='today'){if(a==='today'){if(!canDiscard())return;day=localDate(new Date());filter=emptyFilter();clearBooking();}void open(true);return;}
 if(!data)return;
 if(ctx.manage===false&&/^(new|edit|clear)-(room|table)$/.test(a))return;
 if(a==='decline-request'){if(manualAgenda()||!requests?.requests.some(q=>q.id===id))return;if(!window.confirm(requests.requests.find(q=>q.id===id)?.web_table_id?'¿Rechazar la solicitud? El cliente verá el resultado en su enlace.':'¿Rechazar la solicitud? Debes comunicarlo al cliente.'))return;void act('turnia_booking_request_review',{p_id:id,p_accept:false,p_tables:null},()=>{});return;}
 if(a.endsWith('-group')){
   if(ctx.manage!==true||!groups)return;
   if(a==='clear-group')groupDraft=null;
   else if(groupDraft)return;
   else if(a==='new-group')groupDraft={id:null,label:'',table_ids:[],active:true};
   else if(a==='edit-group'){const row=groups.find(g=>g.id===id);if(row)groupDraft={...row};}
   paint();root.querySelector('#bookingGroup input')?.focus();return;
 }
 if(a==='new-room')roomDraft={id:null,name:'',active:true};
 if(a==='edit-room')roomDraft={...data.rooms.find(r=>r.id===id)};
 if(a==='clear-room')roomDraft=null;
 if(a==='new-table')tableDraft={id:null,room_id:data.rooms.find(r=>r.active)?.id,name:'',capacity:4,active:true};
 if(a==='edit-table')tableDraft={...data.tables.find(t=>t.id===id)};
 if(a==='clear-table')tableDraft=null;
 if(['new','edit','clear-booking'].includes(a)){if(!canDiscard())return;bookingDirty=false;}
 if(a==='new'){const now=new Date(Date.now()+5*60000);draft={id:null,revision:0,request:newId(),table_id:active()[0]?.id,table_ids:[active()[0]?.id],guest_name:'',guest_contact:'',party_size:2,local_start:day+'T'+(day===localDate(now)?localTime(now):'19:00'),duration_minutes:90,source:'manual',status:'confirmed',note:''};}
 if(a==='edit'){const r=data.bookings.find(x=>x.id===id);if(!r)return;const start=new Date(r.starts_at);draft={...r,table_ids:idsFor(r),request:newId(),local_start:localDate(start)+'T'+localTime(start),duration_minutes:Math.round((Date.parse(r.ends_at)-Date.parse(r.starts_at))/60000)};}
 if(a==='clear-booking')clearBooking();
 if(a==='status'){const r=data.bookings.find(x=>x.id===id);if(!r||!window.confirm('¿Cambiar estado a '+labels[b.dataset.state]+'?'))return;void act('turnia_booking_status',{p_id:r.id,p_revision:r.revision,p_status:b.dataset.state},()=>{});return;}
 paint();
 if(a==='new'||a==='edit')root.querySelector('#bookingForm [name="guest_name"]')?.focus();
 });
 root.addEventListener('submit',e=>{const f=e.target;if(f.dataset.requestId){e.preventDefault();if(busy||!ctx.allowed||manualAgenda())return;const q=requests?.requests.find(x=>x.id===f.dataset.requestId);const ids=new FormData(f).getAll('request_tables').map(String),auto=e.submitter?.dataset.auto==='true';if(!q||(!auto&&(ids.length<1||ids.length>4))){notice='Selecciona entre una y cuatro mesas para aceptar.';paint();return;}if(!window.confirm(q.web_table_id?'¿Confirmar la mesa solicitada? El cliente verá el resultado en su enlace.':'¿Aceptar la solicitud y registrar la reserva? Comprueba posteriormente el envío de confirmación.'))return;void act('turnia_booking_request_review',{p_id:q.id,p_accept:true,p_tables:auto?null:ids},()=>{day=q.local_start.slice(0,10);});return;}if(!['bookingRoom','bookingTable','bookingForm','bookingGroup'].includes(f.id))return;e.preventDefault();if(busy||!ctx.allowed||!f.reportValidity())return;if(ctx.manage===false&&f.id!=='bookingForm')return;const fd=new FormData(f);
 if(f.id==='bookingGroup'){saveGroup(f);return;}
 if(f.id==='bookingRoom'&&roomDraft){roomDraft={...roomDraft,name:String(fd.get('name')),active:fd.has('active')};void act('turnia_booking_room_save',{p_room:roomDraft.id,p_name:roomDraft.name,p_active:roomDraft.active},()=>{roomDraft=null;});}
 if(f.id==='bookingTable'&&tableDraft){tableDraft={...tableDraft,room_id:String(fd.get('room')),name:String(fd.get('name')),capacity:Number(fd.get('capacity')),active:fd.has('active')};void act('turnia_booking_table_save',{p_table:tableDraft.id,p_room:tableDraft.room_id,p_name:tableDraft.name,p_capacity:tableDraft.capacity,p_active:tableDraft.active},()=>{tableDraft=null;});}
 if(f.id==='bookingForm'&&draft){
   captureBooking(f);
   if(!showCapacity()){root.querySelector('#bookingCapacity')?.focus();return;}
   const {id,revision,request,...doc}=draft;
   doc.party_size=Number(doc.party_size);doc.duration_minutes=Number(doc.duration_minutes);
   void act('turnia_booking_save',{p_id:id,p_revision:revision,p_request:request,p_document:doc},()=>{
     day=doc.local_start.slice(0,10);filter=emptyFilter();clearBooking();
   });
 }
 });
 return {setContext,reset,open};
 }
 window.TurniaReservations={create};
})();
