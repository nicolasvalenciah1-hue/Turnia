const route=['home','distribution','history','menu','reservations','marketing','campaigns','marketingCoupons'];
const demoTitles=['Inicio','Reparto','Historial','Carta','Reservas','Clientes','Campaña','Cupón'];
let demoIndex=0;
function demoStep(name){
  demoIndex=(route.indexOf(name)+1)%route.length;
  $('demoNext').textContent=demoIndex?'Siguiente · '+demoTitles[demoIndex]:'Volver al inicio';
  window.scrollTo(0,0);
}
$('demoNext').onclick=()=>setTab(route[demoIndex]);
$('demoReset').onclick=()=>location.reload();
document.querySelector('#dayEntryMode option[value=flex]').disabled=true;
document.querySelector('#dayEntryMode').closest('.panel').hidden=true;
document.querySelector('#staff').inert=true;
$('restaurant').disabled=true;
const demoGuest=$('demoGuest');
let selectedCategory='',joined=false;
window.demoMenuText=()=>{
  const lines=demoPublished.categories.filter(c=>c.visible).flatMap(c=>c.items.filter(i=>i.visible).map(i=>i.name+' '+(i.available?'$'+i.price:'Agotado')));
  const text=(demoPublished.name+' | DEMO TURNIA | CLP\n'+lines.join('\n')).normalize('NFD').replace(/[^\x20-\x7e\n]/g,'');
  return text.length<=650?text:'';
};
window.demoQR=root=>{
  const text=window.demoMenuText(),qr=window.qrcode(0,'M');
  const display=root.querySelector('#menuQR');
  root.querySelector('[data-demo-exports]').hidden=!text;
  if(!text){display.textContent='La carta excede el límite del QR de texto de la demo.';return;}
  qr.addData(text);qr.make();
  display.innerHTML=qr.createSvgTag({cellSize:5,margin:20,scalable:true,alt:'Carta de ejemplo en texto'});
};
function demoDraw(){
  TurniaMenu.render($('publicMenuItems'),demoPublished,{search:$('menuSearch').value,category:selectedCategory,availableOnly:$('availableOnly').checked});
  const count=$('publicMenuItems').querySelectorAll('.menu-dish').length;
  $('menuMatches').textContent=count+(count===1?' producto':' productos');
  $('menuClear').hidden=!($('menuSearch').value.trim()||selectedCategory||$('availableOnly').checked);
  $('menuCategories').querySelectorAll('button').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.cat===selectedCategory)));
}
function demoShowGuest(){
  const d=demoPublished;
  $('menuStatus').hidden=true;$('publicMenu').hidden=false;
  TurniaMenu.header($('publicMenuHeader'),d);
  $('publicMenuFooter').textContent=d.footer;
  $('marketingConsentText').textContent='Acepto recibir promociones de '+d.name+' por correo. Puedo darme de baja cuando quiera.';
  $('marketingReopen').hidden=!demoSettings.enabled||joined;
  $('marketingClub').hidden=true;
  $('menuCategories').replaceChildren();
  for(const c of [{id:'',name:'Toda la carta'},...d.categories.filter(c=>c.visible)]){
    const b=document.createElement('button');b.type='button';b.dataset.cat=c.id;b.textContent=c.name;
    b.onclick=()=>{selectedCategory=c.id;demoDraw();};
    $('menuCategories').append(b);
  }
  demoClearFilters();
  if(!demoGuest.open)demoGuest.showModal();
  demoGuest.scrollTop=0;
}
function demoClearFilters(){
  selectedCategory='';$('menuSearch').value='';$('availableOnly').checked=false;
  $('menuCategories').scrollLeft=0;demoDraw();
}
$('menuClear').onclick=()=>{demoClearFilters();$('menuSearch').focus();};
$('availableOnly').onchange=demoDraw;
$('menuSearch').oninput=demoDraw;$('menuRefresh').onclick=demoShowGuest;
function clearDemoConsent(){
  $('marketingConsent').checked=false;$('marketingSubmit').disabled=true;
  $('marketingDay').value='';$('marketingMonth').value='';
  $('marketingClub').hidden=true;
  $('marketingReopen').hidden=!demoSettings.enabled||joined;
  if(!joined)$('marketingStatus').textContent='';
}
$('demoBack').onclick=()=>demoGuest.close();
demoGuest.addEventListener('close',clearDemoConsent);
window.addEventListener('pagehide',clearDemoConsent);
document.addEventListener('click',e=>{if(e.target.closest('[data-guest]'))demoShowGuest();});
for(let n=1;n<=12;n++)$('marketingMonth').add(new Option(new Date(2026,n-1,1).toLocaleString('es-CL',{month:'long'}),String(n)));
$('marketingReopen').onclick=()=>{
  $('marketingClub').hidden=false;$('marketingReopen').hidden=true;
  $('marketingName').value='Emilia Demo';$('marketingEmail').value='emilia@example.invalid';
  $('marketingConsent').checked=false;$('marketingSubmit').disabled=true;
  $('marketingClub').scrollIntoView({block:'center'});
};
$('marketingSkip').onclick=clearDemoConsent;
$('marketingConsent').onchange=()=>{$('marketingSubmit').disabled=!$('marketingConsent').checked;};
$('marketingForm').onsubmit=e=>{
  e.preventDefault();
  if(!$('marketingConsent').checked||joined)return;
  const email=$('marketingEmail').value.trim().toLowerCase(),day=+$('marketingDay').value,month=+$('marketingMonth').value;
  if(!email.endsWith('@example.invalid')){$('marketingStatus').textContent='Usa el correo ficticio emilia@example.invalid.';return;}
  if(!!day!==!!month||day>new Date(2024,month,0).getDate()){$('marketingStatus').textContent='Revisa el día y el mes de cumpleaños.';return;}
  if(!demoContacts.some(c=>c.email===email))demoContacts.push({email,id:demoId(),name:$('marketingName').value,birthday_day:day||null,birthday_month:month||null,status:'pending'});
  joined=true;$('marketingForm').hidden=true;$('marketingSkip').textContent='Ver la carta';
  $('marketingSkip').onclick=()=>{$('marketingClub').hidden=true;};
  $('marketingStatus').textContent='Solicitud de ejemplo pendiente de confirmación. No se ha enviado ningún correo.';
  void marketingEditor.open(true);
};
// Keep the day's agenda, customer list and example offer within reach on a projector.
const demoWatch=(id,fn)=>new MutationObserver(fn).observe($(id),{childList:true});
demoWatch('reservationsAgenda',()=>{
  const el=$('reservationsAgenda'),panels=el.querySelectorAll(':scope > .panel');
  const agenda=[...panels].find(p=>p.querySelector('h2')?.textContent==='Agenda del día');
  const before=el.querySelector(':scope > .grid')?.nextElementSibling;
  if(agenda&&before&&before!==agenda&&!$('bookingForm'))el.insertBefore(agenda,before);
});
demoWatch('marketing',()=>{
  const target=$('marketingSearch')?.closest('.panel'),before=$('marketing').querySelector(':scope > .grid')?.nextElementSibling;
  if(target&&before&&target!==before)$('marketing').insertBefore(target,before);
});
let demoFirstCampaign=true;
demoWatch('campaigns',()=>{
  const edit=document.querySelector('[data-campaign=edit]');
  if(edit&&demoFirstCampaign){demoFirstCampaign=false;edit.click();}
});
demoWatch('marketingCoupons',()=>{
  const field=document.querySelector('#couponValidate input');
  if(field&&!field.value)field.placeholder='Prueba con OLIVO15';
});
