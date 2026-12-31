'use strict';
(()=>{
 let loader;
 function load(){
  if(typeof window.turnstile?.render==='function')return Promise.resolve();
  if(loader)return loader;
  loader=new Promise((resolve,reject)=>{
   const script=document.createElement('script');
   const timer=setTimeout(fail,12000);
   function fail(){
    clearTimeout(timer);script.onerror=script.onload=null;script.remove();loader=null;
    reject(Error('verification unavailable'));
   }
   script.src='https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
   script.async=true;script.onerror=fail;
   script.onload=()=>{
    if(typeof window.turnstile?.render!=='function'){fail();return;}
    clearTimeout(timer);loader=null;resolve();
   };
   document.head.append(script);
  });
  return loader;
 }
 function create(id,sitekey,action,update,onState){
  const host=document.getElementById(id);
  let version=0,widget,timeout,disposed=false;
  const status=document.createElement('p'),retry=document.createElement('button');
  status.setAttribute('role','status');status.setAttribute('aria-live','polite');
  const label=(node,key)=>{if(window.TurniaLang)window.TurniaLang.set(node,key);else node.textContent=key;};
  retry.type='button';label(retry,'Reintentar verificación');retry.hidden=true;
  retry.className='menu-retry';retry.dataset.verify=action;
  host.after(status,retry);
  function release(){
   version++;clearTimeout(timeout);
   if(widget!==undefined){try{window.turnstile.remove(widget);}catch{}widget=undefined;}
   host.replaceChildren();
  }
  function show(message,canRetry){
   status.hidden=!message;label(status,message);retry.hidden=!canRetry;
  }
  async function start(){
   if(disposed)return;
   release();update('');show('Verificando…',false);onState?.('checking');
   const v=version;
   function fail(message='No pudimos completar la verificación.'){
    if(disposed||version!==v)return;
    clearTimeout(timeout);version++;update('');show(message,true);onState?.('failed');
   }
   try{
    if(!sitekey?.trim())throw Error('missing site key');
    if(typeof window.turnstile?.render!=='function')await load();
    if(disposed||version!==v)return;
    timeout=setTimeout(()=>fail('La verificación tardó demasiado.'),90000);
    widget=window.turnstile.render('#'+id,{
     ...(window.TurniaLang?{language:window.TurniaLang.locale==='es'?'es':window.TurniaLang.localeName()}:{}),
     sitekey,action,size:host.clientWidth<305?'compact':'normal',retry:'never',
     'refresh-expired':'manual','refresh-timeout':'manual',
     callback:value=>{
      if(disposed||v!==version)return;
      if(typeof value!=='string'||!value.trim()||value.length>2048){fail();return;}
      clearTimeout(timeout);update(value);show('',false);
     },
     'expired-callback':()=>fail('La verificación venció. Vuelve a verificar para continuar.'),
     'timeout-callback':()=>fail('Se agotó el tiempo para verificar.'),
     'error-callback':code=>{
       const ref=typeof code==='string'||typeof code==='number'?String(code):'';
       const reason={
         '110100':'Cloudflare no reconoce la clave pública.',
         '110110':'Cloudflare no encontró la clave pública.',
         '110200':'Cloudflare no tiene autorizado este dominio.',
         '110600':'Se agotó el tiempo de verificación.',
         '110620':'Se agotó el tiempo de interacción.',
         '200500':'No se pudo cargar el cuadro de Cloudflare.',
         '400021':'La configuración regional del widget no coincide con la de la clave.'
       };
       const message=Object.hasOwn(reason,ref)?reason[ref]:'Cloudflare no pudo completar la verificación.';
       fail(message+(/^\d{6}$/.test(ref)?' Código '+ref+'.':''));
       return true;
     },
     'unsupported-callback':()=>fail('Este navegador no admite la verificación. Prueba con otro navegador.')
    });
   }catch{fail('No se pudo cargar la verificación. Revisa tu conexión.');}
  }
  function remove(){
   disposed=true;release();update('');retry.remove();status.remove();
  }
  retry.onclick=()=>void start();
  void start();
  return {reset:start,remove};
 }
 window.TurniaVerification={create};
})();
