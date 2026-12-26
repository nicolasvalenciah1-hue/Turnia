'use strict';
(()=>{
 const booking=document.body.dataset.section==='booking';
 const title=document.getElementById('title'),status=document.getElementById('status'),button=document.getElementById('action');
 const p=new URLSearchParams(location.hash.slice(1));
 const action=p.get('action');
 let token=p.get('token');
 const invalid='Este enlace no es válido. Abre el enlace completo del correo original o contacta al restaurante.';
 function show(text,state=''){
   status.textContent=text;
   status.dataset.state=state;
 }
 // Bearer tokens are never written to persistent storage or request URLs.
 try{history.replaceState(null,'',location.pathname);}
 catch{show('No se pudo proteger este enlace. Vuelve a abrirlo desde tu correo.','error');return;}
 const options=booking?{
   verify:['Verifica tu correo','El restaurante recibirá tu solicitud para revisarla.','Verificar correo','Correo verificado','La solicitud queda a la espera de la respuesta del restaurante.'],
   cancel:['¿Cancelar tu reserva?','Si confirmas, liberarás la mesa. Puedes cancelar en línea hasta dos horas antes del horario reservado.','Confirmar cancelación','Reserva cancelada','La mesa quedó liberada. Para reservar otra fecha, contacta al restaurante.']
 }:{
   confirm:['Confirma tu suscripción','Confirma que quieres recibir novedades y promociones del restaurante indicado en tu correo.','Confirmar suscripción','Suscripción confirmada','Ya puedes recibir novedades y promociones del restaurante.'],
   unsubscribe:['Cancelar suscripción','Dejarás de recibir promociones del restaurante indicado en tu correo.','Cancelar suscripción','Suscripción cancelada','Ya no recibirás promociones de este restaurante.']
 };
 if(!Object.hasOwn(options,action)||p.getAll('action').length!==1||p.getAll('token').length!==1||!/^[a-f0-9]{64}$/.test(token||'')){
   show(invalid,'error');return;
 }
 p.delete('token');
 const [heading,information,label,done,result]=options[action];
 title.textContent=heading;show(information);
 button.textContent=label;button.hidden=false;
 button.addEventListener('click',async()=>{
   if(button.disabled||button.hidden||!token)return;
   button.disabled=true;
   show('Procesando tu solicitud…');
   try{
     const slug=booking?'turnia-booking-preferences':'turnia-marketing-preferences';
     const response=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/'+slug,{
       method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},
       body:JSON.stringify({token,action}),credentials:'omit',cache:'no-store',redirect:'error',signal:AbortSignal.timeout(12000)
     });
     if(response.status===400){
       button.hidden=true;token=null;
       title.textContent='Enlace no disponible';
       show(action==='confirm'?'Si venció el enlace o cambió el aviso de privacidad, vuelve a la carta y revisa las condiciones antes de solicitar otro correo.':action==='cancel'?'No se pudo cancelar en línea. Consulta al restaurante para confirmar el estado de tu reserva.':'El enlace venció o dejó de estar disponible. Contacta al restaurante para gestionar tu solicitud.','error');
       return;
     }
     if(response.status!==200||(await response.json()).ok!==true)throw Error('unconfirmed');
     token=null;button.hidden=true;title.textContent=done;show(result,'done');
   }catch{
     show('No pudimos comprobar el resultado. Inténtalo de nuevo o contacta al restaurante.','error');
     button.disabled=false;
   }
 });
})();
