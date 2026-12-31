'use strict';
(() => {
 const $=id=>document.getElementById(id), M=window.TurniaMenu;
 const code=new URL(location.href).searchParams.get('c');
 let doc=null,category='',section='food',grouped=false,request=0,lastLoaded=0;
 const barPrefix=/^barra(?:\s*[·:–—-]\s*|$)/i;
 const isBar=c=>barPrefix.test(c.name.trim());
 const visible=c=>c.visible!==false&&(c.items||[]).some(i=>i.visible!==false);
 const categories=()=>doc.categories.filter(c=>!grouped||Boolean(c.bar)===(section==='bar'));
 const sectionName=()=>section==='bar'?'Barra':'Comida';
 function navigation(){
  const cats=categories(),nav=$('menuCategories');
  if(!cats.some(c=>c.id===category))category='';
  $('menuSections').hidden=!grouped;
  $('menuSections').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.section===section)));
  $('menuSearchLabel').textContent=grouped?'Buscar en '+(section==='bar'?'la barra':'comida'):'Buscar en la carta';
  nav.classList.toggle('menu-directory',grouped);
  if(!grouped){
   nav.innerHTML='<button type="button" data-menu-category="">Toda la carta</button>'+cats.map(c=>`<button type="button" data-menu-category="${M.escape(c.id)}">${M.escape(c.name)}</button>`).join('');
   return;
  }
  if(category){
   nav.innerHTML='<button type="button" class="menu-back" data-menu-category="">← Volver a '+sectionName()+'</button>';
  }else{
   nav.innerHTML=cats.map(c=>{
    const n=c.items.filter(i=>i.visible!==false).length;
    return `<button type="button" data-menu-category="${M.escape(c.id)}"><span>${M.escape(c.name)}</span><small>${n}</small></button>`;
   }).join('');
  }
 }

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
  const overview=grouped&&!category&&!search.trim()&&!availableOnly;
  const cats=categories();
  const root=$('publicMenuItems');
  $('menuCategories').hidden=grouped&&!overview&&!category;
  if(overview)root.replaceChildren();
  else M.render(root,{...doc,categories:cats},{search,category,availableOnly});
  const count=overview?cats.reduce((total,c)=>total+c.items.filter(i=>i.visible!==false).length,0):root.querySelectorAll('.menu-dish').length;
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
  $('menuCategories').replaceChildren();$('menuSections').hidden=true;$('publicMenuFooter').textContent='';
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
   const cats=(doc.categories||[]).filter(visible);
   grouped=cats.some(isBar)&&cats.some(c=>!isBar(c));
   if(grouped){
    doc={...data,categories:cats.map(c=>isBar(c)?{...c,bar:true,name:c.name.trim().replace(barPrefix,'').trim()||'Barra'}:c)};
   }else{doc={...data,categories:cats};section='food';}
   navigation();
   setCategory(category);$('publicMenu').hidden=false;$('menuStatus').hidden=true;
  }catch(e){if(version!==request)return;doc=null;window.dispatchEvent(new Event('turnia:menu-unavailable'));$('publicMenu').hidden=true;
   $('menuStatus').textContent=e.message==='invalid-code'?'El enlace de esta carta no es válido. Escanea nuevamente el QR del restaurante.':'No pudimos actualizar la carta. Revisa tu conexión y vuelve a intentarlo.';
   $('menuRetry').hidden=e.message==='invalid-code';
  }finally{clearTimeout(timer);if(version===request)$('menuRefresh').disabled=false;}
 }
 function setCategory(value){category=value;if(grouped)navigation();$('menuCategories').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.menuCategory===category)));draw();}
 $('menuSections').onclick=e=>{
  const b=e.target.closest('[data-section]');if(!b||!grouped||!doc)return;
  section=b.dataset.section;$('menuSearch').value='';$('availableOnly').checked=false;setCategory('');
 };
 $('menuCategories').onclick=e=>{
  const b=e.target.closest('[data-menu-category]');if(!b)return;
  setCategory(b.dataset.menuCategory);
  if(grouped){
   if(category){const h=$('publicMenuItems').querySelector('h2');if(h){h.tabIndex=-1;h.focus({preventScroll:true});$('menuCategories').scrollIntoView?.({block:'start'});}}
   else{const button=$('menuCategories').querySelector('button');if(button)button.focus();}
  }
 };
 $('menuSearch').oninput=draw;$('menuRetry').onclick=load;$('menuRefresh').onclick=load;
 document.addEventListener('visibilitychange',()=>{if(!document.hidden&&Date.now()-lastLoaded>60000)void load();});
 void load();
})();
