'use strict';
(()=>{
 const $=id=>document.getElementById(id),code=new URL(location.href).searchParams.get('c');
 const search=$('bookingGuestSearch'),request=$('bookingGuestRequest'),notice=$('bookingGuestNotice'),content=$('bookingGuestContent');
 const endpoint='https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/turnia-booking-guest';
 const key='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
 const resend=$('bookingGuestResend');let resendToken='',resendWidget,lastRequest=null,unresolved=null;
 let cfg,searchToken='',requestToken='',searchWidget,requestWidget,requestId,party=0,busy=false;
 const say=(t,reveal=true)=>{notice.textContent=t;if(reveal)notice.focus();};
 const captchaSize=()=>document.querySelector('.reservation-guest').clientWidth<350?'compact':'normal';
 const api=async(action,args={})=>{const r=await fetch(endpoint,{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({action,code,...args}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(15000)});if(!r.ok)throw Error(String(r.status));return r.json();};
 const waitCaptcha=async()=>{for(let i=0;i<40;i++){if(window.turnstile)return;await new Promise(r=>setTimeout(r,250));}throw Error('captcha');};
 function resetRequest(){request.hidden=true;requestToken='';requestId=null;request.elements.start.replaceChildren();if(requestWidget!==undefined)window.turnstile.reset(requestWidget);}
 function toggle(v){busy=v;for(const form of [search,request])for(const el of form.querySelectorAll('input,select,button'))el.disabled=v;}
 async function init(){
 try{if(!/^[0-9a-f-]{36}$/i.test(code||''))throw Error('invalid');cfg=await api('config');const privacy=new URL(cfg.privacy_url);if(privacy.protocol!=='https:'||privacy.username||privacy.password)throw Error('privacy');await waitCaptcha();
 $('bookingName').textContent=cfg.name;$('bookingPrivacy').href=privacy.href;
 if(typeof cfg.menu_code==='string'&&/^[0-9a-f-]{36}$/i.test(cfg.menu_code)){$('bookingMenuAnchor').href='carta.html?c='+encodeURIComponent(cfg.menu_code);$('bookingMenuLink').hidden=false;}
 const parts=new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date());
 const date=['year','month','day'].map(type=>parts.find(p=>p.type===type).value).join('-');
 search.elements.date.min=date;search.elements.date.value=date;
 const end=new Date(date+'T12:00:00Z');end.setUTCDate(end.getUTCDate()+cfg.advance_days);search.elements.date.max=end.toISOString().slice(0,10);
 searchWidget=window.turnstile.render('#bookingSearchCaptcha',{sitekey:cfg.captcha_site_key,size:captchaSize(),action:'booking_slots',callback:t=>searchToken=t,'expired-callback':()=>searchToken='','error-callback':()=>searchToken=''});
 content.hidden=false;say('Selecciona la fecha y el número de personas.',false);
 }catch{content.hidden=true;say('Las solicitudes de reserva no están disponibles. Contacta directamente al restaurante.');}
 }
 search.addEventListener('input',e=>{
  if(busy||!['date','guests'].includes(e.target.name))return;
  resetRequest();say('Busca horarios para la fecha y el número de personas seleccionados.',false);
 });
 search.addEventListener('submit',async e=>{e.preventDefault();if(busy||!search.reportValidity()||!searchToken){say('Completa la verificación de seguridad.');return;}resetRequest();toggle(true);say('Buscando horarios…',false);
 try{party=Number(search.elements.guests.value);const r=await api('slots',{date:search.elements.date.value,guests:party,captcha:searchToken});
 if(!Array.isArray(r.slots)||!r.slots.length){say('No encontramos horarios para esa fecha. Prueba otro día.');return;}
 for(const s of r.slots){const o=document.createElement('option');o.value=s;o.textContent=s.slice(11);request.elements.start.append(o);}
 request.hidden=false;requestId=crypto.randomUUID();
 if(requestWidget===undefined)requestWidget=window.turnstile.render('#bookingRequestCaptcha',{sitekey:cfg.captcha_site_key,size:captchaSize(),action:'booking_request',callback:t=>requestToken=t,'expired-callback':()=>requestToken='','error-callback':()=>requestToken=''});
 const selected=$('bookingSelection');
 const label=new Intl.DateTimeFormat('es-CL',{timeZone:'UTC',day:'numeric',month:'long',year:'numeric'}).format(new Date(search.elements.date.value+'T12:00:00Z'));
 selected.textContent=label+' · '+party+(party===1?' persona':' personas')+'. Elige un horario. La mesa aún no está confirmada.';
 say('Elige un horario y completa tu solicitud.',false);selected.focus();
 }catch{request.hidden=true;requestId=null;say('No pudimos consultar los horarios. Intenta nuevamente.');}finally{searchToken='';window.turnstile.reset(searchWidget);toggle(false);}});
 request.addEventListener('submit',async e=>{e.preventDefault();if(busy||!request.reportValidity()||!requestId||!requestToken){say('Completa los datos y la verificación de seguridad.');return;}toggle(true);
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
 const r=await api('request',{request_id:requestId,...details,privacy_ack:request.elements.privacy.checked,captcha:requestToken});
 if(r.received!==true||r.confirmed!==false)throw Error('invalid');
 unresolved=null;lastRequest={request_id:requestId,email:details.email};request.reset();search.reset();content.hidden=true;resend.hidden=false;
 try{resendWidget=window.turnstile.render('#bookingResendCaptcha',{sitekey:cfg.captcha_site_key,size:captchaSize(),action:'booking_resend',callback:t=>resendToken=t,'expired-callback':()=>resendToken='','error-callback':()=>resendToken=''});}catch{resend.hidden=true;}
 say('Solicitud recibida. Revisa tu correo y verifica la solicitud. Después, espera la confirmación del restaurante antes de asistir.');}
 catch(error){
  if(error.message==='409'){
   unresolved=null;resetRequest();
   say('No se pudo registrar la solicitud. Revisa tu correo si ya la enviaste y vuelve a buscar horarios. La reserva sigue sin confirmar.');
   return;
  }
  unresolved={id:requestId,signature};
  say('No pudimos comprobar si llegó la solicitud. Revisa tu correo o reintenta con los mismos datos. La reserva sigue sin confirmar.');
 }finally{toggle(false);if(!request.hidden){requestToken='';window.turnstile.reset(requestWidget);}}});
 resend.addEventListener('submit',async e=>{e.preventDefault();if(busy||!lastRequest||!resendToken){say('Completa la verificación de seguridad.');return;}
 busy=true;const b=resend.querySelector('button');b.disabled=true;try{await api('resend',{...lastRequest,captcha:resendToken});say('Si tu solicitud sigue vigente y cumple el plazo de reenvío, recibirás otro correo. Revisa también spam.');}catch{say('No se pudo procesar el reenvío. Intenta nuevamente.');}finally{resendToken='';window.turnstile.reset(resendWidget);busy=false;b.disabled=false;}});
 void init();
})();
