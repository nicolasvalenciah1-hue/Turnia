'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const templates={birthday:{label:'Cumpleaños',subject:'¡Celebremos tu cumpleaños!',body:'Tenemos un beneficio especial para ti. Consulta las condiciones en el restaurante.',weekday:null},welcome:{label:'Bienvenida',subject:'¡Bienvenido a nuestro club!',body:'Gracias por suscribirte. Descubre nuestras novedades y beneficios.',weekday:null},happy_hour:{label:'Happy Hour',subject:'¡Hoy tenemos Happy Hour!',body:'Te esperamos para disfrutar de nuestras promociones.',weekday:4},weekly:{label:'Promoción semanal',subject:'Descubre nuestras promociones',body:'Tenemos novedades para tu próxima visita.',weekday:5}};
 const weekdays=['Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'];
 function create({root,rpc,onSessionError=()=>{}}){
 let ctx={allowed:false},generation=0,busy=false,data=null,msg='';
 const drafts=new Map();
 const valid=v=>generation===v&&ctx.allowed;
 function reset(){drafts.clear();generation++;busy=false;data=null;msg='';root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.classList.contains('hide'))void open();}else ctx=next;}
 function deliverySummary(){
   if(typeof data.confirmed_contacts!=='number')return '<p class="notice">Falta consultar el estado de envío del restaurante.</p>';
   const paused=[];
   if(!data.local_enabled)paused.push('Revisa la publicación de la carta y la habilitación de promociones del local.');
   if(!data.budget_configured)paused.push('El servicio aún no tiene cupo promocional configurado.');
   return '<div class="panel"><h2>'+ (paused.length?'Promociones en pausa':'Configuración del restaurante')+'</h2>'+
     '<p><strong>'+Number(data.confirmed_contacts)+'</strong> contactos confirmados con consentimiento vigente y sin bloqueo de correo.</p>'+
     '<p class="state-text">'+(paused.join(' ')||'El envío también depende del servicio de correo, la aprobación vigente y los límites de frecuencia y consumo.')+'</p></div>';
 }
 function ruleStatus(r){
   if(!r.revision)return 'Sin guardar';
   if(!r.enabled)return 'Desactivada';
   if(!Object.hasOwn(r,'approved_at'))return 'Comprueba la aprobación en la revisión de contenido.';
   if(!r.approved_at)return 'Pendiente de aprobación';
   if(!r.plan_allowed)return 'Aprobada · Revisa el plan o el cupo mensual';
   if((r.kind==='birthday'||r.coupon_discount!=null)&&!data.automatic_coupons)return 'Aprobada · Cupones automáticos en pausa';
   return 'Contenido aprobado';
 }
 root.addEventListener('turnia-reviewed',e=>{
   if(!data||!ctx.allowed||ctx.rid!==e.detail.restaurant)return;
   const r=data.rules.find(row=>row.kind===e.detail.kind);
   if(!r)return;
   const note=root.querySelector('[data-rule-state="'+r.kind+'"]');
   if(!note||drafts.has(r.kind))return;
   if(r.revision!==e.detail.revision){note.textContent='Hay otra versión guardada. Actualiza para consultarla.';return;}
   r.approved_at=e.detail.approved?true:null;
   note.textContent=ruleStatus(r);
 });
 function remember(form){
   const fields=new FormData(form);
   drafts.set(form.dataset.rule,{revision:Number(form.dataset.revision),fields});
   const panel=form.closest('.panel');
   panel.querySelector('[data-rule-state]').textContent='Cambios sin guardar';
   const review=panel.querySelector('[data-marketing-review]');
   if(review)review.disabled=true;
 }
 function restore(){
   for(const form of root.querySelectorAll('form[data-rule]')){
     const draft=drafts.get(form.dataset.rule);
     if(!draft)continue;
     for(const field of form.elements){
       if(!field.name)continue;
       if(field.type==='checkbox')field.checked=draft.fields.has(field.name);
       else if(draft.fields.has(field.name))field.value=draft.fields.get(field.name);
     }
     const panel=form.closest('.panel');
     const review=panel.querySelector('[data-marketing-review]');
     if(review)review.disabled=true;
     const stale=draft.revision!==Number(form.dataset.revision);
     panel.querySelector('[data-rule-state]').textContent=stale?'Otra persona cambió la regla. Copia tu texto y actualiza antes de guardar.':'Cambios sin guardar';
     if(stale)form.querySelector('[type="submit"]').disabled=true;
   }
 }
 root.addEventListener('input',e=>{
   const form=e.target.closest('form[data-rule]');
   if(form&&ctx.allowed&&!busy)remember(form);
 });
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 root.innerHTML='<div class="page-heading"><div><p class="eyebrow">TURNIA MARKETING</p><h1>Automatizaciones</h1><p class="muted">Configura las reglas de '+esc(ctx.name||'tu restaurante')+'.</p></div></div><p class="notice" role="status">'+esc(msg)+'</p><p class="notice">La previsión es una simulación. Guardar un cambio requiere volver a aprobar esa versión antes de enviar.</p>'+
 '<button type="button" data-rules-reload class="secondary" '+(busy?'disabled':'')+'>Actualizar</button>'+
 (!data?'': deliverySummary()+'<p class="muted">Cumpleaños: '+esc(String(data.birthday_discount_percent))+'% de descuento, '+esc(String(data.birthday_lead_days))+' días antes (configurado en Marketing).</p>'+
 '<div class="grid two">'+Object.entries(templates).map(([kind,t])=>{const r=data.rules.find(x=>x.kind===kind)||{...t,enabled:false,revision:0,local_time:'12:00'};return '<div class="panel"><h2>'+t.label+'</h2><p class="state-text" data-rule-state="'+kind+'">'+ruleStatus(r)+'</p><form data-rule="'+kind+'" data-revision="'+Number(r.revision)+'"><fieldset '+(busy?'disabled':'')+'><label><input type="checkbox" name="enabled" '+(r.enabled?'checked':'')+'> Preparar regla</label><label>Asunto<input name="subject" maxlength="150" required value="'+esc(r.subject)+'"></label><label>Mensaje<textarea name="body" maxlength="5000" rows="3" required>'+esc(r.body)+'</textarea></label>'+
 (t.weekday!==null?'<label>Día<select name="weekday">'+weekdays.map((d,i)=>'<option value="'+(i+1)+'" '+(r.weekday===i+1?'selected':'')+'>'+d+'</option>').join('')+'</select></label>':'')+
 (kind==='welcome'?'<p class="muted">La bienvenida corresponde a la primera confirmación elegible de cada contacto. Las altas futuras no se incluyen en la previsión.</p><input type="hidden" name="local_time" value="12:00">':'<label>Hora de Chile continental<input name="local_time" type="time" required value="'+esc(String(r.local_time).slice(0,5))+'"></label>')+
 '<button type="submit">Guardar regla</button></fieldset></form>'+ (r.revision?'<button type="button" class="secondary" data-marketing-review="'+kind+'" data-review-id="'+kind+'">Revisar contenido guardado</button>':'')+'</div>';}).join('')+'</div>'+
 '<div class="panel"><h2>Previsión de los próximos 7 días</h2><p class="muted">Estimación por regla según el consentimiento actual y los intentos recientes. Puede variar por aprobaciones, otras promociones o cupos. No confirma envíos.</p>'+
 (data.upcoming.length?'<div style="overflow-x:auto"><table><thead><tr><th>Regla</th><th>Fecha (Chile)</th><th>Hora</th><th>Destinatarios</th></tr></thead><tbody>'+data.upcoming.map(x=>'<tr><td>'+esc(templates[x.kind]?.label||x.kind)+'</td><td>'+esc(x.date)+'</td><td>'+esc(String(x.time).slice(0,5))+'</td><td>'+esc(String(x.recipients))+'</td></tr>').join('')+'</tbody></table></div>':'<p>No hay reglas recurrentes previstas.</p>')+'</div>');
 restore();
 }
 async function open(force=false){if(!ctx.allowed||!ctx.rid||busy||(!force&&data))return;const v=++generation;busy=true;msg='Cargando reglas…';paint();try{const r=await rpc('turnia_rules_preview',{p_restaurant:ctx.rid});if(!valid(v))return;if(!Array.isArray(r?.rules)||!Array.isArray(r?.upcoming))throw Error('invalid');data=r;msg='';}catch(e){if(valid(v)){onSessionError(e);data=null;msg='No pudimos cargar las automatizaciones.';}}finally{if(valid(v)){busy=false;paint();}}}
 async function save(form){if(busy||!ctx.allowed||!data||!form.reportValidity())return;const f=new FormData(form),kind=form.dataset.rule,revision=Number(form.dataset.revision);if(!templates[kind]||form.querySelector('[type=submit]').disabled)return;
 const doc={enabled:f.has('enabled'),subject:String(f.get('subject')||'').trim(),body:String(f.get('body')||'').trim(),weekday:f.has('weekday')?Number(f.get('weekday')):null,local_time:String(f.get('local_time')||'')};
 if(drafts.has(kind)&&drafts.get(kind).revision!==revision)return;
 remember(form);
 if(!doc.subject||!doc.body){msg='Completa el asunto y el mensaje.';paint();return;}
 const v=++generation;busy=true;msg='Guardando regla…';paint();
 try{await rpc('turnia_rules_save',{p_restaurant:ctx.rid,p_kind:kind,p_revision:revision,p_document:doc});if(!valid(v))return;
 drafts.delete(kind);busy=false;await open(true);
 if(valid(v+1)){msg=data?'Regla guardada. Revisa el estado de aprobación de la nueva versión.':'Regla guardada. Actualiza para consultar la nueva versión.';paint();}}
 catch(e){if(valid(v)){onSessionError(e);busy=false;msg='No pudimos guardar la regla. Revisa los campos o actualiza.';paint();}}
 }
 root.addEventListener('submit',e=>{if(e.target.matches('form[data-rule]')){e.preventDefault();void save(e.target);}});
 root.addEventListener('click',e=>{if(!e.target.closest('[data-rules-reload]')||busy)return;
 if(drafts.size&&!window.confirm('¿Descartar los cambios sin guardar de las reglas y actualizar?'))return;
 drafts.clear();void open(true);});
 return {setContext,reset,open};
 }
 window.TurniaMarketingRules={create};
})();
