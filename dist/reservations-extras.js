'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const clp=n=>new Intl.NumberFormat('es-CL',{style:'currency',currency:'CLP'}).format(Number(n)||0);
 const today=()=>new Intl.DateTimeFormat('en-CA',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date());
 const states={quoted:'Cotizado',pending:'Pendiente',approved:'Aprobado (simulado)',rejected:'Rechazado',expired:'Vencido',refund_pending:'Devolución pendiente',refunded:'Devuelto (simulado)',review:'Revisión manual'};
 const transitions={quoted:['pending','approved','rejected','expire'],pending:['approved','rejected','expire'],approved:['refund'],refund_pending:['refund_complete'],expired:['approved']};
 const actions={pending:'Pendiente',approved:'Aprobar prueba',rejected:'Rechazar prueba',expire:'Vencer',refund:'Solicitar devolución de prueba',refund_complete:'Completar devolución de prueba'};
 function create({root,rpc,onSessionError=()=>{}}){
 let ctx={},version=0,busy=false,data=null,groups=[],tables=[],rooms=[],notice='',draft=null,quoteRequest=null;
 const valid=v=>v===version&&ctx.allowed;
 function reset(){version++;busy=false;data=null;groups=[];tables=[];rooms=[];notice='';draft=null;quoteRequest=null;root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.closest('.tab')?.classList.contains('hide'))void open();}else ctx=next;}
 const label=t=>((rooms.find(r=>r.id===t.room_id)?.name||'')+' · '+t.name+' ('+t.capacity+')');
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 const p=data?.policy;
 root.innerHTML='<div class="panel"><h2>Combinaciones automáticas de mesas</h2><p class="muted">Autoriza solo mesas que se puedan unir físicamente. Turnia prioriza la menor cantidad de mesas y capacidad suficiente.</p><button type="button" class="secondary" data-extra="reload">Actualizar</button> <button type="button" data-extra="new">Nueva combinación</button><p role="status" aria-live="polite">'+esc(notice)+'</p>'+
 (draft?'<form id="bookingGroup"><fieldset '+(busy?'disabled':'')+'><label>Nombre<input name="label" maxlength="80" required value="'+esc(draft.label)+'"></label><legend>Selecciona entre 2 y 4 mesas</legend>'+tables.filter(t=>(t.active&&rooms.some(r=>r.id===t.room_id&&r.active))||draft.table_ids.includes(t.id)).map(t=>'<label><input type="checkbox" name="table_ids" value="'+esc(t.id)+'" '+(draft.table_ids.includes(t.id)?'checked':'')+'> '+esc(label(t))+'</label>').join('')+'<label><input type="checkbox" name="active" '+(draft.active?'checked':'')+'> Habilitada</label><button type="submit">Guardar combinación</button> <button type="button" class="ghost" data-extra="clear">Cancelar</button></fieldset></form>':'')+
 groups.map(g=>'<p><strong>'+esc(g.label)+'</strong> · '+(g.active?'Activa':'Inactiva')+' · '+g.table_ids.map(id=>esc(tables.find(t=>t.id===id)?.name||'Mesa')).join(' + ')+' <button type="button" class="secondary small" data-extra="edit" data-id="'+esc(g.id)+'">Editar</button></p>').join('')+'</div>'+
 '<div class="panel"><h2>Garantías de reserva — simulador</h2><p class="muted">No se cobran pagos ni se modifican reservas. Configura una política de prueba y simula respuestas del proveedor.</p>'+
 (p?'<form id="bookingGuarantee"><fieldset '+(busy?'disabled':'')+'><label>Modalidad<select name="mode">'+[['free','Sin garantía'],['fixed','Importe fijo'],['per_person','Por persona']].map(([v,l])=>'<option value="'+v+'" '+(p.mode===v?'selected':'')+'>'+l+'</option>').join('')+'</select></label><label>Importe en CLP<input name="amount" type="number" min="0" max="1000000" required value="'+p.amount_clp+'"></label><label>Plazo de cancelación (horas)<input name="hours" type="number" min="2" max="72" required value="'+p.cancellation_hours+'"></label><label>Condiciones de devolución y uso (borrador)<textarea name="terms" maxlength="1000">'+esc(p.terms)+'</textarea></label><button type="submit">Guardar política de prueba</button></fieldset></form>'+
 '<form id="bookingQuote"><fieldset '+(busy?'disabled':'')+'><label>Comensales para cotización de prueba<input name="guests" type="number" min="1" max="40" value="4" required></label><button type="submit">Simular cotización</button></fieldset></form>'+
 (data.trials||[]).map(v=>'<div class="booking-room"><strong>'+esc(clp(v.amount_clp))+' · '+esc(states[v.state]||v.state)+'</strong><p class="muted">'+v.party_size+' personas · operación ficticia</p>'+ (transitions[v.state]||[]).map(a=>'<button type="button" class="secondary small" data-extra="simulate" data-id="'+esc(v.id)+'" data-outcome="'+a+'">'+actions[a]+'</button>').join(' ')+'</div>').join(''):'<p>Sin configuración cargada.</p>')+'</div>';
 }
 async function read(v){const [g,a,p]=await Promise.all([rpc('turnia_booking_group_list',{p_restaurant:ctx.rid}),rpc('turnia_booking_day',{p_restaurant:ctx.rid,p_date:today()}),rpc('turnia_booking_guarantee_list',{p_restaurant:ctx.rid})]);if(!valid(v))return;if(!Array.isArray(g)||!Array.isArray(a?.tables)||!Array.isArray(a.rooms)||!p?.policy)throw Error('Datos no disponibles');groups=g;tables=a.tables;rooms=a.rooms;data=p;}
 async function open(){if(!ctx.allowed||!ctx.rid||busy)return;const v=++version;busy=true;notice='Cargando…';paint();try{await read(v);if(valid(v))notice='';}catch(e){if(valid(v)){onSessionError(e);notice='No se pudo cargar la configuración.';}}finally{if(valid(v)){busy=false;paint();}}}
 async function act(name,args,done=()=>{}){if(busy||!ctx.allowed)return;const v=++version;busy=true;notice='Guardando…';paint();try{const r=await rpc(name,{p_restaurant:ctx.rid,...args});if(!valid(v))return;done(r);await read(v);if(valid(v))notice=r?.state==='free'?'Sin garantía configurada.':'Cambios guardados.';}catch(e){if(valid(v)){onSessionError(e);notice=String(e?.message||'No fue posible completar la prueba.');}}finally{if(valid(v)){busy=false;paint();}}}
 root.addEventListener('click',e=>{const b=e.target.closest('[data-extra]');if(!b||busy||!ctx.allowed)return;const a=b.dataset.extra;
 if(a==='reload'){void open();return;}if(a==='new')draft={id:null,label:'',table_ids:[],active:true};if(a==='clear')draft=null;
 if(a==='edit'){const g=groups.find(x=>x.id===b.dataset.id);if(g)draft={...g};}
 if(a==='simulate'){const t=data?.trials.find(x=>x.id===b.dataset.id);if(!t||!window.confirm('¿Ejecutar este evento ficticio? No se mueve dinero.'))return;void act('turnia_booking_guarantee_simulate',{p_id:t.id,p_revision:t.revision,p_event:crypto.randomUUID(),p_outcome:b.dataset.outcome,p_amount:t.amount_clp,p_currency:'CLP'});return;}paint();});
 root.addEventListener('submit',e=>{const f=e.target;if(!['bookingGroup','bookingGuarantee','bookingQuote'].includes(f.id))return;e.preventDefault();if(busy||!ctx.allowed||!f.reportValidity())return;const d=new FormData(f);
 if(f.id==='bookingGroup'&&draft){draft={...draft,label:String(d.get('label')),table_ids:d.getAll('table_ids').map(String),active:d.has('active')};if(draft.table_ids.length<2||draft.table_ids.length>4){notice='Selecciona entre dos y cuatro mesas.';paint();return;}void act('turnia_booking_group_save',{p_id:draft.id,p_label:draft.label,p_tables:draft.table_ids,p_active:draft.active},()=>{draft=null;});}
 if(f.id==='bookingGuarantee'&&data?.policy)void act('turnia_booking_guarantee_save',{p_revision:data.policy.revision,p_document:{mode:String(d.get('mode')),amount_clp:Number(d.get('amount')),cancellation_hours:Number(d.get('hours')),terms:String(d.get('terms'))}});
 if(f.id==='bookingQuote'){quoteRequest=quoteRequest||crypto.randomUUID();void act('turnia_booking_guarantee_quote',{p_request:quoteRequest,p_guests:Number(d.get('guests'))},()=>{quoteRequest=null;});}
 });
 return {setContext,reset,open};
 }
 window.TurniaBookingExtras={create};
})();
