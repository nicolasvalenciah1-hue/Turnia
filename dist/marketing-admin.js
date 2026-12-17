'use strict';
(() => {
 const esc=window.TurniaMenu.escape;
 const labels={all:'Todos',pending:'Pendiente de confirmación',subscribed:'Suscrito',unsubscribed:'Baja'};
 const date=value=>value?new Intl.DateTimeFormat('es-CL',{dateStyle:'medium',timeZone:'America/Santiago'}).format(new Date(value.length===10?value+'T12:00:00Z':value)):'—';
 function quotaAlert(plan){
  if(!plan?.enforced||!plan.rights?.active)return '';
  const rows=[['Contactos',plan.contact_usage,plan.rights.contact_limit],['Intentos promocionales del mes',plan.monthly_attempts,plan.rights.promo_limit]];
  return rows.filter(([,used,limit])=>Number.isInteger(used)&&Number.isInteger(limit)&&limit>0&&used*5>=limit*4)
    .map(([label,used,limit])=>'<p class="notice info" role="status">'+label+' · '+(used>=limit?'Límite alcanzado':'Consumo del '+Math.floor(used*100/limit)+' %')+'. Quedan '+Math.max(0,limit-used)+' cupos.</p>').join('');
 }
 function create({root,rpc,onSessionError=()=>{}}){
  let ctx={allowed:false},version=0,data=null,search='',filter='all',page=0,busy=false,notice='',error=false;
  function reset(){version++;data=null;search='';filter='all';page=0;busy=false;notice='';error=false;root.replaceChildren();}
  function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.classList.contains('hide'))void open();}else ctx=next;}
  const valid=v=>version===v&&ctx.allowed;
  function paint(){
   if(!ctx.allowed){root.replaceChildren();return;}
   const counts=data?.counts||{},settings=data?.settings;
   root.innerHTML='<div class="page-heading"><div><p class="eyebrow">FIDELIZACIÓN Y MARKETING</p><h1>Marketing</h1><p class="muted">Conoce a tus clientes y configura los beneficios de '+esc(ctx.name||'tu restaurante')+'.</p></div></div>'+
   '<p id="marketingAdminStatus" class="notice '+(error?'error':'')+'" role="status" aria-live="polite">'+esc(notice)+'</p>'+
   (!data?'<div class="panel"><button type="button" data-marketing-action="reload" '+(busy?'disabled':'')+'>Actualizar</button></div>':
   '<div class="grid two">'+[['Clientes registrados','total'],['Suscripciones confirmadas','subscribed'],['Pendientes de confirmación','pending'],['Cumpleaños próximos 30 días','birthdays']].map(([label,key])=>'<div class="panel"><p class="muted">'+label+'</p><h2>'+esc(String(counts[key]??0))+'</h2></div>').join('')+'</div>'+
   '<div class="panel"><h2>Plan y consumo de Marketing</h2>'+(data.plan?.rights?'<p><strong>'+esc(data.plan.rights.label)+'</strong> · '+(data.plan.rights.active?'Vigente':'No vigente')+' · hasta '+esc(date(data.plan.rights.valid_until))+'</p><p>Registros con capacidad reservada: '+esc(String(data.plan.contact_usage))+' / '+esc(String(data.plan.rights.contact_limit))+'</p><p>Intentos promocionales este mes: '+esc(String(data.plan.monthly_attempts))+' / '+esc(String(data.plan.rights.promo_limit))+'</p>':'<p class="muted">Sin plan comercial asignado o información no disponible.</p>')+'<p class="muted">'+(data.plan?.enforced?'Control de límites habilitado.':'Control de límites en preparación.')+' Cobros desactivados.</p>'+quotaAlert(data.plan)+'</div>'+
   '<div class="panel"><h2>Confirmaciones por correo</h2><p class="muted">Aceptado por el proveedor no significa entregado al buzón.</p><div class="grid two">'+[['En cola','queued'],['En proceso','processing'],['Aceptados por proveedor','accepted'],['Fallidos','failed'],['Resultado incierto','uncertain'],['Omitidos','skipped']].map(([label,key])=>'<div><p class="muted">'+label+'</p><strong>'+esc(String(data.confirmation_delivery?.[key]||0))+'</strong></div>').join('')+'</div></div>'+
   '<div class="panel"><h2>Beneficios de cumpleaños</h2><p class="muted">'+(settings.enabled?'Registro habilitado.':'Registro desactivado: pendiente de configurar confirmaciones y privacidad.')+'</p><form id="marketingSettings"><fieldset '+(busy?'disabled':'')+'><div class="grid two"><label>Descuento (%)<input name="discount" type="number" min="1" max="100" step="1" required value="'+esc(String(settings.birthday_discount_percent))+'"></label><label>Anticipación (días)<input name="lead" type="number" min="0" max="30" step="1" required value="'+esc(String(settings.birthday_lead_days))+'"></label></div><p class="muted">Guardar estos valores no genera cupones ni envía mensajes.</p><button type="submit">Guardar beneficios</button> '+(settings.enabled?'<button class="danger" type="button" data-marketing-action="pause">Pausar registro</button>':'')+'</fieldset></form></div>'+
   '<div class="panel"><h2>Próximos cumpleaños</h2>'+(data.birthdays.length?'<ul>'+data.birthdays.map(b=>'<li>'+esc(b.name)+' · '+esc(date(b.next_birthday))+'</li>').join('')+'</ul>':'<p class="muted">No hay cumpleaños de suscriptores confirmados en los próximos 30 días.</p>')+'</div>'+
   '<div class="panel"><h2>Clientes</h2><form id="marketingSearch"><fieldset '+(busy?'disabled':'')+'><div class="grid two"><label>Buscar nombre o correo<input name="search" maxlength="100" value="'+esc(search)+'"></label><label>Estado<select name="status">'+Object.entries(labels).map(([key,label])=>'<option value="'+key+'" '+(filter===key?'selected':'')+'>'+label+'</option>').join('')+'</select></label></div><button type="submit" class="secondary">Buscar</button> <button type="button" class="ghost" data-marketing-action="reload">Actualizar</button></fieldset></form>'+
   '<p class="muted">'+esc(String(data.total_filtered))+' resultados · '+esc(String(counts.unsubscribed||0))+' bajas en total</p>'+
   '<div style="overflow-x:auto"><table><thead><tr><th>Nombre</th><th>Correo</th><th>Estado</th><th>Cumpleaños</th></tr></thead><tbody>'+data.contacts.map(c=>'<tr><td>'+esc(c.name)+'</td><td>'+esc(c.email)+'</td><td>'+esc(labels[c.status]||'Desconocido')+'</td><td>'+esc(c.birthday_day?c.birthday_day+'/'+c.birthday_month:'—')+'</td></tr>').join('')+'</tbody></table></div>'+
   (data.contacts.length?'':'<p class="muted">No hay clientes para estos filtros.</p>')+
   '<div class="spaced"><button type="button" class="secondary" data-marketing-action="prev" '+(busy||page===0?'disabled':'')+'>Anterior</button> <span>Página '+(page+1)+'</span> <button type="button" class="secondary" data-marketing-action="next" '+(busy||(page+1)*50>=data.total_filtered?'disabled':'')+'>Siguiente</button></div></div>');
  }
  async function open(force=false){
   if(!ctx.allowed||!ctx.rid||busy||(!force&&data))return;
   const v=++version;busy=true;data=null;notice='Cargando clientes…';error=false;paint();
   try{const r=await rpc('turnia_marketing_admin',{p_restaurant:ctx.rid,p_search:search,p_status:filter,p_page:page});if(!valid(v))return;if(!r?.settings||!Array.isArray(r.contacts)||!Array.isArray(r.birthdays))throw Error('invalid');const plan=await rpc('turnia_plan_status',{p_restaurant:ctx.rid}).catch(()=>null);if(!valid(v))return;data={...r,plan:plan&&typeof plan.enforced==='boolean'?plan:null};notice='';}
   catch(e){if(valid(v)){onSessionError(e);notice='No pudimos cargar Marketing. Comprueba tu conexión o vuelve a intentarlo.';error=true;}}
   finally{if(valid(v)){busy=false;paint();}}
  }
  async function save(form,pause=false){
   if(!ctx.allowed||busy||!data)return;
   const fd=new FormData(form),discount=Number(fd.get('discount')),lead=Number(fd.get('lead'));
   if(!form.reportValidity()||!Number.isInteger(discount)||discount<1||discount>100||!Number.isInteger(lead)||lead<0||lead>30)return;
   if(pause&&!window.confirm('¿Pausar el registro de clientes?'))return;
   const v=++version;busy=true;notice='Guardando…';error=false;paint();
   try{await rpc('turnia_marketing_save',{p_restaurant:ctx.rid,p_discount:discount,p_lead:lead,p_pause:pause});if(!valid(v))return;busy=false;await open(true);if(ctx.allowed&&version===v+1&&!error){notice='Configuración guardada.';paint();}}
   catch(e){if(valid(v)){onSessionError(e);busy=false;notice='No pudimos guardar los beneficios.';error=true;paint();}}
  }
  root.addEventListener('submit',e=>{if(!['marketingSearch','marketingSettings'].includes(e.target.id))return;e.preventDefault();if(busy||!ctx.allowed)return;if(e.target.id==='marketingSettings'){void save(e.target);return;}const fd=new FormData(e.target);search=String(fd.get('search')||'').trim();filter=String(fd.get('status')||'all');page=0;void open(true);});
  root.addEventListener('click',e=>{const b=e.target.closest('[data-marketing-action]');if(!b||b.disabled||busy||!ctx.allowed)return;const action=b.dataset.marketingAction;if(action==='pause'){void save(root.querySelector('#marketingSettings'),true);return;}if(action==='prev')page=Math.max(0,page-1);if(action==='next')page++;void open(true);});
  return {setContext,reset,open};
 }
 window.TurniaMarketingAdmin={create};
})();
