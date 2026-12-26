'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const months=Array.from({length:12},(_,i)=>new Intl.DateTimeFormat('es-CL',{month:'long',timeZone:'UTC'}).format(new Date(Date.UTC(2020,i,1))));
 const blank=()=>({id:null,revision:0,title:'',subject:'',body:'',audience:'all',birthday_month:null,cta:'menu',accent:'#167566',discount:null,planned_at:null,status:'draft'});
 const stateLabel={draft:'Borrador',planned:'Fecha prevista',cancelled:'Cancelada'};
 function create({root,rpc,onSessionError=()=>{}}){
 let ctx={allowed:false},generation=0,data=null,doc=blank(),page=0,busy=false,msg='';
 const active=v=>v===generation&&ctx.allowed;
 function reset(){generation++;data=null;doc=blank();page=0;busy=false;msg='';root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.classList.contains('hide'))void open();}else ctx=next;}
 function preview(){
 const p=root.querySelector('#campaignPreview');if(!p)return;
 p.replaceChildren();
 const h=document.createElement('h2');h.textContent=doc.subject||'Asunto de tu promoción';p.append(h);
 const body=document.createElement('p');body.style.whiteSpace='pre-wrap';body.textContent=doc.body||'Escribe aquí tu mensaje.';p.append(body);
 if(doc.discount){const offer=document.createElement('h2');offer.textContent=doc.discount+'% de descuento';p.append(offer);}
 if(doc.cta==='menu'){const c=document.createElement('span');c.textContent='Ver carta digital';c.style.cssText='display:inline-block;padding:12px;border-radius:8px;border:2px solid '+(/^#[0-9a-f]{6}$/i.test(doc.accent)?doc.accent:'#167566');p.append(c);}
 const f=document.createElement('p');f.className='muted';f.textContent='Cancelar suscripción · '+(ctx.name||'Restaurante');p.append(f);
 const n=root.querySelector('#campaignRecipients');if(n)n.textContent=String(doc.audience==='all'?data.subscribed||0:data.months?.[doc.birthday_month]||0)+' destinatarios confirmados estimados';
 const m=root.querySelector('[name=birthday_month]');if(m)m.disabled=busy||doc.audience!=='birthday_month';
 }
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 root.innerHTML='<div class="page-heading"><div><p class="eyebrow">TURNIA MARKETING</p><h1>Campañas</h1><p class="muted">Diseña promociones para '+esc(ctx.name||'tu restaurante')+'. La fecha prevista solo sirve para organizarte. Guardar una campaña no envía correos.</p></div></div><p role="status" class="notice">'+esc(msg)+'</p><p class="notice">Guardar una fecha no aprueba el envío. Revisa el contenido guardado y sus condiciones antes de autorizar su uso.</p>'+
 (!data?'<button type="button" data-campaign="reload" '+(busy?'disabled':'')+'>Actualizar</button>':
 '<div class="panel"><h2>Mis campañas</h2><button type="button" data-campaign="new" '+(busy?'disabled':'')+'>Nueva campaña</button> <button type="button" class="secondary" data-campaign="reload">Actualizar</button>'+
 (data.campaigns.length?'<ul>'+data.campaigns.map((c,i)=>'<li><strong>'+esc(c.title)+'</strong> · '+esc(stateLabel[c.status]||'Borrador')+(c.planned_at?' · '+esc(new Date(c.planned_at).toLocaleString('es-CL',{timeZone:'America/Santiago'})):'')+' <button type="button" class="ghost small" data-campaign="edit" data-index="'+i+'">Editar</button> <button type="button" class="secondary small" data-marketing-review="campaign" data-review-id="'+esc(c.id)+'">Revisar</button></li>').join('')+'</ul>':'<p class="muted">Todavía no hay campañas.</p>')+
 '<button type="button" class="secondary small" data-campaign="prev" '+(page===0?'disabled':'')+'>Anterior</button> <button type="button" class="secondary small" data-campaign="next" '+((page+1)*25>=data.total?'disabled':'')+'>Siguiente</button></div>'+
 '<div class="grid two"><div class="panel"><h2>'+(doc.id?'Editar campaña':'Nueva campaña')+'</h2><form id="campaignForm"><fieldset '+(busy?'disabled':'')+'>'+
 '<label>Nombre interno<input name="title" maxlength="100" required value="'+esc(doc.title)+'"></label>'+
 '<label>Asunto del correo<input name="subject" maxlength="150" required value="'+esc(doc.subject)+'"></label>'+
 '<label>Mensaje<textarea name="body" maxlength="5000" rows="6" required>'+esc(doc.body)+'</textarea></label>'+
 '<label>Destinatarios<select name="audience"><option value="all" '+(doc.audience==='all'?'selected':'')+'>Todos los suscritos</option><option value="birthday_month" '+(doc.audience==='birthday_month'?'selected':'')+'>Cumpleaños por mes</option></select></label>'+
 '<label>Mes<select name="birthday_month"><option value="">Seleccionar</option>'+months.map((m,i)=>'<option value="'+(i+1)+'" '+(doc.birthday_month===i+1?'selected':'')+'>'+esc(m)+'</option>').join('')+'</select></label><p id="campaignRecipients" class="muted"></p>'+
 '<label>Descuento opcional (%)<input name="discount" type="number" min="1" max="100" step="1" value="'+esc(String(doc.discount??''))+'"></label>'+
 '<label>Color de marca<input name="accent" type="color" value="'+esc(doc.accent)+'"></label>'+
 '<label>Botón<select name="cta"><option value="menu" '+(doc.cta==='menu'?'selected':'')+'>Ver carta digital</option><option value="none" '+(doc.cta==='none'?'selected':'')+'>Sin botón</option></select></label>'+
 '<label>Fecha y hora prevista (hora de este dispositivo)<input name="planned_local" type="datetime-local" value="'+esc(doc.planned_at?localDate(doc.planned_at):'')+'"></label>'+
 '<button type="submit" data-action="draft">Guardar borrador</button> <button type="submit" class="secondary" data-action="planned">Guardar fecha prevista</button> '+(doc.id?'<button type="button" class="danger" data-campaign="cancel">Cancelar campaña</button>':'')+'</fieldset></form></div>'+
 '<div class="panel"><h2>Vista previa</h2><p class="muted">Correo ilustrativo · sin envío</p><div id="campaignPreview"></div></div></div>');
 preview();
 }
 function localDate(value){const d=new Date(value);return new Date(d.getTime()-d.getTimezoneOffset()*60000).toISOString().slice(0,16);}
 async function open(force=false){if(!ctx.allowed||!ctx.rid||busy||(!force&&data))return;const v=++generation;busy=true;msg='Cargando campañas…';paint();try{const r=await rpc('turnia_campaign_list',{p_restaurant:ctx.rid,p_page:page});if(!active(v))return;if(!Array.isArray(r?.campaigns))throw Error('invalid');data=r;msg='';}catch(e){if(active(v)){onSessionError(e);msg='No pudimos cargar las campañas.';data=null;}}finally{if(active(v)){busy=false;paint();}}}
 function read(form){const f=new FormData(form);for(const k of ['title','subject','body','audience','cta','accent'])doc[k]=String(f.get(k)||'');doc.birthday_month=doc.audience==='birthday_month'&&f.get('birthday_month')?Number(f.get('birthday_month')):null;doc.discount=f.get('discount')?Number(f.get('discount')):null;const p=f.get('planned_local');doc.planned_at=p?new Date(p).toISOString():null;}
 async function save(action){
 if(busy||!ctx.allowed)return;
 if(action!=='cancelled'){const form=root.querySelector('#campaignForm');if(!form.reportValidity())return;read(form);if(!doc.title.trim()||!doc.subject.trim()||!doc.body.trim()||doc.audience==='birthday_month'&&!doc.birthday_month){msg='Completa el nombre, asunto, mensaje y segmento.';paint();return;}if(action==='planned'&&(!doc.planned_at||Date.parse(doc.planned_at)<=Date.now())){msg='Selecciona una fecha futura.';paint();return;}}
 if(action==='cancelled'&&!window.confirm('¿Cancelar esta campaña?'))return;
 const v=++generation;busy=true;msg='Guardando…';paint();
 try{await rpc('turnia_campaign_save',{p_restaurant:ctx.rid,p_id:doc.id,p_revision:doc.revision,p_document:doc,p_action:action});if(!active(v))return;doc=blank();page=0;busy=false;await open(true);if(active(v+1)&&data){msg='Campaña guardada. Puedes revisar esta versión desde la lista.';paint();}}
 catch(e){if(active(v)){onSessionError(e);busy=false;msg='No pudimos guardar. Revisa los campos o actualiza si otra sesión cambió la campaña.';paint();}}
 }
 root.addEventListener('input',e=>{if(e.target.closest('#campaignForm')&&!busy){read(e.target.form);preview();}});
 root.addEventListener('submit',e=>{if(e.target.id==='campaignForm'){e.preventDefault();void save(e.submitter?.dataset.action==='planned'?'planned':'draft');}});
 root.addEventListener('click',e=>{const b=e.target.closest('[data-campaign]');if(!b||busy||!ctx.allowed||b.disabled)return;const a=b.dataset.campaign;if(a==='new'){doc=blank();paint();}else if(a==='edit'){const c=data?.campaigns[Number(b.dataset.index)];if(c){doc={...c};paint();}}else if(a==='cancel'){void save('cancelled');}else{if(a==='next')page++;if(a==='prev')page=Math.max(0,page-1);void open(true);}});
 return {setContext,reset,open};
 }
 window.TurniaCampaigns={create};
})();
