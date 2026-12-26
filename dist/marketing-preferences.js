'use strict';
(()=>{
 const p=new URLSearchParams(location.hash.slice(1)),action=p.get('action'),token=p.get('token');
 // Remove bearer token from browser URL immediately; never store in localStorage.
 history.replaceState(null,'',location.pathname);
 const $=id=>document.getElementById(id),form=$('preferenceForm'),message=$('preferenceMessage'),button=$('preferenceAction');
 if(!['confirm','unsubscribe'].includes(action)||!(/^[0-9a-f]{64}$/.test(token||''))){message.textContent='Este enlace no es válido o ha caducado.';return;}
 const confirm=action==='confirm';
 $('preferenceTitle').textContent=confirm?'Confirma tu suscripción':'Cancelar suscripción';
 message.textContent=confirm?'Confirma que deseas recibir novedades y promociones del restaurante.':'Dejarás de recibir correos promocionales de este restaurante.';
 button.textContent=confirm?'Confirmar suscripción':'Cancelar suscripción';form.hidden=false;
 form.addEventListener('submit',async e=>{
  e.preventDefault();if(button.disabled)return;button.disabled=true;message.textContent='Procesando tu solicitud…';
  try{
   const r=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/turnia-marketing-preferences',{method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},body:JSON.stringify({token,action}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(12000)});
   if(r.ok){message.textContent=confirm?'Suscripción confirmada. ¡Gracias!':'Suscripción cancelada. No recibirás nuevas promociones de este restaurante.';form.hidden=true;}
   else if(r.status===400){message.textContent=confirm?'No se pudo confirmar la suscripción. Si el enlace venció o cambió el aviso, vuelve a la carta y revisa las condiciones antes de solicitar otro correo.':'Este enlace no es válido, ha caducado o ya no está disponible.';form.hidden=true;}
   else throw Error('network');
  }catch{message.textContent='No pudimos procesar tu solicitud. Inténtalo nuevamente.';}
  finally{button.disabled=false;}
 });
})();
