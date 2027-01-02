(()=>{
 'use strict';
 const clock=new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',hour:'2-digit',minute:'2-digit',hourCycle:'h23'});
 const states={free:'Libres',busy:'Ocupadas',held:'Reservadas',blocked:'Bloqueadas'};
 const esc=s=>String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
 function create({root,rpc,onSessionError}){
  let timer,version=0;
  function reset(){clearTimeout(timer);version++;}
  function mount(ctx){
   reset();
   const box=root.querySelector('[data-service-board]');
   if(!box||!ctx.allowed)return;
   const v=version;
   box.innerHTML='<details class="panel shift-board"><summary>Salón ahora</summary><div class="shift-grid"></div>'+
    (ctx.manage?'<form><label>Tolerancia de llegada (minutos)<input type="number" min="0" max="120" required></label><button class="secondary small" disabled>Guardar</button></form>':'')+
    '<small></small></details><div role="status" class="shift-alert"></div>';
   const form=box.querySelector('form'),input=form?.querySelector('input'),summary=box.querySelector('summary'),alert=box.querySelector('.shift-alert');
   let dirty=false;
   if(form){
    input.oninput=()=>{dirty=true;};
    form.onsubmit=e=>{e.preventDefault();if(!form.querySelector('button').disabled)void refresh(input.valueAsNumber);};
   }
   function arrivals(data){
    for(const line of root.querySelectorAll('[data-arrival]')){
     const button=line.closest('tr').querySelector('[data-state="no_show"]');
     const start=Date.parse(line.dataset.arrival),end=start+data?.grace*60000,now=Date.parse(data?.now);
     if(button)button.disabled=!(now>=end);
     line.textContent=!data||now<start?'':now<end?'En tolerancia hasta '+clock.format(end):'Con retraso';
    }
   }
   async function refresh(save=null){
    clearTimeout(timer);
    if(v!==version||!box.isConnected)return;
    if(save===null&&(document.hidden||box.closest('.tab.hide'))){timer=setTimeout(()=>refresh(),10000);return;}
    if(form)form.querySelector('button').disabled=true;
    try{
     const data=await rpc('turnia_service_board',{p_restaurant:ctx.rid,p_grace:save});
     if(v!==version||!box.isConnected)return;
     const now=Date.parse(data.now);
     const tables=data.tables.sort((a,b)=>a.room.localeCompare(b.room)||a.name.localeCompare(b.name,'es',{numeric:true}));
     const counts=Object.entries(states).map(([key,name])=>'<span>'+name+' <b>'+tables.filter(t=>t.state===key).length+'</b></span>').join('');
     summary.innerHTML='<strong>Salón ahora · '+clock.format(now)+'</strong>'+counts;
     box.querySelector('.shift-grid').innerHTML=Object.entries(states).map(([key,name])=>{
      const rows=tables.filter(t=>t.state===key);
      if(!rows.length)return '';
      return '<section><b>'+name+'</b>'+rows.map(t=>{
       const end=Date.parse(t.until_time);
       const hint=key!=='busy'?'':end<=now?' · Revisar salida':' · Salida estimada '+clock.format(end);
       return '<div>'+esc(t.room)+' · Mesa '+esc(t.name)+hint+'</div>';
      }).join('')+'</section>';
     }).join('');
     if(input&&(!dirty||save===input.valueAsNumber)){input.value=data.grace;dirty=false;}
     box.querySelector('small').textContent='Tolerancia vigente de '+data.grace+' min. Recepción decide cuándo liberar la mesa.';
     arrivals(data);
     const html=data.offers.map((o,i)=>'<div class="shift-wait">Hay cupo para '+esc(o.guest_name)+' ('+Number(o.party_size)+') · '+esc(o.room)+' · Mesa '+esc(o.name)+'<button type="button" class="secondary small" data-offer="'+i+'">Ver espera</button></div>').join('');
     if(alert.innerHTML!==html)alert.innerHTML=html;
     alert.onclick=e=>{
      const o=data.offers[e.target.dataset.offer];if(!o)return;
      const f=[...document.querySelectorAll('#reservationsOperations [data-wait-id]')].find(el=>el.dataset.waitId===o.id);
      if(!f){alert.textContent='Actualiza la lista de espera para verificar el cupo.';return;}
      for(let el=f.parentElement;el;el=el.parentElement)if(el.tagName==='DETAILS')el.open=true;
      f.querySelector('input[name=start]').focus();f.scrollIntoView({block:'center'});
     };
    }catch(error){
     if(v!==version)return;
     arrivals(null);summary.textContent='Salón sin actualizar';
     box.querySelector('.shift-grid').replaceChildren();
     alert.textContent=save===null?'Reintentando en 30 segundos.':'No se pudo confirmar el cambio de tolerancia.';
     onSessionError?.(error);
    }finally{
     if(v===version){if(form)form.querySelector('button').disabled=false;timer=setTimeout(()=>refresh(),30000);}
    }
   }
   void refresh();
  }
  return {mount,reset};
 }
 window.TurniaServiceBoard={create};
})();
