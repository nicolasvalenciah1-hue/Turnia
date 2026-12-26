'use strict';
(() => {
 const $=id=>document.getElementById(id), M=window.TurniaMenu;
 const code=new URL(location.href).searchParams.get('c');
 let doc=null,category='',request=0,lastLoaded=0;
 let bookingVersion=0;
 function hideBooking(){bookingVersion++;if($('menuBookingLink'))$('menuBookingLink').hidden=true;}
 async function loadBooking(){hideBooking();const v=bookingVersion;if(!$('menuBookingLink')||!$('menuBookingAnchor'))return;
 try{const r=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/rest/v1/rpc/turnia_booking_link_for_menu',{method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},body:JSON.stringify({p_code:code}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(8000)});
 const b=await r.json();if(v!==bookingVersion||!r.ok||typeof b!=='string'||!/^[0-9a-f-]{36}$/i.test(b))return;
 $('menuBookingAnchor').href='reservar.html?c='+encodeURIComponent(b);$('menuBookingLink').hidden=false;
 }catch{/* Booking remains unavailable. */}}
 window.addEventListener('turnia:menu-ready',()=>void loadBooking());window.addEventListener('turnia:menu-unavailable',hideBooking);

 function draw(){
  if(!doc)return;
  const search=$('menuSearch').value,availableOnly=$('availableOnly').checked;
  M.render($('publicMenuItems'),doc,{search,category,availableOnly});
  const count=$('publicMenuItems').querySelectorAll('.menu-dish').length;
  $('menuMatches').textContent=count+(count===1?' producto':' productos');
  $('menuClear').hidden=!(search.trim()||category||availableOnly);
 }
 $('availableOnly').onchange=draw;
 $('menuClear').onclick=()=>{
  $('availableOnly').checked=false;$('menuSearch').value='';setCategory('');
  $('menuCategories').scrollLeft=0;$('menuSearch').focus();
 };
 window.addEventListener('turnia:menu-unavailable',()=>{
  $('publicMenuItems').replaceChildren();$('publicMenuHeader').replaceChildren();
  $('menuCategories').replaceChildren();$('publicMenuFooter').textContent='';
  $('menuMatches').textContent='';document.title='Carta digital · Turnia';
 });
 async function load(){
  const version=++request; const controller=new AbortController();const timer=setTimeout(()=>controller.abort(),12000);
  $('menuStatus').hidden=false;$('menuStatus').textContent='Actualizando la carta…';$('menuRetry').hidden=true;
  $('menuRefresh').disabled=true;
  try{
   if(!/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(code||''))throw Error('invalid-code');
   // No auth SDK or customer session is loaded on a public menu page.
   const response=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/rest/v1/rpc/turnia_public_menu',{
    method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},
    body:JSON.stringify({p_code:code}),cache:'no-store',credentials:'omit',signal:controller.signal});
   if(!response.ok)throw Error('network');const data=await response.json();if(version!==request)return;
   if(!data){doc=null;window.dispatchEvent(new Event('turnia:menu-unavailable'));$('publicMenu').hidden=true;$('menuStatus').textContent='Esta carta no está disponible en este momento. Consulta al equipo del restaurante.';$('menuRetry').hidden=false;return;}
   doc=data;window.dispatchEvent(new CustomEvent('turnia:menu-ready',{detail:{name:doc.name}}));lastLoaded=Date.now();document.title=doc.name+' · Carta';
   M.header($('publicMenuHeader'),doc);$('publicMenuFooter').textContent=doc.footer||'';
   const cats=(doc.categories||[]).filter(c=>c.visible!==false);if(!cats.some(c=>c.id===category))category='';
   $('menuCategories').innerHTML='<button type="button" data-menu-category="">Toda la carta</button>'+cats.map(c=>`<button type="button" data-menu-category="${M.escape(c.id)}">${M.escape(c.name)}</button>`).join('');
   setCategory(category);$('publicMenu').hidden=false;$('menuStatus').hidden=true;
  }catch(e){if(version!==request)return;doc=null;window.dispatchEvent(new Event('turnia:menu-unavailable'));$('publicMenu').hidden=true;
   $('menuStatus').textContent=e.message==='invalid-code'?'El enlace de esta carta no es válido. Escanea nuevamente el QR del restaurante.':'No pudimos actualizar la carta. Revisa tu conexión y vuelve a intentarlo.';
   $('menuRetry').hidden=e.message==='invalid-code';
  }finally{clearTimeout(timer);if(version===request)$('menuRefresh').disabled=false;}
 }
 function setCategory(value){category=value;$('menuCategories').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.menuCategory===category)));draw();}
 $('menuCategories').onclick=e=>{const b=e.target.closest('[data-menu-category]');if(b)setCategory(b.dataset.menuCategory);};
 $('menuSearch').oninput=draw;$('menuRetry').onclick=load;$('menuRefresh').onclick=load;
 document.addEventListener('visibilitychange',()=>{if(!document.hidden&&Date.now()-lastLoaded>60000)void load();});
 void load();
})();
