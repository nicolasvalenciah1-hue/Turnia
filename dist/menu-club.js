'use strict';
(()=>{
 function mount(root,{rid,rpc,onSessionError}){
  root.innerHTML=`<summary>Club del restaurante</summary>
  <div class="inbox-body">
   <p class="muted">Inscripciones voluntarias desde la carta. Los correos no están verificados y no se usan para campañas.</p>
   <div class="inbox-actions"><button type="button" id="clubToggle" class="small" disabled>Inscripciones</button>
   <button type="button" id="clubReload" class="ghost small">Actualizar</button></div>
   <p class="inbox-status" role="status" aria-live="polite"></p>
   <div class="inbox-list"></div>
   <button type="button" id="clubMore" class="ghost small" hidden>Ver anteriores</button>
  </div>`;
  const $=sel=>root.querySelector(sel),toggle=$('#clubToggle'),list=$('.inbox-list'),status=$('.inbox-status'),more=$('#clubMore');
  let data=null,cursor=null,busy=false;
  const call=(action,params)=>rpc('turnia_menu_club_'+action,{p_restaurant:rid,...params});
  const current=()=>root.isConnected;
  function lock(value){
   busy=value;root.querySelectorAll('button').forEach(b=>b.disabled=busy);
   toggle.disabled=busy||!data||(!data.enabled&&!data.available);
  }
  async function run(action){
   if(busy||!current())return;
   lock(true);status.textContent='Cargando…';
   try{await action();}
   catch(e){if(current()){onSessionError(e);status.textContent='No se pudo completar la acción. Vuelve a intentarlo.';}}
   finally{if(current())lock(false);}
  }
  function render(member){
   const card=document.createElement('article');
   card.innerHTML='<div class="inbox-heading"><strong></strong><time></time></div><p></p><button type="button" class="ghost small">Eliminar inscripción</button>';
   card.querySelector('strong').textContent=member.name||member.email;
   card.querySelector('time').textContent=new Date(member.joined_at).toLocaleDateString('es-CL',{timeZone:'America/Santiago'});
   card.querySelector('p').textContent=[member.name&&member.email,member.birthday_day?'Cumpleaños: '+member.birthday_day+'/'+member.birthday_month:''].filter(Boolean).join(' · ');
   card.querySelector('button').onclick=()=>{
    if(!confirm('¿Eliminar esta inscripción del club?'))return;
    void run(async()=>{await call('remove',{p_id:member.id});if(current()){await read();status.textContent='Inscripción eliminada.';}});
   };
   return card;
  }
  async function read(older=false){
   const result=await call('panel',{p_before:older?cursor:null});
   if(!current())return;
   if(!Array.isArray(result?.members))throw Error('unavailable');
   data=result;
   toggle.textContent=data.enabled?'Pausar inscripciones':'Activar inscripciones';
   if(!older)list.replaceChildren();
   const page=data.members.slice(0,20);
   list.append(...page.map(render));cursor=page.at(-1)?.id||null;more.hidden=data.members.length<=20;
   if(!list.childElementCount)list.textContent='Todavía no hay inscripciones.';
   status.textContent=data.available?(data.enabled?'Inscripción activa en la carta publicada.':'Inscripción en pausa.'):'La inscripción local no está disponible mientras el club por correo esté activo o falte la verificación.';
  }
  toggle.onclick=()=>void run(async()=>{
   if(await call('toggle',{p_enabled:!data.enabled})!==true)throw Error('not-saved');
   if(current())await read();
  });
  $('#clubReload').onclick=()=>void run(()=>read());
  more.onclick=()=>void run(()=>read(true));
  root.ontoggle=()=>{if(root.open)void run(()=>read());};
 }
 window.TurniaMenuClub={mount};
})();
