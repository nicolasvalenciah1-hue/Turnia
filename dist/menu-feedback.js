'use strict';
(()=>{
 const L=window.TurniaLang;
 const label=(node,key)=>{if(L)L.set(node,key);else node.textContent=key;};
 const $=id=>document.getElementById(id),code=new URL(location.href).searchParams.get('c');
 const box=$('menuFeedback'),form=$('feedbackForm'),open=$('feedbackOpen'),link=$('feedbackGoogle'),message=$('feedbackMessage'),status=$('feedbackStatus');
 const api=async (action,body)=>{
  const response=await fetch('https://kfaolqnrqlypoyzkejlt.supabase.co/rest/v1/rpc/turnia_menu_feedback_'+action,{
   method:'POST',headers:{apikey:'sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP','Content-Type':'application/json'},
   credentials:'omit',cache:'no-store',signal:AbortSignal.timeout(12000),body:JSON.stringify({p_code:code,...body})});
  if(!response.ok)throw Error('offline');
  return response.json();
 };
 let generation=0,token='',sending=false;
 function show(active){
  form.hidden=!active;open.setAttribute('aria-expanded',String(active));
  label(open,active?'Cerrar buzón':'Buzón privado');
 }
 function clear(){
  generation++;open.disabled=false;box.hidden=true;link.hidden=true;link.removeAttribute('href');
  form.reset();show(false);label(status,'');token='';sending=false;$('feedbackFields').disabled=false;
 }
 window.addEventListener('turnia:menu-unavailable',clear);
 window.addEventListener('turnia:menu-ready',async()=>{
  const version=generation;
  try{
   const data=await api('info',{});
   if(version!==generation)return;
   if(!data||!Object.hasOwn(data,'review_url')){clear();return;}
   box.hidden=false;
   const url=window.TurniaMenu.reviewURL(data.review_url);
   if(url)link.href=url;else link.removeAttribute('href');
   link.hidden=!url;
  }catch{/* A temporary inbox outage must not hide the menu or reservations. */}
 });
 open.addEventListener('click',()=>{show(form.hidden);label(status,'');if(!form.hidden)message.focus();});
 form.addEventListener('input',()=>{token='';label(status,'');});
 form.addEventListener('submit',async e=>{
  e.preventDefault();if(sending)return;
  const text=message.value.trim();
  if(!text){label(status,'Escribe un mensaje antes de enviarlo.');message.focus();return;}
  const kind=form.querySelector('input:checked').value;
  const version=generation;sending=true;$('feedbackFields').disabled=true;open.disabled=true;
  label(status,'Enviando…');
  try{
   token=token||crypto.randomUUID();
   if(await api('send',{p_kind:kind,p_message:text,p_request:token})!==true)throw Error('not-saved');
   if(version!==generation)return;
   form.reset();token='';show(false);
   label(status,'Gracias. Tu mensaje llegó al propietario del local.');
   open.focus();
  }catch{if(version===generation)label(status,'No pudimos confirmar el envío. Vuelve a intentarlo en un minuto.');}
  finally{if(version===generation){sending=false;$('feedbackFields').disabled=false;open.disabled=false;}}
 });
})();
