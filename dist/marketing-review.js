'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const labels={campaign:'Campaña',birthday:'Cumpleaños',welcome:'Bienvenida',happy_hour:'Happy Hour',weekly:'Promoción semanal'};
 function create({root,rpc,onSessionError=()=>{}}){
  let ctx={allowed:false},generation=0,dialog=null,returnFocus=null,busy=false;
  function close(){generation++;busy=false;if(dialog){dialog.remove();dialog=null;}if(returnFocus?.isConnected)returnFocus.focus();returnFocus=null;}
  function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed)close();ctx=next;}
  function reset(){close();ctx={allowed:false};}
  async function open(button){
   if(!ctx.allowed||busy)return;close();returnFocus=button;const v=++generation;busy=true;
   dialog=document.createElement('dialog');dialog.className='marketing-review';dialog.setAttribute('aria-label','Revisar contenido comercial');
   dialog.innerHTML='<p role="status">Cargando contenido guardado…</p><button type="button" data-review-close>Cerrar</button>';
   root.append(dialog);dialog.addEventListener('cancel',e=>{e.preventDefault();close();});dialog.addEventListener('click',e=>{if(e.target.closest('[data-review-close]'))close();});
   if(typeof dialog.showModal==='function')dialog.showModal();else dialog.setAttribute('open','');
   try{
    const snapshot=await rpc('turnia_marketing_review_get',{p_restaurant:ctx.rid,p_source:button.dataset.marketingReview,p_id:button.dataset.reviewId});
    if(v!==generation||!ctx.allowed)return;
    const d=snapshot?.document;if(!d||!Number.isInteger(d.revision)||!labels[snapshot.source])throw Error('invalid');
    const approval=snapshot.approval,current=approval?.revision===d.revision;
    const schedule=snapshot.source==='campaign'?(d.planned_at?new Date(d.planned_at).toLocaleString('es-CL',{timeZone:'America/Santiago'})+' · Chile':'Sin fecha prevista'):
     snapshot.source==='welcome'?'Al confirmar una suscripción':(d.weekday?'Día '+d.weekday+' (lunes = 1) · ':'')+String(d.local_time||'')+' · Chile';
    dialog.innerHTML='<h2>Revisar '+esc(labels[snapshot.source])+'</h2><p>'+esc(ctx.name||'Restaurante')+' · Versión '+d.revision+'</p><p class="notice">'+(current?'Esta versión tiene aprobación registrada.':'Esta versión aún no tiene aprobación vigente.')+'</p>'+
     '<h3>'+esc(d.subject)+'</h3><p class="marketing-review-message">'+esc(d.body)+'</p><p><strong>Programación:</strong> '+esc(schedule)+'</p>'+
     (snapshot.source==='campaign'?'<p><strong>Segmento:</strong> '+(d.audience==='birthday_month'?'Cumpleaños del mes '+Number(d.birthday_month):'Todos los suscriptores confirmados')+'</p><p><strong>Enlace:</strong> '+(d.cta==='menu'?'Carta digital':'Sin botón')+'</p>':'')+
     (snapshot.source==='birthday'?'<p><strong>Anticipación:</strong> '+Number(snapshot.birthday_lead_days)+' días antes del cumpleaños.</p>':'')+
     '<p>Aprobar permite usar esta versión cuando los envíos estén habilitados. No activa el servicio ni confirma la entrega. Los cambios de contenido requieren una nueva revisión.</p>'+
     '<form><fieldset><p role="status" data-review-status></p>'+
     (snapshot.discount!==null&&snapshot.discount!==undefined?'<p><strong>Descuento: '+Number(snapshot.discount)+'%</strong></p><label>Vigencia del cupón (días)<input name="days" type="number" min="1" max="90" step="1" required value="'+Number(approval?.coupon_valid_days||7)+'"></label><label>Condiciones del beneficio<textarea name="terms" maxlength="500" required>'+esc(approval?.coupon_terms||'')+'</textarea></label>':'')+
     '<label><input name="ack" type="checkbox" required> Revisé el contenido, el segmento, la programación y las condiciones.</label><button type="submit">Aprobar esta versión</button> '+
     (approval?'<button type="button" class="danger" data-review-revoke>Retirar aprobación</button> ':'')+
     '<button type="button" class="secondary" data-review-close>Cerrar</button></fieldset></form>';
    busy=false;
    async function save(approve){
     if(busy||v!==generation||!ctx.allowed)return;
     const form=dialog.querySelector('form');if(approve&&!form.reportValidity())return;
     const fields=new FormData(form),coupon=approve&&snapshot.discount!=null?{discount:snapshot.discount,valid_days:Number(fields.get('days')),terms:String(fields.get('terms')||'').trim()}:null;
     busy=true;form.querySelector('fieldset').disabled=true;const status=dialog.querySelector('[data-review-status]');status.textContent='Guardando revisión…';
     try{
      const ok=await rpc('turnia_marketing_review_set',{p_restaurant:ctx.rid,p_source:snapshot.source,p_id:snapshot.source_id,p_revision:d.revision,p_approve:approve,p_coupon:coupon});
      if(v!==generation||!ctx.allowed)return;if(ok!==true)throw Error('invalid');
      button.dispatchEvent(new CustomEvent('turnia-reviewed',{bubbles:true,detail:{restaurant:ctx.rid,kind:snapshot.source,revision:d.revision,approved:approve}}));
      busy=false;dialog.innerHTML='<p role="status">'+(approve?'Aprobación registrada para esta versión.':'Aprobación retirada. Los envíos ya en curso pueden completarse.')+'</p><button type="button" data-review-close>Cerrar</button>';dialog.querySelector('button').focus();
     }catch(e){if(v===generation){onSessionError(e);if(v!==generation)return;status.textContent='No pudimos registrar la revisión. Cierra y vuelve a abrir para comprobar cambios o permisos.';busy=false;form.querySelector('fieldset').disabled=false;}}
    }
    dialog.querySelector('form').addEventListener('submit',e=>{e.preventDefault();void save(true);});
    dialog.querySelector('[data-review-revoke]')?.addEventListener('click',()=>void save(false));
   }catch(e){if(v===generation){onSessionError(e);if(v!==generation)return;dialog.querySelector('[role=status]').textContent='No pudimos cargar la revisión. Cierra e intenta nuevamente.';busy=false;}}
  }
  root.addEventListener('click',e=>{const b=e.target.closest('[data-marketing-review]');if(b&&!b.disabled)void open(b);});
  return {setContext,reset};
 }
 window.TurniaMarketingReview={create};
})();
