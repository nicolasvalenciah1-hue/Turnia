'use strict';
(()=>{
 function mount(root,{rpc,rid,onSessionError}){
  const $=sel=>root.querySelector(sel);
  root.innerHTML=`<summary>Buzón y reseñas</summary>
  <div class="inbox-body">
   <form class="inbox-link">
    <label for="reviewLink">Enlace de reseñas de Google</label>
    <p>En el Perfil de Empresa de este local, abre «Leer reseñas» y luego «Conseguir más reseñas». Copia el enlace y pégalo aquí.</p>
    <input id="reviewLink" type="url" inputmode="url" maxlength="512" placeholder="https://g.page/r/…/review" autocomplete="off">
    <div class="inbox-actions">
     <button type="submit" class="small">Guardar enlace</button>
     <a id="reviewCheck" target="_blank" rel="noopener noreferrer" hidden>Probar enlace ↗</a>
     <button id="reviewRemove" type="button" class="ghost small" hidden>Quitar enlace</button>
    </div>
   </form>
   <p class="inbox-status" role="status" aria-live="polite"></p>
   <div class="inbox-heading"><h2>Mensajes privados</h2><button class="small ghost" type="button" data-inbox="refresh">Actualizar</button></div>
   <div class="inbox-list"></div>
   <button type="button" class="small ghost" data-inbox="more" hidden>Ver anteriores</button>
  </div>`;
  const form=$('form'),input=$('#reviewLink'),check=$('#reviewCheck'),remove=$('#reviewRemove'),status=$('.inbox-status'),list=$('.inbox-list'),more=$('[data-inbox=more]');
  let stored='',cursor=null,loaded=false,busy=false;
  function linkState(){
   const url=window.TurniaMenu.reviewURL(input.value);
   if(url)check.href=url;else check.removeAttribute('href');
   check.hidden=!url;remove.hidden=!stored;
  }
  function lock(value){
   busy=value;
   root.querySelectorAll('button,input').forEach(el=>el.disabled=value||(!loaded&&form.contains(el)));
  }
  function message(item){
   const node=document.createElement('article');
   node.innerHTML='<div class="inbox-heading"><strong></strong><time></time></div><p></p><button type="button" class="ghost small">Eliminar</button>';
   node.querySelector('strong').textContent=item.kind==='thanks'?'Agradecimiento':'Sugerencia';
   node.querySelector('time').textContent=new Date(item.created_at).toLocaleString('es-CL',{dateStyle:'short',timeStyle:'short',timeZone:'America/Santiago'});
   node.querySelector('p').textContent=item.message;
   node.querySelector('button').onclick=()=>{
    if(busy||!confirm('¿Eliminar este mensaje del buzón?'))return;
    void run(async()=>{
     await rpc('turnia_menu_feedback_delete',{p_restaurant:rid,p_id:item.id});
     if(!root.isConnected)return;
     node.remove();status.textContent='Mensaje eliminado.';
     if(!list.childElementCount&&!more.hidden)await read(true);
     if(!list.childElementCount&&more.hidden)list.textContent='Todavía no hay mensajes.';
    });
   };
   return node;
  }
  async function run(action){
   if(busy||!root.isConnected)return;
   lock(true);status.textContent='Cargando…';
   try{await action();}
   catch(e){if(root.isConnected){onSessionError(e);status.textContent='No se pudo completar la acción. Vuelve a intentarlo.';}}
   finally{if(root.isConnected)lock(false);}
  }
  async function read(older=false){
   const result=await rpc('turnia_menu_feedback_inbox',{p_restaurant:rid,p_before:older?cursor:null});
   if(!root.isConnected)return;
   if(!Array.isArray(result?.messages))throw Error('unavailable');
   if(!older){
    if(!loaded||input.value===stored)input.value=result.review_url||'';
    stored=result.review_url||'';loaded=true;linkState();list.replaceChildren();
   }
   const items=result.messages.slice(0,20);
   list.append(...items.map(message));
   cursor=items.at(-1)?.id||null;more.hidden=result.messages.length<=20;
   if(!list.childElementCount)list.textContent='Todavía no hay mensajes.';
   status.textContent='';
  }
  async function save(url){
   if(await rpc('turnia_menu_feedback_link',{p_restaurant:rid,p_link:url})!==true)throw Error('not-saved');
   if(!root.isConnected)return;
   stored=url;input.value=url;linkState();
   status.textContent=url?'Enlace guardado. Se mostrará en la carta pública.':'Enlace retirado de la carta.';
  }
  input.addEventListener('input',()=>{linkState();status.textContent='';});
  form.onsubmit=e=>{
   e.preventDefault();
   const url=window.TurniaMenu.reviewURL(input.value);
   if(!url){status.textContent='Pega el enlace de reseñas de Google o de la ficha del local en Google Maps.';input.focus();return;}
   void run(()=>save(url));
  };
  remove.onclick=()=>{if(confirm('¿Quitar el enlace de Google de la carta?'))void run(()=>save(''));};
  $('[data-inbox=refresh]').onclick=()=>void run(()=>read());
  more.onclick=()=>void run(()=>read(true));
  root.ontoggle=()=>{if(root.open&&!loaded)void run(()=>read());};
  linkState();lock(false);
 }
 window.TurniaMenuInbox={mount};
})();
