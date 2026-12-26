'use strict';
(()=>{
  const $=id=>document.getElementById(id);
  const base='https://kfaolqnrqlypoyzkejlt.supabase.co/functions/v1/';
  const sitekey='0x4AAAAAAHDLXJMb1PmLlYd4';
  const apiKey='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
  const steps=[
    ['booking','Reservas','turnia-booking-guest','check_booking'],
    ['club','Club de beneficios','turnia-marketing-signup','check_club']
  ];
  const start=$('start'),status=$('status');
  let index=0,busy=false;
  function show(id,label,state){
    $(id).textContent=label;
    $(id).dataset.state=state;
  }
  function run(){
    if(busy)return;
    if(index===steps.length){
      index=0;
      steps.forEach(([id])=>show(id,'Pendiente',''));
    }
    busy=true;
    start.hidden=true;
    const [id,name,slug,action]=steps[index];
    show(id,'En curso','busy');
    status.textContent='Verificando · '+name;
    function fail(message){
      show(id,'Sin validar','error');
      status.textContent=message;
      busy=false;
      start.textContent='Reintentar';
      start.hidden=false;
    }
    if(!window.TurniaVerification)return fail('No se pudo cargar la prueba. Recarga la página.');
    let consumed=false;
    const widget=window.TurniaVerification.create('check',sitekey,action,async token=>{
      if(!token||consumed)return;
      consumed=true;
      await Promise.resolve();
      widget.remove();
      status.textContent='Comprobando la respuesta en el servidor…';
      try{
        const r=await fetch(base+slug+'?check=turnstile',{
          method:'POST',credentials:'omit',cache:'no-store',redirect:'error',
          headers:{apikey:apiKey,'Content-Type':'application/json'},
          body:JSON.stringify({captcha:token}),signal:AbortSignal.timeout(15000)
        });
        if(r.status===400)return fail('El servidor no pudo validar la respuesta de Cloudflare.');
        if(r.status!==200)return fail('El servicio de verificación no está disponible ('+r.status+').');
        const result=await r.json();
        if(result.verified!==true||result.action!==action)return fail('La respuesta no corresponde a esta prueba.');
      }catch{return fail('No se pudo confirmar la conexión con el servidor.');}
      show(id,'Verificado','ok');
      index++;
      busy=false;
      if(index<steps.length)return run();
      status.textContent='Ambas verificaciones fueron aceptadas por el servidor.';
      start.textContent='Repetir prueba';
      start.hidden=false;
    },state=>{
      if(consumed)return;
      if(state==='failed'){
        show(id,'Sin validar','error');
        status.textContent=name+' · La prueba se detuvo antes de enviar la respuesta al servidor.';
      }else{
        show(id,'En curso','busy');
        status.textContent='Verificando · '+name;
      }
    });
  }
  start.addEventListener('click',run);
})();
