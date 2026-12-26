'use strict';
(()=>{
 const p=new URLSearchParams(location.hash.slice(1)),token=p.get('token'),action=p.get('action');
 try{history.replaceState(null,'',location.pathname);}catch{}
 const button=document.getElementById('bookingAction'),status=document.getElementById('bookingActionStatus'),title=document.getElementById('bookingActionTitle');
 if(!/^[0-9a-f]{64}$/.test(token||'')||!['verify','cancel'].includes(action)){status.textContent='Enlace inválido. Contacta al restaurante.';return;}
 title.textContent=action==='verify'?'Verificar solicitud':'Cancelar reserva';
 status.textContent=action==='verify'?'Verifica tu correo para que el restaurante pueda revisar la solicitud. Esto no confirma una mesa.':'Puedes cancelar hasta dos horas antes. Confirma únicamente si deseas liberar tu reserva.';
 button.textContent=action==='verify'?'Verificar correo':'Confirmar cancelación';button.hidden=false;
 button.addEventListener('click',async()=>{if(button.disabled)return;button.disabled=true;status.textContent='Procesando…';
 try{
 const r=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/turnia-booking-preferences',{method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},body:JSON.stringify({token,action}),credentials:'omit',cache:'no-store',signal:AbortSignal.timeout(12000)});
 const result=await r.json();if(!r.ok||result.ok!==true)throw Error('unavailable');
 status.textContent=action==='verify'?'Correo verificado. Espera la confirmación del restaurante.':'Tu reserva ha sido cancelada.';button.hidden=true;
 }catch{status.textContent='No fue posible completar esta acción. Si el enlace venció, contacta al restaurante.';button.disabled=false;}
 });
})();
