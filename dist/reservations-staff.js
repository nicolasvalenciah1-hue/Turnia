'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 function create({root,rpc,onAccess=()=>{},onSessionError=()=>{}}){
 let ctx={},version=0,busy=false,staff=[],notice='';
 const valid=v=>v===version&&!!ctx.rid&&!!ctx.mode;
 function reset(){version++;ctx={};busy=false;staff=[];notice='';root.replaceChildren();root.classList.add('hide');}
 function setContext(next){
  if(next.rid===ctx.rid&&next.userId===ctx.userId&&next.mode===ctx.mode)return;
  reset();ctx=next;onAccess(false,ctx);
  if(ctx.mode==='staff'||ctx.mode==='owner'&&!root.closest('.tab')?.classList.contains('hide'))void open();
 }
 function paint(){
  root.classList.toggle('hide',!ctx.mode);
  if(!ctx.mode){root.replaceChildren();return;}
  root.innerHTML='<h2>Permisos de recepción</h2><p>Recepción puede gestionar reservas, solicitudes web y espera, y consultar sus contactos. No concede permisos de carta, Marketing, propinas ni configuración de sala.</p><p role="status" aria-live="polite">'+esc(notice)+'</p><button type="button" class="secondary" data-reception="reload" '+(busy?'disabled':'')+'>Actualizar permiso'+(ctx.mode==='owner'?'s':'')+'</button>'+
   (ctx.mode==='owner'?staff.map((s,i)=>'<p><strong>'+esc(s.worker_name)+'</strong> · '+(s.allowed?'Autorizado':'Sin permiso')+' <button type="button" class="secondary small" data-reception="toggle" data-index="'+i+'" '+(busy?'disabled':'')+'>'+(s.allowed?'Retirar recepción':'Autorizar recepción')+'</button></p>').join(''):'');
 }
 async function open(){
  if(!ctx.mode||!ctx.rid||busy)return;const v=++version;busy=true;staff=[];notice='Consultando…';paint();
  try{
   const result=await rpc(ctx.mode==='owner'?'turnia_booking_staff_list':'turnia_booking_staff_allowed',{p_restaurant:ctx.rid});
   if(!valid(v))return;
   if(ctx.mode==='owner'){if(!Array.isArray(result))throw Error('invalid');staff=result;notice=staff.length?'Solo el propietario puede conceder o retirar este permiso.':'Sin colaboradores elegibles. Vincula un trabajador activo a una cuenta confirmada de consulta.';}
   else{onAccess(result===true,ctx);notice=result===true?'Recepción autorizada. Abre Reservas desde el menú.':'No tienes permiso de recepción. Solicítalo al propietario.';}
  }catch(e){if(valid(v)){onSessionError(e);onAccess(false,ctx);notice='No pudimos verificar el permiso. Actualiza para volver a comprobarlo.';}}
  finally{if(valid(v)){busy=false;paint();}}
 }
 root.addEventListener('click',e=>{
  const b=e.target.closest('[data-reception]');if(!b||busy||!ctx.mode)return;
  if(b.dataset.reception==='reload'){void open();return;}
  const person=staff[Number(b.dataset.index)];if(ctx.mode!=='owner'||!person)return;
  if(!window.confirm(person.allowed?'¿Retirar el permiso de recepción?':'¿Autorizar recepción, incluida la consulta de contactos de reservas?'))return;
  void(async()=>{const v=++version;busy=true;notice='Guardando…';paint();
   try{const result=await rpc('turnia_booking_staff_set',{p_restaurant:ctx.rid,p_user:person.user_id,p_allow:!person.allowed});if(!valid(v))return;if(result!==true)throw Error('invalid');person.allowed=!person.allowed;notice='Permiso actualizado.';}
   catch(e){if(valid(v)){onSessionError(e);staff=[];notice='No pudimos confirmar el cambio. Actualiza antes de repetirlo.';}}
   finally{if(valid(v)){busy=false;paint();}}
  })();
 });
 return {setContext,open,reset};
 }
 window.TurniaBookingStaff={create};
})();
