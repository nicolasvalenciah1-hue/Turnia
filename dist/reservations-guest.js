'use strict';
(()=>{
 const $=id=>document.getElementById(id),code=new URL(location.href).searchParams.get('c');
 const demo=new URL(location.href).searchParams.get('demo')==='1';
 const validCode=/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(code||'');
 const liveUrl='reservar.html?c='+encodeURIComponent(code);
 const search=$('bookingGuestSearch'),request=$('bookingGuestRequest'),notice=$('bookingGuestNotice'),content=$('bookingGuestContent');
 const endpoint='https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/turnia-booking-guest';
 const key='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
 const resend=$('bookingGuestResend');let resendToken='',resendWidget,lastRequest=null,unresolved=null;
 let cfg,searchToken='',requestToken='',searchWidget,requestWidget,requestId,party=0,busy=false;
 const say=(t,reveal=true)=>{notice.textContent=t;if(reveal)notice.focus();};
 const api=async(action,args={})=>{const r=await fetch(endpoint,{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({action,code,...args}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(15000)});if(!r.ok)throw Error(String(r.status));return r.json();};
 let selectedDate='',duration=null,slots=[];
 function review(){
  const chosen=request.elements.start.value;
  $('bookingReview').textContent=slots.includes(chosen)?
   'Solicitud para '+party+(party===1?' persona':' personas')+' · '+selectedDate.split('-').reverse().join('/')+' a las '+chosen.slice(11)+
   (duration?' · '+duration+' min':'')+(demo?' · Ejemplo sin reserva.':'. Falta la confirmación del restaurante.'):'';
 }
 request.elements.start.onchange=review;
 function clearPrivacy(){if(!demo)request.elements.privacy.checked=false;}
 window.addEventListener('pagehide',clearPrivacy);
 window.addEventListener('pageshow',e=>{
  if(!e.persisted)return;
  clearPrivacy();
  if(!content.hidden){searchWidget?.reset();if(!request.hidden)requestWidget?.reset();}
  if(!resend.hidden)resendWidget?.reset();
 });
 function resetRequest(){clearPrivacy();slots=[];selectedDate='';$('bookingReview').textContent='';request.hidden=true;requestToken='';requestId=null;request.elements.start.replaceChildren();requestWidget?.remove();requestWidget=undefined;}
 function toggle(v){busy=v;for(const form of [search,request])for(const el of form.querySelectorAll('input,select,button'))el.disabled=v;}
 async function init(){
 try{if(!validCode)throw Error('invalid');
 if(demo){
  // Explicit, local-only example. Never use live availability, credentials or guest data.
  cfg={duration_minutes:90,advance_days:30};
  $('bookingDemo').hidden=false;$('bookingLiveLink').href=liveUrl;
  $('bookingName').textContent='Prueba de reserva';$('bookingIntro').hidden=true;
  document.title='Simulación de reserva · Turnia';
  $('bookingPersonal').remove();
  request.querySelector('button[type=submit]').textContent='Simular solicitud';
 }else{
 cfg=await api('config');
 const n=cfg.notice;
 if(n?.purpose!=='booking'||n.code!==code.toLowerCase()||n.restaurant!==cfg.name||n.url!==cfg.privacy_url||
    typeof n.version!=='string'||!n.version.trim()||typeof n.text!=='string'||!n.text.trim())throw Error('notice');
 $('bookingConsentText').textContent=n.text;
 const privacy=new URL(cfg.privacy_url);if(privacy.protocol!=='https:'||privacy.username||privacy.password)throw Error('privacy');
 $('bookingName').textContent=cfg.name;$('bookingPrivacy').href=privacy.href;
 if(typeof cfg.menu_code==='string'&&/^[0-9a-f-]{36}$/i.test(cfg.menu_code)){$('bookingMenuAnchor').href='carta.html?c='+encodeURIComponent(cfg.menu_code);$('bookingMenuLink').hidden=false;}
 }
 const parts=new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date());
 const date=['year','month','day'].map(type=>parts.find(p=>p.type===type).value).join('-');
 search.elements.date.min=date;search.elements.date.value=date;
 const end=new Date(date+'T12:00:00Z');end.setUTCDate(end.getUTCDate()+cfg.advance_days);search.elements.date.max=end.toISOString().slice(0,10);
 if(!demo)searchWidget=window.TurniaVerification.create('bookingSearchCaptcha',cfg.captcha_site_key,'booking_slots',t=>searchToken=t);
 content.hidden=false;say('Selecciona la fecha y el número de personas.',false);
 }catch{content.hidden=true;
 if(validCode&&!demo){
  $('bookingRetry').href=liveUrl;$('bookingDemoLink').href=liveUrl+'&demo=1';$('bookingUnavailable').hidden=false;
 }
 say(demo?'No se pudo iniciar la simulación.':'Las solicitudes de reserva no están disponibles. Contacta directamente al restaurante.');}
 }
 search.addEventListener('input',e=>{
  if(busy||!['date','guests'].includes(e.target.name))return;
  resetRequest();say('Busca horarios para la fecha y el número de personas seleccionados.',false);
 });
 search.addEventListener('submit',async e=>{e.preventDefault();if(busy||!search.reportValidity()||(!demo&&!searchToken)){say('Completa la verificación de seguridad.');return;}resetRequest();toggle(true);say('Buscando horarios…',false);
 try{selectedDate=search.elements.date.value;party=Number(search.elements.guests.value);const r=demo?{slots:['13:00','19:00','20:30'].map(t=>selectedDate+'T'+t)}:await api('slots',{date:selectedDate,guests:party,captcha:searchToken});
 if(!Array.isArray(r.slots))throw Error('slots');
 slots=[...new Set(r.slots.filter(s=>typeof s==='string'&&s.slice(0,10)===selectedDate&&/^T(?:[01]\d|2[0-3]):[0-5]\d$/.test(s.slice(10))))].sort();
 if(r.slots.length&&!slots.length)throw Error('slots');
 duration=r.duration_minutes??cfg.duration_minutes;
 if(!Number.isInteger(duration)||duration<=0)duration=null;
 if(!slots.length){say('No encontramos horarios para esa fecha. Prueba otro día.');return;}
 for(const s of slots){const o=document.createElement('option');o.value=s;o.textContent=s.slice(11);request.elements.start.append(o);}
 request.hidden=false;review();if(!demo)requestId=crypto.randomUUID();
 if(!demo&&requestWidget===undefined)requestWidget=window.TurniaVerification.create('bookingRequestCaptcha',cfg.captcha_site_key,'booking_request',t=>requestToken=t);
 const selected=$('bookingSelection');
 const label=new Intl.DateTimeFormat('es-CL',{timeZone:'UTC',day:'numeric',month:'long',year:'numeric'}).format(new Date(search.elements.date.value+'T12:00:00Z'));
 selected.textContent=label+' · '+party+(party===1?' persona':' personas')+'. Elige un horario. La mesa aún no está confirmada.';
 say(demo?'Elige un horario de ejemplo.':'Elige un horario y completa tu solicitud.',false);selected.focus();
 }catch{request.hidden=true;requestId=null;say('No pudimos consultar los horarios. Intenta nuevamente.');}finally{searchToken='';searchWidget?.reset();toggle(false);}});
 request.addEventListener('submit',async e=>{e.preventDefault();if(busy||!request.reportValidity()||(!demo&&(!requestId||!requestToken))){say('Completa los datos y la verificación de seguridad.');return;}toggle(true);
 if(selectedDate!==search.elements.date.value||party!==Number(search.elements.guests.value)||!slots.includes(request.elements.start.value)){
  toggle(false);resetRequest();say('Vuelve a buscar horarios para comprobar tu selección.');return;
 }
 if(demo){
  const label=$('bookingReview').textContent;
  resetRequest();toggle(false);
  say('Simulación terminada. '+label+' No se envió ninguna solicitud. Puedes probar otra fecha.');
  return;
 }
 const details={guests:party,start:request.elements.start.value,name:request.elements.name.value.trim(),email:request.elements.email.value.trim()};
 if(!details.name){toggle(false);say('Ingresa tu nombre para enviar la solicitud.');return;}
 // Keep only the latest ambiguous attempt in memory. Never persist contact details.
 const signature=JSON.stringify({...details,email:details.email.toLowerCase()});
 if(unresolved?.signature===signature)requestId=unresolved.id;
 else if(unresolved?.id===requestId){
  toggle(false);
  say('Cambiaste los datos después del envío. Revisa tu correo y vuelve a buscar horarios antes de hacer otra solicitud.');
  return;
 }
 try{
 const r=await api('request',{request_id:requestId,...details,privacy_ack:request.elements.privacy.checked,notice:cfg.notice,captcha:requestToken});
 if(r.received!==true||r.confirmed!==false)throw Error('invalid');
 unresolved=null;lastRequest={request_id:requestId,email:details.email};request.reset();search.reset();content.hidden=true;request.hidden=true;requestWidget?.remove();searchWidget?.remove();resend.hidden=false;
 try{resendWidget=window.TurniaVerification.create('bookingResendCaptcha',cfg.captcha_site_key,'booking_resend',t=>resendToken=t);}catch{resend.hidden=true;}
 say('Solicitud recibida para '+party+(party===1?' persona':' personas')+' el '+selectedDate.split('-').reverse().join('/')+' a las '+details.start.slice(11)+'. Revisa tu correo y verifica la solicitud. Después, espera la confirmación del restaurante antes de asistir.');}
 catch(error){
  if(error.message==='412'){
   unresolved=null;resetRequest();request.reset();content.hidden=true;
   say('El aviso de privacidad cambió. Recarga la página para leerlo antes de enviar una nueva solicitud.');
   return;
  }
  if(error.message==='400'){say('La verificación no se pudo validar. Vuelve a verificar y reintenta.');return;}
  if(error.message==='409'){
   unresolved=null;resetRequest();
   say('No se pudo registrar la solicitud. Revisa tu correo si ya la enviaste y vuelve a buscar horarios. La reserva sigue sin confirmar.');
   return;
  }
  unresolved={id:requestId,signature};
  say('No pudimos comprobar si llegó la solicitud. Revisa tu correo o reintenta con los mismos datos. La reserva sigue sin confirmar.');
 }finally{toggle(false);if(!request.hidden){requestToken='';requestWidget?.reset();}}});
 resend.addEventListener('submit',async e=>{e.preventDefault();if(busy||!lastRequest||!resendToken){say('Completa la verificación de seguridad.');return;}
 busy=true;const b=resend.querySelector('button[type=submit]');b.disabled=true;try{await api('resend',{...lastRequest,captcha:resendToken});say('Si tu solicitud sigue vigente y cumple el plazo de reenvío, recibirás otro correo. Revisa también spam.');}catch{say('No se pudo procesar el reenvío. Intenta nuevamente.');}finally{resendToken='';resendWidget?.reset();busy=false;b.disabled=false;}});
 void init();
})();
