'use strict';
(()=>{
 const $=id=>document.getElementById(id);
 const steps=[
   ['Cliente','Carta y QR','Abre la carta sin iniciar sesión. Deben aparecer seis productos y quedar cinco al activar el filtro de disponibles. Comprueba que puedes volver a verlos todos.'],
   ['Propietario','Agenda de mesas','En Reservas, elige el 23 de diciembre de 2026. A las 19:00 debe aparecer una reserva confirmada para cuatro personas en la Mesa 2.'],
   ['Propietario','Nueva reserva','Pulsa Nueva reserva, escribe «Ensayo» y marca solo la Mesa 1. Para cuatro personas deben faltar dos cupos. Pulsa Actualizar dentro de la agenda y verifica que el nombre siga ahí. Cancela sin guardar.'],
   ['Garzón','Mis propinas','Cierra sesión e ingresa como garzón. El 21 de diciembre de 2026 deben figurar $49.834 del reparto y $20.000 adicionales. Comprueba el total de $69.834 y que no puedes administrar la carta ni ver el reparto de tus compañeros.']
 ];
 const names={todo:'Pendiente',ok:'Funciona',fail:'Falló'};
 const key='turnia.piloto.olivo.20261222.1';
 const blank=()=>({device:'',results:steps.map(()=>'todo')});
 let state=blank();
 try{
   const saved=JSON.parse(sessionStorage.getItem(key));
   if(saved&&Array.isArray(saved.results)&&saved.results.length===steps.length&&
     saved.results.every(a=>typeof a==='string'&&Object.hasOwn(names,a))&&
     Array.from($('device').options).some(o=>o.value===saved.device))state=saved;
 }catch{}
 const menuCode=new URLSearchParams(location.hash.slice(1)).get('c');
 if(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(menuCode||'')){
   const link=new URL('carta.html',location.href);link.searchParams.set('c',menuCode);
   $('menu').href=link.href;$('menu').hidden=false;
   if(window.qrcode){
     const qr=window.qrcode(0,'M');qr.addData(link.href);qr.make();
     $('qr').innerHTML=qr.createSvgTag({cellSize:5,margin:20});
     $('qr').querySelector('svg').setAttribute('aria-label','QR de la carta del piloto');
     $('scan').hidden=false;
   }
 }
 function render(){
   const done=state.results.filter(x=>x!=='todo').length,good=state.results.filter(x=>x==='ok').length;
   $('progressText').textContent=done+' de '+steps.length+' revisados';
   $('progress').value=done;$('passed').textContent=good+' correctos';
   $('device').value=state.device;
   for(const [i,result] of state.results.entries())$('choice-'+i+'-'+result).checked=true;
   $('report').textContent=['Turnia · Olivo · Prueba manual',state.device||'Equipo sin indicar',
     ...steps.map(([,title],i)=>title+' · '+names[state.results[i]]),
     'Pendientes · '+(steps.length-done)+'    Fallos · '+(done-good)].join('\n');
   $('feedback').textContent='';
 }
 function save(){
   try{sessionStorage.setItem(key,JSON.stringify(state));}
   catch{$('storage').textContent='El navegador bloqueó el almacenamiento. Copia el resultado antes de recargar.';}
   render();
 }
 steps.forEach(([role,title,description],i)=>{
   const item=document.createElement('article');
   item.innerHTML='<div class="title"><h2></h2><span class="tag"></span></div><p></p><fieldset><legend></legend></fieldset>';
   item.querySelector('h2').textContent=(i+1)+'. '+title;item.querySelector('.tag').textContent=role;
   item.querySelector('p').textContent=description;item.querySelector('legend').textContent=title;
   for(const [value,name] of Object.entries(names)){
     const label=document.createElement('label'),radio=document.createElement('input'),text=document.createElement('span');
     radio.type='radio';radio.name='step-'+i;radio.value=value;radio.id='choice-'+i+'-'+value;
     radio.addEventListener('change',()=>{if(radio.checked){state.results[i]=value;save();}});
     text.textContent=name;text.className='choice';label.append(radio,text);item.querySelector('fieldset').append(label);
   }
   $('steps').append(item);
 });
 $('device').onchange=()=>{state.device=$('device').value;save();};
 $('reset').onclick=()=>{
   if(!window.confirm('¿Borrar los resultados de esta prueba?'))return;
   state=blank();save();
 };
 $('copy').onclick=async()=>{
   const output=$('report');
   try{await navigator.clipboard.writeText(output.textContent);$('feedback').textContent='Resultado copiado.';}
   catch{
     output.focus();const r=document.createRange();r.selectNodeContents(output);
     const selection=window.getSelection();selection.removeAllRanges();selection.addRange(r);
     $('feedback').textContent='Selecciona Copiar en el menú del navegador.';
   }
 };
 render();
})();
