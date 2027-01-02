'use strict';
(() => {
 const $=id=>document.getElementById(id), M=window.TurniaMenu;
 const L=window.TurniaLang;
 const text=key=>L?.text(key)??key,phrase=key=>L?.phrase(key)??key;
 const label=(el,key)=>{if(L)L.set(el,key);else el.textContent=key;};
 const code=new URL(location.href).searchParams.get('c');
 let doc=null,category='',section='food',grouped=false,request=0,lastLoaded=0;
 const barPrefix=/^barra(?:\s*[·:–—-]\s*|$)/i;
 const isBar=c=>barPrefix.test(c.name.trim());
 const visible=c=>c.visible!==false&&(c.items||[]).some(i=>i.visible!==false);
 const categories=()=>doc.categories.filter(c=>!grouped||Boolean(c.bar)===(section==='bar'));
 const catalog=()=>[doc.intro,doc.footer,...doc.categories.flatMap(c=>[c.name,...(c.subcategories||[]).map(s=>s.name),...c.items.flatMap(i=>[i.name,i.description])])];
 const languageSuffix=()=>L&&L.locale!=='es'?'&lang='+L.locale:'';
 function translateCatalog(){
  const status=$('menuTranslationStatus'),source=doc;
  if(!window.TurniaAuto||!L||!status)return;
  status.hidden=true;
  const lang=L.locale,keys=catalog();
  void window.TurniaAuto.translate(keys,lang,busy=>{
   if(source!==doc||lang!==L.locale)return;
   const used=keys.some(k=>window.TurniaAuto.get(k,lang));
   status.hidden=!busy&&!used;
   status.textContent=lang==='en'?(busy?'Translating on this device…':'Some items are automatically translated. Check ingredients with staff.'):(busy?'Traduzindo neste dispositivo…':'Alguns itens têm tradução automática. Confirme os ingredientes com a equipe.');
   if(!busy&&used){present();navigation();setCategory(category);}
  });
 }
 function present(){
  document.title=doc.name+' · '+text('Carta');
  M.header($('publicMenuHeader'),doc);
  $('publicMenuFooter').textContent=phrase(doc.footer||'');
  const note=$('menuLanguageNote');
  if(note)note.hidden=!L||L.locale==='es'||catalog().every(L.known);
 }
 function navigation(){
  const cats=categories(),nav=$('menuCategories');
  if(!cats.some(c=>c.id===category))category='';
  $('menuSections').hidden=!grouped;
  $('menuSections').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.section===section)));
  label($('menuSearchLabel'),grouped?(section==='bar'?'Buscar en la barra':'Buscar en comida'):'Buscar en la carta');
  // For split menus the section is the only navigation: all dishes appear inline.
  nav.hidden=grouped;
  nav.innerHTML=grouped?'':'<button type="button" data-menu-category="">' + M.escape(text('Toda la carta')) + '</button>'+cats.map(c=>`<button type="button" data-menu-category="${M.escape(c.id)}">${M.escape(phrase(c.name))}</button>`).join('');
 }

 let bookingVersion=0;
 function hideBooking(){bookingVersion++;if($('menuBookingLink'))$('menuBookingLink').hidden=true;}
 async function loadBooking(){hideBooking();const v=bookingVersion;if(!$('menuBookingLink')||!$('menuBookingAnchor'))return;
 try{const r=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/rest/v1/rpc/turnia_booking_link_for_menu',{method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},body:JSON.stringify({p_code:code}),cache:'no-store',credentials:'omit',signal:AbortSignal.timeout(8000)});
 const b=await r.json();if(v!==bookingVersion||!r.ok||typeof b!=='string'||!/^[0-9a-f-]{36}$/i.test(b))return;
 $('menuBookingAnchor').href='reservar.html?c='+encodeURIComponent(b)+languageSuffix();$('menuBookingLink').hidden=false;
 }catch{/* Booking remains unavailable. */}}
 window.addEventListener('turnia:menu-ready',()=>void loadBooking());window.addEventListener('turnia:menu-unavailable',hideBooking);

 function draw(){
  if(!doc)return;
  const search=$('menuSearch').value,availableOnly=$('availableOnly').checked;
  const root=$('publicMenuItems');
  M.render(root,{...doc,categories:categories()},{search,category,availableOnly});
  const count=root.querySelectorAll('.menu-dish').length;
  $('menuMatches').textContent=count+' '+text(count===1?'producto':'productos');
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
  $('menuMatches').textContent='';document.title=text('Carta digital')+' · Turnia';
 });
 async function load(){
  const version=++request; const controller=new AbortController();const timer=setTimeout(()=>controller.abort(),12000);
  $('menuStatus').hidden=false;label($('menuStatus'),'Actualizando la carta…');$('menuRetry').hidden=true;
  $('menuRefresh').disabled=true;
  try{
   if(!/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(code||''))throw Error('invalid-code');
   // No auth SDK or customer session is loaded on a public menu page.
   const response=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/rest/v1/rpc/turnia_public_menu',{
    method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},
    body:JSON.stringify({p_code:code}),cache:'no-store',credentials:'omit',signal:controller.signal});
   if(!response.ok)throw Error('network');const data=await response.json();if(version!==request)return;
   if(!data){doc=null;window.dispatchEvent(new Event('turnia:menu-unavailable'));$('publicMenu').hidden=true;label($('menuStatus'),'Esta carta no está disponible en este momento. Consulta al equipo del restaurante.');$('menuRetry').hidden=false;return;}
   doc=data;window.dispatchEvent(new CustomEvent('turnia:menu-ready',{detail:{name:doc.name}}));lastLoaded=Date.now();
   const cats=(doc.categories||[]).filter(visible);
   grouped=cats.some(isBar)&&cats.some(c=>!isBar(c));
   if(grouped){
    doc={...data,categories:cats.map(c=>isBar(c)?{...c,bar:true,name:c.name.trim().replace(barPrefix,'').trim()||'Barra'}:c)};
   }else{doc={...data,categories:cats};section='food';}
   present();navigation();
   setCategory(category);translateCatalog();$('publicMenu').hidden=false;$('menuStatus').hidden=true;
  }catch(e){if(version!==request)return;doc=null;window.dispatchEvent(new Event('turnia:menu-unavailable'));$('publicMenu').hidden=true;
   label($('menuStatus'),e.message==='invalid-code'?'El enlace de esta carta no es válido. Escanea nuevamente el QR del restaurante.':'No pudimos actualizar la carta. Revisa tu conexión y vuelve a intentarlo.');
   $('menuRetry').hidden=e.message==='invalid-code';
  }finally{clearTimeout(timer);if(version===request)$('menuRefresh').disabled=false;}
 }
 function setCategory(value){category=value;$('menuCategories').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.menuCategory===category)));draw();}
 $('menuSections').onclick=e=>{
  const b=e.target.closest('[data-section]');if(!b||!grouped||!doc)return;
  if(section===b.dataset.section)return;
  const tabs=$('menuSections');
  section=b.dataset.section;$('menuSearch').value='';$('availableOnly').checked=false;
  category='';navigation();setCategory('');
  // When changing tabs from deep in the list, show the first products again.
  if(tabs.getBoundingClientRect().top<=0)$('menuFilters').scrollIntoView?.({block:'start'});
 };
 $('menuCategories').onclick=e=>{
  const b=e.target.closest('[data-menu-category]');if(!b)return;
  if(!grouped)setCategory(b.dataset.menuCategory);
 };
 window.addEventListener('turnia:language',()=>{
  if(doc){
   const a=$('menuBookingAnchor'),href=a?.getAttribute('href');
   if(href?.startsWith('reservar.html?c='))a.setAttribute('href',href.split('&')[0]+languageSuffix());
   present();navigation();setCategory(category);translateCatalog();
  }
  else document.title=text('Carta digital')+' · Turnia';
 });
 $('menuSearch').oninput=draw;$('menuRetry').onclick=load;$('menuRefresh').onclick=load;
 document.addEventListener('visibilitychange',()=>{if(!document.hidden&&Date.now()-lastLoaded>60000)void load();});
 void load();
})();
