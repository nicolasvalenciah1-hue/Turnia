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
 let calendar=null,period='week';
 const dateAt=(s,n)=>{const d=new Date(s+'T12:00:00Z');d.setUTCDate(d.getUTCDate()+n);return d.toISOString().slice(0,10);};
 const calendarStart=()=>period==='month'?day.slice(0,7)+'-01':dateAt(day,-((new Date(day+'T12:00:00Z').getUTCDay()+6)%7));
 const calendarDays=()=>period==='month'?new Date(Date.UTC(Number(day.slice(0,4)),Number(day.slice(5,7)),0)).getUTCDate():7;
 function reset(){version++;busy=false;day=today();data=null;tables=[];result=null;calendar=null;period='week';notice='';root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.closest('.tab')?.classList.contains('hide'))void open();}else ctx=next;}
 const opt=(v,l)=>'<option value="'+esc(v)+'">'+esc(l)+'</option>';
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 root.innerHTML='<div class="panel"><h2>Disponibilidad y horarios de atención</h2><p class="muted">Configura las franjas de servicio antes de consultar horarios disponibles. Formato: 12:00-16:00, 19:00-01:00. Campo vacío = cerrado. Hora de Chile continental.</p><p role="status" aria-live="polite">'+esc(notice)+'</p><label>Fecha de consulta<input id="bookingScheduleDate" type="date" value="'+esc(day)+'" '+(busy?'disabled':'')+'></label><button type="button" class="secondary" data-schedule="reload" '+(busy?'disabled':'')+'>Actualizar horarios</button>'+
 '<div class="panel"><h3>Calendario de reservas</h3><button type="button" class="secondary" data-schedule="week">Semana</button> <button type="button" class="secondary" data-schedule="month">Mes</button> <button type="button" class="ghost" data-schedule="previous">Anterior</button> <button type="button" class="ghost" data-schedule="next">Siguiente</button>'+(calendar?'<div class="booking-table-grid">'+calendar.map(d=>'<div class="booking-table-card"><strong>'+esc(d.date.slice(8,10)+'/'+d.date.slice(5,7))+'</strong><small>'+esc(String(d.total))+' reservas · '+esc(String(d.guests))+' comensales</small><small>'+esc(String(d.confirmed))+' confirmadas · '+esc(String(d.no_show))+' no llegaron</small></div>').join('')+'</div>':'<p class="muted">Sin calendario cargado.</p>')+'</div>'+
 (!data?'':'<details><summary>Horario semanal</summary><form id="bookingHours"><fieldset '+(busy?'disabled':'')+'><label><input type="checkbox" name="enabled" '+(data.enabled?'checked':'')+'> Aplicar horarios a nuevas reservas</label>'+names.map((n,i)=>'<label>'+n+'<input name="day'+i+'" value="'+esc(show(data.week[i]))+'" placeholder="12:00-16:00, 19:00-23:00"></label>').join('')+'<button type="submit">Guardar horario semanal</button></fieldset></form></details>'+
 '<details><summary>Fecha especial o cierre</summary><form id="bookingSpecial"><fieldset '+(busy?'disabled':'')+'><label>Horario para '+esc(day)+'<input name="windows" value="'+esc(data.special===null?'':show(data.special))+'" placeholder="Vacío para cierre"></label><p class="muted">'+(data.special===null?'Usa horario semanal.':'Excepción configurada.')+'</p><button type="submit">Guardar excepción</button> <button type="button" class="secondary" data-schedule="clear-special">Restaurar horario semanal</button></fieldset></form></details>'+
 '<details><summary>Bloqueos de mesas y local</summary><form id="bookingBlock"><fieldset '+(busy?'disabled':'')+'><label>Mesa<select name="table">'+opt('','Todo el local')+tables.map(t=>opt(t.id,t.name+' · '+t.capacity+' personas')).join('')+'</select></label><label>Desde<input type="datetime-local" name="start" required value="'+esc(day+'T12:00')+'"></label><label>Hasta<input type="datetime-local" name="end" required value="'+esc(day+'T14:00')+'"></label><label>Motivo<input name="reason" required maxlength="100"></label><button type="submit">Bloquear</button></fieldset></form>'+data.blocks.map(b=>'<p>'+esc(b.reason)+' · '+esc(b.table_id?tables.find(t=>t.id===b.table_id)?.name||'Mesa':'Todo el local')+' · '+esc(new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',dateStyle:'short',timeStyle:'short'}).format(new Date(b.starts_at)))+' <button type="button" class="secondary small" data-schedule="remove" data-id="'+esc(b.id)+'">Retirar bloqueo</button></p>').join('')+'</details>'+
 '<form id="bookingFind"><fieldset '+(busy?'disabled':'')+'><div class="grid two"><label>Personas<input name="guests" type="number" min="1" max="40" value="2" required></label><label>Duración (minutos)<input name="minutes" type="number" min="15" max="360" value="90" required></label></div><button type="submit">Buscar disponibilidad</button></fieldset></form>'+
 (result?(!result.configured?'<p>Activa primero el horario semanal.</p>':result.slots.length?'<div style="overflow-x:auto"><table><thead><tr><th>Inicio</th><th>Mesas disponibles</th></tr></thead><tbody>'+result.slots.map(s=>'<tr><td>'+esc(s.local_start.slice(11))+'</td><td>'+s.tables.map(t=>esc(t.room+' · '+t.name+' ('+t.capacity+')')).join(', ')+'</td></tr>').join('')+'</tbody></table></div><p class="muted">Disponibilidad estimada; se comprueba nuevamente al guardar la reserva.</p>':'<p>No hay horarios disponibles.</p>'):'') )+'</div>';
 }
 async function read(v){const [s,a]=await Promise.all([rpc('turnia_booking_schedule',{p_restaurant:ctx.rid,p_date:day}),rpc('turnia_booking_day',{p_restaurant:ctx.rid,p_date:day})]);if(!valid(v))return;if(!Array.isArray(s?.week)||s.week.length!==7||!Array.isArray(s.blocks)||!Array.isArray(a?.tables))throw Error('Respuesta inválida');data=s;tables=a.tables;try{const cal=await rpc('turnia_booking_calendar',{p_restaurant:ctx.rid,p_start:calendarStart(),p_days:calendarDays()});if(valid(v))calendar=Array.isArray(cal)?cal:null;}catch{if(valid(v))calendar=null;}}
 async function open(){if(!ctx.allowed||!ctx.rid||busy)return;const v=++version;busy=true;notice='Cargando…';result=null;calendar=null;paint();try{await read(v);if(valid(v))notice='';}catch(e){if(valid(v)){onSessionError(e);notice='No se pudo cargar el horario.';}}finally{if(valid(v)){busy=false;paint();}}}
 async function act(name,args,find=false){if(busy||!ctx.allowed)return;const v=++version;busy=true;notice='Procesando…';result=null;paint();try{const r=await rpc(name,{p_restaurant:ctx.rid,...args});if(!valid(v))return;if(find){if(!Array.isArray(r?.slots))throw Error('Respuesta inválida');result=r;notice='Consulta actualizada.';}else{await read(v);if(valid(v)){notice='Configuración guardada.';onChange();}}}catch(e){if(valid(v)){onSessionError(e);notice=String(e?.message||'No fue posible completar la operación.');}}finally{if(valid(v)){busy=false;paint();}}}
 root.addEventListener('change',e=>{if(e.target.id==='bookingScheduleDate'&&e.target.value&&!busy){day=e.target.value;void open();}});
 root.addEventListener('click',e=>{const b=e.target.closest('[data-schedule]');if(!b||busy||!ctx.allowed)return;if(['week','month','previous','next'].includes(b.dataset.schedule)){const a=b.dataset.schedule;if(a==='week'||a==='month')period=a;else if(period==='week')day=dateAt(day,a==='previous'?-7:7);else {const d=new Date(calendarStart()+'T12:00:00Z');d.setUTCMonth(d.getUTCMonth()+(a==='previous'?-1:1));day=d.toISOString().slice(0,10);}void open();return;}if(b.dataset.schedule==='reload')void open();if(b.dataset.schedule==='clear-special')void act('turnia_booking_special_save',{p_date:day,p_windows:null});if(b.dataset.schedule==='remove'&&window.confirm('¿Retirar este bloqueo?'))void act('turnia_booking_block_remove',{p_id:b.dataset.id});});
 root.addEventListener('submit',e=>{const f=e.target;if(!['bookingHours','bookingSpecial','bookingBlock','bookingFind'].includes(f.id))return;e.preventDefault();if(busy||!ctx.allowed||!f.reportValidity())return;const d=new FormData(f);try{
 if(f.id==='bookingHours')void act('turnia_booking_hours_save',{p_enabled:d.has('enabled'),p_week:names.map((_,i)=>parse(d.get('day'+i)))});
 if(f.id==='bookingSpecial')void act('turnia_booking_special_save',{p_date:day,p_windows:parse(d.get('windows'))});
 if(f.id==='bookingBlock')void act('turnia_booking_block_save',{p_table:d.get('table')||null,p_start:d.get('start'),p_end:d.get('end'),p_reason:d.get('reason')});
 if(f.id==='bookingFind')void act('turnia_booking_availability',{p_date:day,p_guests:Number(d.get('guests')),p_minutes:Number(d.get('minutes'))},true);
 }catch(err){notice=err.message;const p=root.querySelector('[role="status"]');if(p)p.textContent=notice;}});
 return {setContext,reset,open};
 }
 window.TurniaBookingSchedule={create};
})();
