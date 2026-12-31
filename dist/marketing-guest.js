'use strict';
(() => {
 const L=window.TurniaLang;
 const label=(node,key)=>{if(L)L.set(node,key);else node.textContent=key;};
 const $=id=>document.getElementById(id), code=new URL(location.href).searchParams.get('c');
 const base='https://kfaolqnrqlypoyzkejlt.supabase.co',key='sb_publishable_uT_FeTqwfX8AhkUtgmo--Q_bemTQkwP';
 let identity='',cfg=null,token='',widget=null,version=0,skipped=false,complete=false,busy=false;
 const form=$('marketingForm'), club=$('marketingClub'), status=$('marketingStatus');
 for(let i=0;i<12;i++){const o=document.createElement('option');o.value=String(i+1);o.textContent=new Intl.DateTimeFormat('es-CL',{month:'long',timeZone:'UTC'}).format(new Date(Date.UTC(2020,i,1)));$('marketingMonth').append(o);}
 function sync(){ $('marketingSubmit').disabled=busy||!cfg||!token||!$('marketingConsent').checked; }
 function close(){club.hidden=true;$('marketingReopen').hidden=!cfg||complete;}
 function removeCaptcha(){widget?.remove();widget=null;token='';sync();}
 const local=()=>cfg?.notice?.purpose==='club';
 function verify(){
  if(!widget&&cfg)widget=window.TurniaVerification.create('marketingCaptcha',cfg.captcha_site_key,local()?'club_join':'marketing_signup',t=>{token=t;sync();});
 }
 function open(){
  if(!cfg||complete)return;
  club.hidden=false;$('marketingReopen').hidden=true;
  if(!local()||$('marketingConsent').checked)verify();
 }
 function clear(){identity='';cfg=null;token='';complete=false;form.hidden=false;label($('marketingSkip'),'Ver carta sin registrarme');$('marketingPrivacy').removeAttribute('href');$('marketingConsentText').textContent='';removeCaptcha();form.reset();label(status,'');close();sync();}
 function renderLabels(){
  if(!cfg)return;
  const title=L?.locale==='en'?'Join the '+identity+' club':L?.locale==='pt'?'Acessar o clube '+identity:'Acceder al club '+identity;
  $('marketingTitle').textContent=title;
  $('marketingReopen').textContent=title;
  label($('marketingIntro'),local()?'Es opcional. Deja tu nombre, tu correo o ambos.':'Regístrate para recibir novedades y beneficios del restaurante.');
  // Translate only the known notice. Always send the unchanged server snapshot.
  const notice=cfg.notice,consent=$('marketingConsentText');
  const known='Acepto que '+identity+' guarde los datos que elijo compartir para mi inscripción en su club. No me suscribe a correos promocionales.';
  const locale=local()&&notice.text===known?L?.locale:'es';
  consent.lang=locale==='pt'?'pt-BR':locale==='en'?'en':'es-CL';
  consent.textContent=locale==='en'?'I agree that '+identity+' may store the details I choose to share to join its club. This does not subscribe me to promotional emails.':locale==='pt'?'Autorizo '+identity+' a guardar os dados que escolhi compartilhar para meu cadastro no clube. Isso não me inscreve para receber e-mails promocionais.':notice.text;
 }
 window.addEventListener('turnia:language',renderLabels);
 async function ready(e){
  const n=++version;
  try{
   const config=endpoint=>fetch(base+'/rest/v1/rpc/'+endpoint,{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_code:code}),credentials:'omit',cache:'no-store',signal:AbortSignal.timeout(8000)});
   let response=await config('turnia_marketing_config');
   if(!response.ok)throw Error('config');let next=await response.json();if(n!==version)return;
   let purpose='marketing';
   if(next===null){
    response=await config('turnia_menu_club_config');
    if(!response.ok)throw Error('config');next=await response.json();if(n!==version)return;
    purpose='club';
   }
   if(!next||typeof next.consent_version!=='string'||!next.consent_version.trim()||typeof next.captcha_site_key!=='string'||!next.captcha_site_key){clear();return;}
   const notice=next.notice;
   if(notice?.purpose!==purpose||notice.restaurant!==String(e.detail.name)||notice.code!==code.toLowerCase()||
      notice.url!==next.privacy_url||notice.version!==next.consent_version||typeof notice.text!=='string'||!notice.text.trim()){clear();return;}
   const url=new URL(next.privacy_url);if(url.protocol!=='https:'||url.username||url.password)throw Error('privacy');
   if(cfg&&(identity!==String(e.detail.name)||cfg.consent_version!==next.consent_version||cfg.captcha_site_key!==next.captcha_site_key||cfg.privacy_url!==next.privacy_url||cfg.notice.text!==notice.text))clear();
   if(!cfg){cfg=next;clearConsent();}identity=String(e.detail.name);
   renderLabels();
   $('marketingName').required=$('marketingEmail').required=!local();
   $('marketingPrivacy').href=url.href;
   if(!complete){if(skipped)close();else void open();}sync();
  }catch{if(n===version)clear();}
 }
 $('marketingSkip').onclick=()=>{skipped=true;form.reset();label(status,'');close();$('menuFilters').focus();removeCaptcha();};
 $('marketingReopen').onclick=()=>{skipped=false;void open();$('marketingName').focus();};
 // A restored form is not a new decision to join this restaurant's club.
 function clearConsent(){ $('marketingConsent').checked=false;sync(); }
 window.addEventListener('pagehide',()=>{clearConsent();removeCaptcha();});
 window.addEventListener('pageshow',e=>{if(e.persisted){clearConsent();if(!club.hidden)open();}});
 $('marketingConsent').onchange=()=>{if(local()&&$('marketingConsent').checked)verify();sync();};
 form.onsubmit=async e=>{
  e.preventDefault();if(busy||club.hidden||complete||!cfg||!token||!form.reportValidity()||!$('marketingConsent').checked)return;
  if(!$('marketingName').value.trim()&&(!local()||!$('marketingEmail').value.trim())){label(status,local()?'Escribe tu nombre o correo, o sigue sin registrarte.':'Indica tu nombre para unirte al club.');$('marketingName').focus();return;}
  const day=$('marketingDay').value,month=$('marketingMonth').value;
  const d=day?Number(day):null,m=month?Number(month):null;
  if((d===null)!==(m===null)||(m!==null&&(!Number.isInteger(d)||!Number.isInteger(m)||m<1||m>12||d<1||d>[31,29,31,30,31,30,31,31,30,31,30,31][m-1]))){label(status,'Ingresa un cumpleaños válido o deja ambos campos vacíos.');return;}
  const active=cfg;
  const fields=form.querySelectorAll('input,select');
  fields.forEach(el=>el.disabled=true);
  busy=true;sync();label(status,'Procesando solicitud…');
  try{
   const response=await fetch(base+'/functions/v1/turnia-marketing-signup'+(local()?'?club=join':''),{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({code,name:$('marketingName').value.trim(),email:$('marketingEmail').value.trim(),month:m,day:d,consent:true,notice:cfg.notice,version:cfg.consent_version,captcha:token}),credentials:'omit',cache:'no-store',signal:AbortSignal.timeout(15000)});
   if(response.status===429&&cfg===active){label(status,'Intenta de nuevo en un minuto o sigue a la carta.');return;}
   if(response.status===412&&cfg===active){
    clearConsent();form.reset();form.hidden=true;complete=true;label($('marketingSkip'),'Continuar viendo la carta');
    label(status,'El aviso de privacidad cambió. Recarga la carta para revisarlo antes de inscribirte.');
    return;
   }
   if(response.status!==202||(await response.json())?.ok!==true)throw Error('signup');
   if(cfg!==active)return;
   complete=true;form.reset();form.hidden=true;label($('marketingSkip'),'Continuar viendo la carta');label(status,local()?'Tu inscripción quedó registrada. Ya puedes ver la carta.':'Solicitud recibida. Si corresponde, recibirás un correo para confirmar. Si ya tienes un enlace vigente, puedes usarlo. Revisa también spam.');status.tabIndex=-1;if(!club.hidden)status.focus();else close();
  }catch{if(cfg===active)label(status,'No pudimos procesar la solicitud. Intenta nuevamente o continúa viendo la carta.');}
  finally{fields.forEach(el=>el.disabled=false);busy=false;if(cfg===active){if(complete||club.hidden)removeCaptcha();else widget?.reset();}sync();}
 };
 window.addEventListener('turnia:menu-ready',ready);
 window.addEventListener('turnia:menu-unavailable',()=>{version++;clear();});
})();
