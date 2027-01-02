'use strict';
(()=>{
 const $=id=>document.getElementById(id),code=new URL(location.href).searchParams.get('c');
 const L=window.TurniaLang;
 const tr=k=>L?.text(k)??k;
 const bind=L?.bind??((el,val,attr='textContent')=>{el[attr]=typeof val==='function'?val():val;});
 const link=url=>L?.link(url)??url;
 const demo=new URL(location.href).searchParams.get('demo')==='1';
 const validCode=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(code||'');
 const liveUrl='reservar.html?c='+encodeURIComponent(code);
 const receiptCode=new URL(location.href).hash.slice(1);
 const search=$('bookingGuestSearch'),request=$('bookingGuestRequest'),notice=$('bookingGuestNotice'),content=$('bookingGuestContent');
 const endpoint='https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/turnia-booking-guest';
 const key='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
 const resend=$('bookingGuestResend');let resendToken='',resendWidget,lastRequest=null,unresolved=null;
 let cfg,searchToken='',requestToken='',searchWidget,requestWidget,requestId,party=0,busy=false;
 const say=(t,reveal=true)=>{bind(notice,t);if(reveal)notice.focus();};
 const api=async(action,args={})=>{const r=await fetch(endpoint,{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({action,code,...args}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(15000)});if(!r.ok)throw Error(String(r.status));return r.json();};
 let selectedDate='',duration=null,slots=[],choices={},table=null;
 const isWeb=()=>cfg?.mode==='web';
 const byTime=()=>choices[request.elements.start.value]||[];
 const symbols=window.TurniaPlanSymbols;
 const tableName=t=>/^\d+$/.test(t.name)?tr('Mesa ')+t.name:t.name;
 function showDetails(chosen){
  $('tablePicker').hidden=chosen;
  $('chosenTable').hidden=!chosen;
  $('guestDetails').hidden=!chosen;
  $('guestHeading').hidden=!chosen;
  bind($('bookingFloorTitle'),chosen?'Mesa elegida':'Elige tu mesa');
 }
 $('changeTable').onclick=()=>{
  if(busy)return;
  clearPrivacy();drawFloor();review();$('suggestTable').focus();
 };
 function drawFloor(){
  if(!isWeb())return;
  const target=$('bookingMaps');target.replaceChildren();table=null;
  const ids=byTime(),available=[];
  showDetails(false);
  for(const room of cfg.rooms){
   const {cols,rows,marks}=room.plan;
   if(!Number.isInteger(cols)||!Number.isInteger(rows)||cols<3||cols>12||rows<3||rows*cols>144)continue;
   const title=document.createElement('h3');bind(title,()=>tr(room.name));target.append(title);
   const grid=document.createElement('div');grid.className='guest-plan';grid.style.setProperty('--cols',cols);
   const lookup=new Map(room.tables.map(t=>[t.slot,t]));
   for(let pos=1;pos<=rows*cols;pos++){
    const t=lookup.get(pos),mark=marks[pos];
    if(!t&&!mark)continue;
    const tile=document.createElement(t?'button':'span');
    tile.style.gridRow=1+Math.floor((pos-1)/cols);tile.style.gridColumn=1+(pos-1)%cols;
    if(t){
     tile.type='button';tile.className='guest-table'+(t.shape==='round'?' guest-round':'');
     tile.disabled=!ids.includes(t.id);tile.dataset.unavailable=tile.disabled?'yes':'no';tile.setAttribute('aria-pressed','false');
     bind(tile,()=>t.name+', '+t.capacity+tr(' plazas')+(tile.dataset.unavailable==='yes'?tr(', no disponible'):''),'ariaLabel');
     tile.textContent=t.name.replace(/^Prueba /,'');tile.title=tableName(t)+' · '+t.capacity+tr(' plazas');
     if(!tile.disabled)available.push({tile,t});
     const seats=document.createElement('small');bind(seats,()=>t.capacity+tr(' pers.'));tile.append(seats);
     tile.onclick=()=>{
      if(busy||!byTime().includes(t.id))return;
      for(const other of target.querySelectorAll('button'))other.setAttribute('aria-pressed',String(other===tile));
      table=t;bind($('bookingTableChoice'),()=>tableName(t)+' · '+tr(room.name)+' · '+t.capacity+tr(' plazas'));
      showDetails(true);review();
      $('chosenTable').focus({preventScroll:true});
      $('bookingFloorTitle').scrollIntoView?.({block:'start'});
     };
    }else{
     if(!symbols?.known(mark))continue;
     const label=symbols.marks[mark][0];
     tile.className='guest-mark tp-'+mark;bind(tile,label,'title');
     tile.setAttribute('role','img');bind(tile,label,'ariaLabel');
     tile.innerHTML=symbols.icon(mark);
    }
    grid.append(tile);
   }
   target.append(grid);
   const key=symbols?.legend(Object.values(marks));
   if(key){
    const legend=document.createElement('div');legend.className='guest-symbol-key';
    bind(legend,'Elementos del salón','ariaLabel');legend.innerHTML=key;for(const item of legend.querySelectorAll('.plan-key-item'))bind(item.lastChild,item.lastChild.nodeValue,'nodeValue');target.append(legend);
   }
  }
  available.sort((a,b)=>a.t.capacity-b.t.capacity||a.t.name.localeCompare(b.t.name,'es',{numeric:true}));
  $('suggestTable').hidden=!available.length;
  $('suggestTable').onclick=()=>available[0]?.tile.click();
  bind($('bookingFloorInfo'),available.length?'O toca el número de una mesa en el plano.':'No hay mesas para este horario. Elige otro.');
  $('bookingFloor').hidden=false;
 }
 async function receipt(id){
  content.hidden=true;request.hidden=true;searchWidget?.remove();requestWidget?.remove();
  $('bookingIntro').hidden=true;$('bookingReceipt').hidden=false;
  $('bookingAgain').href=link(liveUrl);
  const states={pending:'Solicitud pendiente de confirmación',confirmed:'Mesa confirmada',declined:'Solicitud rechazada',cancelled:'Reserva cancelada',expired:'Solicitud vencida',seated:'Mesa ocupada',completed:'Reserva finalizada',no_show:'Inasistencia registrada'};
  const check=$('bookingCheck');check.disabled=true;
  $('bookingCopy').onclick=async()=>{try{await navigator.clipboard.writeText(location.href);say('Enlace copiado.');}catch{say('Copia el enlace desde la barra de direcciones del navegador.');}};
  check.onclick=()=>void receipt(id);
  try{const r=await api('web_status',{request_id:id});if(!states[r?.status])throw Error('status');
   $('bookingName').textContent=r.name;bind($('bookingState'),states[r.status]);
   bind($('bookingReceiptDetails'),()=>r.start.slice(0,10).split('-').reverse().join('/')+' · '+r.start.slice(11)+' · '+r.guests+(r.guests===1?tr(' persona'):tr(' personas'))+' · '+r.table);
   say(r.status==='pending'?'El restaurante recibió tu solicitud. Vuelve a consultar aquí antes de asistir.':'Estado actualizado.',false);
  }catch{say('No se pudo consultar el estado. Revisa el enlace o vuelve a intentarlo.');}finally{check.disabled=false;}
 }
 function review(){
  const chosen=request.elements.start.value;
  bind($('bookingReview'),()=>slots.includes(chosen)?
   tr('Solicitud para ')+party+(party===1?tr(' persona'):tr(' personas'))+' · '+selectedDate.split('-').reverse().join('/')+tr(' a las ')+chosen.slice(11)+
   (duration?' · '+duration+' min':'')+(table?' · '+tableName(table):'')+(demo?tr(' · Ejemplo sin reserva.'):tr('. Falta la confirmación del restaurante.')):'');
 }
 request.elements.start.onchange=()=>{clearPrivacy();drawFloor();review();};
 function clearPrivacy(){if(!demo)request.elements.privacy.checked=false;}
 window.addEventListener('pagehide',clearPrivacy);
 window.addEventListener('pageshow',e=>{
  if(!e.persisted)return;
  clearPrivacy();
  if(!content.hidden){searchWidget?.reset();if(!request.hidden)requestWidget?.reset();}
  if(!resend.hidden)resendWidget?.reset();
 });
 function resetRequest(){clearPrivacy();table=null;choices={};$('bookingMaps').replaceChildren();$('bookingFloor').hidden=true;slots=[];selectedDate='';bind($('bookingReview'),'');request.hidden=true;requestToken='';requestId=null;request.elements.start.replaceChildren();requestWidget?.remove();requestWidget=undefined;}
 function toggle(v){busy=v;for(const form of [search,request])for(const el of form.querySelectorAll('input,select,button'))el.disabled=v||(el.classList.contains('guest-table')&&el.dataset.unavailable==='yes');}
 async function init(){
 try{if(!validCode)throw Error('invalid');
 if(!demo&&receiptCode){if(!/^[0-9a-f-]{36}$/i.test(receiptCode))throw Error('invalid');await receipt(receiptCode);return;}
 if(demo){
  // Explicit, local-only example. Never use live availability, credentials or guest data.
  cfg={duration_minutes:90,advance_days:30};
  $('bookingDemo').hidden=false;$('bookingLiveLink').href=link(liveUrl);
  bind($('bookingName'),'Prueba de reserva');$('bookingIntro').hidden=true;
  bind(document.querySelector('title'),'Simulación de reserva · Turnia');
  $('bookingPersonal').remove();$('suggestTable').remove();$('changeTable').remove();
  bind(request.querySelector('button[type=submit]'),'Simular solicitud');
 }else{
 try{cfg=await api('config');}catch(e){if(!['503','404'].includes(e.message))throw e;cfg=await api('web_config');if(!isWeb()||!Array.isArray(cfg.rooms)||!cfg.rooms.length)throw Error('invalid');}
 if(isWeb()){
  search.classList.add('guest-first');
  const heading=document.createElement('h2');bind(heading,'Fecha y personas');search.prepend(heading);
  request.classList.add('guest-steps');
  if(cfg.contact_fields===true){
   $('bookingPhoneLabel').hidden=false;request.elements.phone.disabled=false;
   $('emailOptional').hidden=false;request.elements.email.required=false;request.elements.email.maxLength=160;
  }else $('bookingEmailLabel').remove();
  bind($('bookingIntro'),'Selecciona una mesa y guarda el enlace para comprobar la confirmación. No se enviará un correo.');
  bind($('bookingMenuAnchor'),'Volver a la carta');
 }
 const n=cfg.notice;
 if(n?.purpose!=='booking'||n.code!==code.toLowerCase()||n.restaurant!==cfg.name||n.url!==cfg.privacy_url||
    typeof n.version!=='string'||!n.version.trim()||typeof n.text!=='string'||!n.text.trim())throw Error('notice');
 if(L)L.consent($('bookingConsentText'),n);else $('bookingConsentText').textContent=n.text;
 const privacy=new URL(cfg.privacy_url);if(privacy.protocol!=='https:'||privacy.username||privacy.password)throw Error('privacy');
 $('bookingName').textContent=cfg.name;$('bookingPrivacy').href=privacy.href;
 if(typeof cfg.menu_code==='string'&&/^[0-9a-f-]{36}$/i.test(cfg.menu_code)){$('bookingMenuAnchor').href=link('carta.html?c='+encodeURIComponent(cfg.menu_code));$('bookingMenuLink').hidden=false;}
 }
 const parts=new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date());
 const date=['year','month','day'].map(type=>parts.find(p=>p.type===type).value).join('-');
 search.elements.date.min=date;search.elements.date.value=date;
 const end=new Date(date+'T12:00:00Z');end.setUTCDate(end.getUTCDate()+cfg.advance_days);search.elements.date.max=end.toISOString().slice(0,10);
 if(!demo)searchWidget=window.TurniaVerification.create('bookingSearchCaptcha',cfg.captcha_site_key,'booking_slots',t=>searchToken=t);
 content.hidden=false;say('Selecciona la fecha y el número de personas.',false);
 }catch{content.hidden=true;
 if(validCode&&!demo){
  $('bookingRetry').href=link(liveUrl);$('bookingDemoLink').href=link(liveUrl+'&demo=1');$('bookingUnavailable').hidden=false;
 }
 say(demo?'No se pudo iniciar la simulación.':'Las solicitudes de reserva no están disponibles. Contacta directamente al restaurante.');}
 }
 search.addEventListener('input',e=>{
  if(busy||!['date','guests'].includes(e.target.name))return;
  resetRequest();say('Busca horarios para la fecha y el número de personas seleccionados.',false);
 });
 search.addEventListener('submit',async e=>{e.preventDefault();if(busy||!search.reportValidity()||(!demo&&!searchToken)){say('Completa la verificación de seguridad.');return;}resetRequest();toggle(true);say('Buscando horarios…',false);
 try{selectedDate=search.elements.date.value;party=Number(search.elements.guests.value);const r=demo?{slots:['13:00','19:00','20:30'].map(t=>selectedDate+'T'+t)}:await api(isWeb()?'web_slots':'slots',{date:selectedDate,guests:party,captcha:searchToken});
 if(!Array.isArray(r.slots))throw Error('slots');
 slots=[...new Set(r.slots.filter(s=>typeof s==='string'&&s.slice(0,10)===selectedDate&&/^T(?:[01]\d|2[0-3]):[0-5]\d$/.test(s.slice(10))))].sort();
 if(r.slots.length&&!slots.length)throw Error('slots');
 if(isWeb())choices=r.choices||{};
 duration=r.duration_minutes??cfg.duration_minutes;
 if(!Number.isInteger(duration)||duration<=0)duration=null;
 if(!slots.length){say('No encontramos horarios para esa fecha. Prueba otro día.');return;}
 for(const s of slots){const o=document.createElement('option');o.value=s;o.textContent=s.slice(11);request.elements.start.append(o);}
 request.hidden=false;drawFloor();review();if(!demo)requestId=crypto.randomUUID();
 if(!demo&&requestWidget===undefined)requestWidget=window.TurniaVerification.create('bookingRequestCaptcha',cfg.captcha_site_key,'booking_request',t=>requestToken=t);
 const selected=$('bookingSelection');
 const selectedDay=selectedDate;const dateLabel=()=>new Intl.DateTimeFormat(L?.localeName()||'es-CL',{timeZone:'UTC',day:'numeric',month:'long',year:'numeric'}).format(new Date(selectedDay+'T12:00:00Z'));
 bind(selected,()=>dateLabel()+' · '+party+(party===1?tr(' persona'):tr(' personas'))+tr('. Elige un horario. La mesa aún no está confirmada.'));
 say(demo?'Elige un horario de ejemplo.':'Elige un horario y completa tu solicitud.',false);selected.focus();
 }catch{request.hidden=true;requestId=null;say('No pudimos consultar los horarios. Intenta nuevamente.');}finally{searchToken='';searchWidget?.reset();toggle(false);}});
 request.addEventListener('submit',async e=>{e.preventDefault();if(isWeb()&&!table){$('suggestTable').focus();return;}if(busy||!request.reportValidity()||(!demo&&(!requestId||!requestToken))){say('Completa los datos y la verificación de seguridad.');return;}toggle(true);
 if(selectedDate!==search.elements.date.value||party!==Number(search.elements.guests.value)||!slots.includes(request.elements.start.value)){
  toggle(false);resetRequest();say('Vuelve a buscar horarios para comprobar tu selección.');return;
 }
 if(demo){
  const label=$('bookingReview').textContent;
  resetRequest();toggle(false);
  say(()=>tr('Simulación terminada. ')+label+tr(' No se envió ninguna solicitud. Puedes probar otra fecha.'));
  return;
 }
  if(isWeb()&&(!table||!byTime().includes(table.id))){toggle(false);say('Selecciona una mesa disponible en el plano.');return;}
 const details={guests:party,start:request.elements.start.value,name:request.elements.name.value.trim()};
 if(isWeb()){
  details.table=table.id;
  if(cfg.contact_fields===true){
   const phone=request.elements.phone.value.trim(),email=request.elements.email.value.trim();
   if(phone&&(!/^\+?[0-9 ()-]{7,32}$/.test(phone)||!/^\d{7,15}$/.test(phone.replace(/\D/g,'')))){
    toggle(false);say('Revisa el teléfono: debe tener entre 7 y 15 dígitos.');return;
   }
   if(email&&(email.length>160||!/^[-A-Za-z0-9._+%]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$/.test(email))){
    toggle(false);say('Revisa el correo electrónico.');return;
   }
   if(phone)details.phone=phone;
   if(email)details.contact_email=email;
  }
 }else details.email=request.elements.email.value.trim();
 if(!details.name){toggle(false);say('Ingresa tu nombre para enviar la solicitud.');return;}
 // Keep only the latest ambiguous attempt in memory. Never persist contact details.
 const signature=JSON.stringify(isWeb()?details:{...details,email:details.email.toLowerCase()});
 if(unresolved?.signature===signature)requestId=unresolved.id;
 else if(unresolved?.id===requestId){
  toggle(false);
  say('Cambiaste los datos después del envío. Revisa tu correo y vuelve a buscar horarios antes de hacer otra solicitud.');
  return;
 }
 try{
 const r=await api(isWeb()?'web_request':'request',{request_id:requestId,...details,privacy_ack:request.elements.privacy.checked,notice:cfg.notice,captcha:requestToken});
 if(r.received!==true||r.confirmed!==false)throw Error('invalid');
 if(isWeb()){
  unresolved=null;const id=requestId;request.reset();search.reset();
  history.replaceState(null,'',link(liveUrl+'#'+id));await receipt(id);return;
 }
 unresolved=null;lastRequest={request_id:requestId,email:details.email};request.reset();search.reset();content.hidden=true;request.hidden=true;requestWidget?.remove();searchWidget?.remove();resend.hidden=false;
 try{resendWidget=window.TurniaVerification.create('bookingResendCaptcha',cfg.captcha_site_key,'booking_resend',t=>resendToken=t);}catch{resend.hidden=true;}
 say(()=>tr('Solicitud recibida para ')+party+(party===1?tr(' persona'):tr(' personas'))+tr(' el ')+selectedDate.split('-').reverse().join('/')+tr(' a las ')+details.start.slice(11)+tr('. Revisa tu correo y verifica la solicitud. Después, espera la confirmación del restaurante antes de asistir.'));}
 catch(error){
  if(error.message==='412'){
   unresolved=null;resetRequest();request.reset();content.hidden=true;
   say('El aviso de privacidad cambió. Recarga la página para leerlo antes de enviar una nueva solicitud.');
   return;
  }
  if(error.message==='400'){say('La verificación no se pudo validar. Vuelve a verificar y reintenta.');return;}
  if(error.message==='409'){
   unresolved=null;resetRequest();
   say(isWeb()?'La mesa ya no está disponible o cambió la configuración. Vuelve a buscar horarios.':'No se pudo registrar la solicitud. Revisa tu correo si ya la enviaste y vuelve a buscar horarios. La reserva sigue sin confirmar.');
   return;
  }
  unresolved={id:requestId,signature};
  say(isWeb()?'No se pudo comprobar la recepción. Reintenta con los mismos datos.':'No pudimos comprobar si llegó la solicitud. Revisa tu correo o reintenta con los mismos datos. La reserva sigue sin confirmar.');
 }finally{toggle(false);if(!request.hidden){requestToken='';requestWidget?.reset();}}});
 resend.addEventListener('submit',async e=>{e.preventDefault();if(busy||!lastRequest||!resendToken){say('Completa la verificación de seguridad.');return;}
 busy=true;const b=resend.querySelector('button[type=submit]');b.disabled=true;try{await api('resend',{...lastRequest,captcha:resendToken});say('Si tu solicitud sigue vigente y cumple el plazo de reenvío, recibirás otro correo. Revisa también spam.');}catch{say('No se pudo procesar el reenvío. Intenta nuevamente.');}finally{resendToken='';resendWidget?.reset();busy=false;b.disabled=false;}});
 void init();
})();
