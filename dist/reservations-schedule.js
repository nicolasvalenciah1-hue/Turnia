'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const names=['Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'];
 const fmt=n=>String(Math.floor(n/60)%24).padStart(2,'0')+':'+String(n%60).padStart(2,'0');
 const show=w=>w.map(([a,b])=>fmt(a)+'-'+fmt(b)).join(', ');
 const today=()=>new Intl.DateTimeFormat('en-CA',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 function parse(s){
 if(!String(s).trim())return [];
 const result=String(s).split(',').map(part=>{
 const m=part.trim().match(/^(\d{2}):(\d{2})\s*-\s*(\d{2}):(\d{2})$/);
 if(!m||Number(m[1])>23||Number(m[3])>23||Number(m[2])>59||Number(m[4])>59)throw Error('Usa HH:MM-HH:MM, separando franjas con comas.');
 const a=Number(m[1])*60+Number(m[2]),b=Number(m[3])*60+Number(m[4]);return [a,b<=a?b+1440:b];
 });
 if(result.length>4||result.some(([a,b],i)=>b-a<15||b>1620||(i>0&&a<result[i-1][1])))throw Error('Revisa franjas ordenadas, sin cruces y hasta las 03:00 del día siguiente.');
 return result;
 }
 function create({root,rpc,onSessionError=()=>{},onChange=()=>{}}){
 let ctx={allowed:false},version=0,busy=false,day=today(),data=null,tables=[],result=null,notice='';
 const valid=v=>v===version&&ctx.allowed;
 let expanded=false,calendar=null,period='week';
 const dateAt=(s,n)=>{const d=new Date(s+'T12:00:00Z');d.setUTCDate(d.getUTCDate()+n);return d.toISOString().slice(0,10);};
 const calendarStart=()=>period==='month'?day.slice(0,7)+'-01':dateAt(day,-((new Date(day+'T12:00:00Z').getUTCDay()+6)%7));
 const calendarDays=()=>period==='month'?new Date(Date.UTC(Number(day.slice(0,4)),Number(day.slice(5,7)),0)).getUTCDate():7;
 function reset(){queryGuests=2;queryMinutes=90;expanded=false;version++;busy=false;day=today();data=null;tables=[];result=null;calendar=null;period='week';notice='';root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.closest('.tab')?.classList.contains('hide'))void open();}else ctx=next;}
 const opt=(v,l)=>'<option value="'+esc(v)+'">'+esc(l)+'</option>';
 const presets={morning:[[540,780]],night:[[1080,1380]],day:[[540,1380]],split:[[540,780],[1080,1380]]};
 const shifts=(i,ranges)=>ranges.map(([a,b],j)=>'<div class="hours-shift">'+
 '<label class="hours-check"><input type="checkbox" data-shift checked aria-label="Habilitar franja '+(j+1)+' de '+names[i]+'">Activa</label>'+
 '<label>Desde<input type="time" data-from value="'+fmt(a)+'" required></label><label>Hasta<input type="time" data-to value="'+fmt(b)+'" required></label>'+
 '<button class="ghost small" type="button" data-remove-shift aria-label="Quitar franja '+(j+1)+' de '+names[i]+'">Quitar</button></div>').join('');
 function weekForm(){
  return '<details id="weeklyEditor" '+(expanded?'open':'')+'><summary>Horario semanal · '+(data.enabled?'Activo':'Desactivado')+'</summary>'+
  '<form id="bookingHours"><fieldset '+(busy?'disabled':'')+'>'+
  '<label class="hours-check"><input type="checkbox" name="enabled" '+(data.enabled?'checked':'')+'>'+ (data.web_mode?'Recibir reservas por web':'Aplicar horarios a nuevas reservas')+'</label>'+
  '<p class="muted">Cambia las horas o elige un horario por día. Guarda para aplicar los cambios. Las fechas especiales tienen prioridad.</p>'+
  names.map((n,i)=>'<div class="hours-day" data-day="'+i+'"><div class="hours-head">'+
  '<label class="hours-check"><input type="checkbox" data-day-active '+(data.week[i].length?'checked':'')+'>'+n+'</label>'+
  '<select data-preset aria-label="Horario de '+n+'">'+opt('','Elegir horario')+opt('morning','Mañana · 09:00–13:00')+opt('night','Noche · 18:00–23:00')+opt('day','Todo el día · 09:00–23:00')+opt('split','Mañana y noche')+'</select></div>'+
  '<div class="hours-rows" '+(data.week[i].length?'':'hidden')+'><div data-shifts>'+shifts(i,data.week[i])+'</div>'+
  '<button class="secondary small" type="button" data-add-shift '+(data.week[i].length>=4?'disabled':'')+'>Añadir franja</button></div></div>').join('')+
  '<button type="submit">Guardar horario semanal</button><p class="hours-feedback" role="status">'+esc(notice)+'</p></fieldset></form></details>';
 }
 function syncDay(box){
  const active=box.querySelector('[data-day-active]').checked;
  box.querySelector('.hours-rows').hidden=!active;
  const rows=box.querySelectorAll('.hours-shift');
  box.querySelector('[data-add-shift]').disabled=rows.length>=4;
  rows.forEach(row=>row.querySelectorAll('input[type=time]').forEach(input=>input.disabled=!active||!row.querySelector('[data-shift]').checked));
 }
 function readWeek(f){
  return names.map((n,i)=>{
   const box=f.querySelector('[data-day="'+i+'"]');
   if(!box.querySelector('[data-day-active]').checked)return [];
   const times=[...box.querySelectorAll('.hours-shift')].filter(row=>row.querySelector('[data-shift]').checked)
    .map(row=>row.querySelector('[data-from]').value+'-'+row.querySelector('[data-to]').value).sort();
   try{return parse(times.join(','));}catch(err){throw Error(n+': '+err.message);}
  });
 }
 let queryGuests=2,queryMinutes=90;
 function renderSlots(){
  const box=root.querySelector('.slot-browser');
  if(!box||!result?.slots?.length)return;
  const slots=result.slots;
  const hours=[...new Set(slots.map(s=>s.local_start.slice(11,13)))];
  const headline=document.createElement('div');
  headline.className='slot-head';
  headline.innerHTML='<h3>Horarios disponibles</h3><label>Hora<select aria-label="Filtrar por hora">'+hours.map(h=>'<option value="'+esc(h)+'">'+esc(h)+' h</option>').join('')+'</select></label>';
  const times=document.createElement('div'),detail=document.createElement('div');
  times.className='slot-times';detail.className='slot-detail';detail.setAttribute('aria-live','polite');
  function choose(s){
   for(const b of times.children)b.setAttribute('aria-pressed',String(b.dataset.start===s.local_start));
   const rooms=new Map();
   for(const t of s.tables){
    const name=t.room||'Salón';
    if(!rooms.has(name))rooms.set(name,new Map());
    const groups=rooms.get(name),cap=Number(t.capacity);
    if(!groups.has(cap))groups.set(cap,[]);
    groups.get(cap).push(t.name);
   }
   const hm=s.local_start.slice(11,16);
   const [h,m]=hm.split(':').map(Number);
   const end=h*60+m+queryMinutes;
   detail.innerHTML='<div class="slot-line"><strong>'+esc(hm)+' – '+fmt(end)+(end>=1440?' (+1 día)':'')+'</strong><span>'+s.tables.length+(s.tables.length===1?' opción':' opciones')+' para '+queryGuests+(queryGuests===1?' persona':' personas')+'</span></div>'+
    [...rooms].map(([room,groups])=>'<h4>'+esc(room)+'</h4>'+[...groups].sort(([a],[b])=>a-b).map(([cap,names])=>
      '<div class="slot-row"><span>'+cap+' cupos</span><div>'+names.sort((a,b)=>String(a).localeCompare(String(b),'es',{numeric:true})).map(name=>'<b>'+esc(name)+'</b>').join('')+'</div></div>').join('')).join('')+
    '<small>Disponibilidad sujeta a confirmación al guardar.</small>';
  }
  function hour(){
   const selected=slots.filter(s=>s.local_start.slice(11,13)===headline.querySelector('select').value);
   times.replaceChildren();
   for(const s of selected){
    const b=document.createElement('button');b.type='button';b.dataset.start=s.local_start;b.textContent=s.local_start.slice(11,16);
    b.onclick=()=>choose(s);times.append(b);
   }
   if(selected.length)choose(selected[0]);
  }
  headline.querySelector('select').onchange=hour;
  box.replaceChildren(headline,times,detail);hour();
 }
 root.addEventListener('input',e=>{
  if(!e.target.closest('#bookingFind'))return;
  result=null;root.querySelector('.slot-browser')?.remove();
 });
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 root.innerHTML='<div class="panel"><h2>Disponibilidad y horarios de atención</h2><p class="muted">Hora de Chile continental. Desmarca un día para cerrarlo o una franja para no ofrecerla.</p><p role="status" aria-live="polite">'+esc(notice)+'</p><label>Fecha de consulta<input id="bookingScheduleDate" type="date" value="'+esc(day)+'" '+(busy?'disabled':'')+'></label><button type="button" class="secondary" data-schedule="reload" '+(busy?'disabled':'')+'>Actualizar horarios</button>'+
 '<div class="panel"><h3>Calendario de reservas</h3><button type="button" class="secondary" data-schedule="week">Semana</button> <button type="button" class="secondary" data-schedule="month">Mes</button> <button type="button" class="ghost" data-schedule="previous">Anterior</button> <button type="button" class="ghost" data-schedule="next">Siguiente</button>'+(calendar?'<div class="booking-table-grid">'+calendar.map(d=>'<div class="booking-table-card"><strong>'+esc(d.date.slice(8,10)+'/'+d.date.slice(5,7))+'</strong><small>'+esc(String(d.total))+' reservas · '+esc(String(d.guests))+' comensales</small><small>'+esc(String(d.confirmed))+' confirmadas · '+esc(String(d.no_show))+' no llegaron</small></div>').join('')+'</div>':'<p class="muted">Sin calendario cargado.</p>')+'</div>'+
 (!data?'':weekForm()+
 '<details><summary>Fecha especial o cierre</summary><form id="bookingSpecial"><fieldset '+(busy?'disabled':'')+'><label>Horario para '+esc(day)+'<input name="windows" value="'+esc(data.special===null?'':show(data.special))+'" placeholder="12:00-16:00, 19:00-23:00"></label><p class="muted">'+(data.special===null?'Usa horario semanal.':'Excepción configurada.')+'</p><button type="submit">Guardar excepción</button> <button type="button" class="secondary" data-schedule="close-day">Cerrar este día</button> <button type="button" class="secondary" data-schedule="clear-special">Restaurar horario semanal</button></fieldset></form></details>'+
 '<details><summary>Bloqueos de mesas y local</summary><form id="bookingBlock"><fieldset '+(busy?'disabled':'')+'><label>Mesa<select name="table">'+opt('','Todo el local')+tables.map(t=>opt(t.id,t.name+' · '+t.capacity+' personas')).join('')+'</select></label><label>Desde<input type="datetime-local" name="start" required value="'+esc(day+'T12:00')+'"></label><label>Hasta<input type="datetime-local" name="end" required value="'+esc(day+'T14:00')+'"></label><label>Motivo<input name="reason" required maxlength="100"></label><button type="submit">Bloquear</button></fieldset></form>'+data.blocks.map(b=>'<p>'+esc(b.reason)+' · '+esc(b.table_id?tables.find(t=>t.id===b.table_id)?.name||'Mesa':'Todo el local')+' · '+esc(new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',dateStyle:'short',timeStyle:'short'}).format(new Date(b.starts_at)))+' <button type="button" class="secondary small" data-schedule="remove" data-id="'+esc(b.id)+'">Retirar bloqueo</button></p>').join('')+'</details>'+
 '<form id="bookingFind"><fieldset '+(busy?'disabled':'')+'><div class="grid two"><label>Personas<input name="guests" type="number" min="1" max="40" value="'+queryGuests+'" required></label><label>Duración (minutos)<input name="minutes" type="number" min="15" max="360" value="'+queryMinutes+'" required></label></div><button type="submit">Buscar disponibilidad</button></fieldset></form>'+
 (result?'<section class="slot-browser">'+(!result.configured?'Activa primero el horario semanal.':result.slots.length?'':'No hay horarios disponibles.')+'</section>':'') )+'</div>';
 if(result?.configured)renderSlots();
 }
 async function read(v){const [s,a]=await Promise.all([rpc('turnia_booking_schedule',{p_restaurant:ctx.rid,p_date:day}),rpc('turnia_booking_day',{p_restaurant:ctx.rid,p_date:day})]);if(!valid(v))return;if(!Array.isArray(s?.week)||s.week.length!==7||!Array.isArray(s.blocks)||!Array.isArray(a?.tables))throw Error('Respuesta inválida');data=s;tables=a.tables;try{const cal=await rpc('turnia_booking_calendar',{p_restaurant:ctx.rid,p_start:calendarStart(),p_days:calendarDays()});if(valid(v))calendar=Array.isArray(cal)?cal:null;}catch{if(valid(v))calendar=null;}}
 async function open(){if(!ctx.allowed||!ctx.rid||busy)return;const v=++version;busy=true;notice='Cargando…';result=null;calendar=null;paint();try{await read(v);if(valid(v))notice='';}catch(e){if(valid(v)){onSessionError(e);notice='No se pudo cargar el horario.';}}finally{if(valid(v)){busy=false;paint();}}}
 async function act(name,args,find=false){if(busy||!ctx.allowed)return;const v=++version;busy=true;notice='Procesando…';result=null;
 const form=name==='turnia_booking_hours_save'?root.querySelector('#bookingHours'):null;
 if(form){expanded=true;form.querySelector('fieldset').disabled=true;form.querySelector('.hours-feedback').textContent=notice;}else paint();
 let saved=false;try{const r=await rpc(name,{p_restaurant:ctx.rid,...args});if(!valid(v))return;if(find){if(!Array.isArray(r?.slots))throw Error('Respuesta inválida');result=r;notice='Consulta actualizada.';}else{saved=true;await read(v);if(valid(v)){notice='Configuración guardada.';onChange();}}}catch(e){if(valid(v)){onSessionError(e);notice=String(e?.message||'No fue posible completar la operación.');}}finally{if(valid(v)){busy=false;if(form&&!saved){form.querySelector('fieldset').disabled=false;form.querySelector('.hours-feedback').textContent=notice;}else paint();}}}
 root.addEventListener('toggle',e=>{if(e.target.id==='weeklyEditor')expanded=e.target.open;},true);
 root.addEventListener('change',e=>{
 const box=e.target.closest('[data-day]');
 if(box&&!busy){
  const i=Number(box.dataset.day),list=box.querySelector('[data-shifts]');
  if(e.target.matches('[data-preset]')&&presets[e.target.value]){
   list.innerHTML=shifts(i,presets[e.target.value]);box.querySelector('[data-day-active]').checked=true;e.target.value='';
  }
  if(box.querySelector('[data-day-active]').checked&&!list.children.length)list.innerHTML=shifts(i,presets.day);
  syncDay(box);return;
 }
 if(e.target.id==='bookingScheduleDate'&&e.target.value&&!busy){day=e.target.value;void open();}});
 root.addEventListener('click',e=>{
 const control=e.target.closest('[data-add-shift],[data-remove-shift]');
 if(control&&!busy){
  const box=control.closest('[data-day]'),list=box.querySelector('[data-shifts]');
  if(control.hasAttribute('data-remove-shift'))control.closest('.hours-shift').remove();
  else if(list.children.length<4){
   list.insertAdjacentHTML('beforeend',shifts(Number(box.dataset.day),[list.children.length?presets.night[0]:presets.morning[0]]));
   list.lastElementChild.querySelector('[data-from]').focus();
  }
  if(!list.children.length)box.querySelector('[data-day-active]').checked=false;
  syncDay(box);return;
 }
 const b=e.target.closest('[data-schedule]');if(!b||busy||!ctx.allowed)return;if(['week','month','previous','next'].includes(b.dataset.schedule)){const a=b.dataset.schedule;if(a==='week'||a==='month')period=a;else if(period==='week')day=dateAt(day,a==='previous'?-7:7);else {const d=new Date(calendarStart()+'T12:00:00Z');d.setUTCMonth(d.getUTCMonth()+(a==='previous'?-1:1));day=d.toISOString().slice(0,10);}void open();return;}if(b.dataset.schedule==='reload')void open();if(b.dataset.schedule==='close-day')void act('turnia_booking_special_save',{p_date:day,p_windows:[]});if(b.dataset.schedule==='clear-special')void act('turnia_booking_special_save',{p_date:day,p_windows:null});if(b.dataset.schedule==='remove'&&window.confirm('¿Retirar este bloqueo?'))void act('turnia_booking_block_remove',{p_id:b.dataset.id});});
 root.addEventListener('submit',e=>{const f=e.target;if(!['bookingHours','bookingSpecial','bookingBlock','bookingFind'].includes(f.id))return;e.preventDefault();if(busy||!ctx.allowed||!f.reportValidity())return;const d=new FormData(f);try{
 if(f.id==='bookingHours')void act('turnia_booking_hours_save',{p_enabled:d.has('enabled'),p_week:readWeek(f)});
 if(f.id==='bookingSpecial')void act('turnia_booking_special_save',{p_date:day,p_windows:parse(d.get('windows'))});
 if(f.id==='bookingBlock')void act('turnia_booking_block_save',{p_table:d.get('table')||null,p_start:d.get('start'),p_end:d.get('end'),p_reason:d.get('reason')});
 if(f.id==='bookingFind'){queryGuests=Number(d.get('guests'));queryMinutes=Number(d.get('minutes'));void act('turnia_booking_availability',{p_date:day,p_guests:Number(d.get('guests')),p_minutes:queryMinutes},true);}
 }catch(err){notice=err.message;const p=root.querySelector('[role="status"]');if(p)p.textContent=notice;const feedback=root.querySelector('.hours-feedback');if(feedback)feedback.textContent=notice;}});
 return {setContext,reset,open};
 }
 window.TurniaBookingSchedule={create};
})();
