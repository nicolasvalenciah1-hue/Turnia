'use strict';
(()=>{
 const esc=window.TurniaMenu.escape;
 const money=n=>new Intl.NumberFormat('es-CL',{style:'currency',currency:'CLP'}).format(Number(n)||0);
 function create({root,rpc,onSessionError=()=>{}}){
 let ctx={},version=0,busy=false,allowed=false,staff=[],checked=null,code='',message='';
 function reset(){version++;busy=false;allowed=false;staff=[];checked=null;code='';message='';root.classList.add('hide');root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.mode!==ctx.mode){reset();ctx=next;if(!root.closest('.tab')?.classList.contains('hide'))void open();}else ctx=next;}
 const valid=v=>v===version&&!!ctx.mode&&!!ctx.rid;
 function paint(){
 if(!ctx.mode||(!allowed&&ctx.mode!=='owner')){root.classList.add('hide');root.replaceChildren();return;}
 root.classList.remove('hide');
 root.innerHTML='<h2>'+(ctx.mode==='owner'?'Permisos de canje de cupones':'Canjear cupón')+'</h2><p class="muted">'+(ctx.mode==='owner'?'Autoriza a colaboradores vinculados sin conceder acceso a los datos de clientes.':'Solo validación y registro de canje; no modifica caja ni propinas.')+'</p><p role="status" aria-live="polite">'+esc(message)+'</p>'+
 (ctx.mode==='owner'?'<button type="button" class="secondary" data-staff-action="reload" '+(busy?'disabled':'')+'>Actualizar colaboradores</button>'+(staff.length?'<div>'+staff.map((s,i)=>'<p><strong>'+esc(s.worker_name)+'</strong> · '+(s.allowed?'Autorizado':'Sin permiso')+' <button type="button" class="secondary small" data-staff-action="toggle" data-index="'+i+'" '+(busy?'disabled':'')+'>'+(s.allowed?'Retirar permiso':'Autorizar canje')+'</button></p>').join('')+'</div>':'<p class="muted">Sin colaboradores elegibles.</p>'):
 '<form id="staffCouponValidate"><fieldset '+(busy?'disabled':'')+'><label>Código individual<input name="code" value="'+esc(code)+'" maxlength="80" autocomplete="off" required></label><button type="submit" class="secondary">Validar</button></fieldset></form>'+
 (checked?.status==='valid'?'<div class="notice"><strong>'+esc(checked.title)+' · '+esc(String(checked.discount))+'%</strong><p>'+esc(checked.terms||'')+'</p></div><form id="staffCouponRedeem"><fieldset '+(busy?'disabled':'')+'><label>Subtotal elegible (CLP)<input name="subtotal" type="number" min="1" max="100000000" step="1" required></label><button type="submit">Confirmar canje</button></fieldset></form>':''));
 }
 async function open(){
 if(!ctx.mode||!ctx.rid||busy)return;const v=++version;busy=true;allowed=false;checked=null;code='';message='Consultando…';staff=[];paint();
 try{
 if(ctx.mode==='owner'){const r=await rpc('turnia_coupon_staff_list',{p_restaurant:ctx.rid});if(!valid(v))return;if(!Array.isArray(r))throw Error('invalid');staff=r;allowed=true;}
 else{const r=await rpc('turnia_coupon_staff_allowed',{p_restaurant:ctx.rid});if(!valid(v))return;allowed=r===true;}
 message='';
 }catch(e){if(valid(v)){onSessionError(e);message='No se pudo consultar el permiso.';allowed=false;}}finally{if(valid(v)){busy=false;paint();}}
 }
 async function act(name,args,apply){if(busy||!allowed||!ctx.mode)return;const v=++version;busy=true;message='Procesando…';paint();try{const r=await rpc(name,{p_restaurant:ctx.rid,...args});if(valid(v))apply(r);}catch(e){if(valid(v)){onSessionError(e);message='No fue posible completar la operación. Comprueba el estado antes de repetirla.';checked=null;}}finally{if(valid(v)){busy=false;paint();}}}
 root.addEventListener('click',e=>{const b=e.target.closest('[data-staff-action]');if(!b||busy||ctx.mode!=='owner')return;if(b.dataset.staffAction==='reload'){void open();return;}const s=staff[Number(b.dataset.index)];if(!s)return;if(!window.confirm(s.allowed?'¿Retirar permiso de canje?':'¿Autorizar a este colaborador a registrar canjes?'))return;void act('turnia_coupon_staff_set',{p_user:s.user_id,p_allow:!s.allowed},r=>{if(r===true){s.allowed=!s.allowed;message='Permiso actualizado.';}else message='No se actualizó el permiso.';});});
 root.addEventListener('input',e=>{if(e.target.name==='code'){code=e.target.value;checked=null;root.querySelector('#staffCouponRedeem')?.remove();}});
 root.addEventListener('submit',e=>{const f=e.target;if(!['staffCouponValidate','staffCouponRedeem'].includes(f.id))return;e.preventDefault();if(ctx.mode!=='staff'||!allowed||busy||!f.reportValidity())return;const fd=new FormData(f);
 if(f.id==='staffCouponValidate'){code=String(fd.get('code'));checked=null;void act('turnia_coupon_validate',{p_code:code},r=>{checked=r;message=r?.status==='valid'?'Cupón válido.':({redeemed:'Ya canjeado.',expired:'Vencido.',revoked:'Anulado.'}[r?.status]||'Cupón no disponible.');});}
 else if(checked?.status==='valid'&&window.confirm('¿Registrar este canje único?')){const subtotal=Number(fd.get('subtotal'));void act('turnia_coupon_redeem',{p_code:code,p_subtotal:subtotal},r=>{checked=null;code='';message=r?.status==='redeemed'?'Canje registrado. Descuento: '+money(r.discount_amount):'Cupón no disponible; no se registró otro canje.';});}
 });
 return {setContext,reset,open};
 }
 window.TurniaCouponStaff={create};
})();
