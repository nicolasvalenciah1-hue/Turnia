'use strict';
(() => {
  const esc=window.TurniaMenu.escape;
  const fields=[
    ['responsible','Persona o entidad responsable del restaurante',160],
    ['email','Correo para solicitudes de privacidad',254],
    ['retention','Cuánto tiempo guardarán los datos y cómo los eliminarán',800],
    ['requests','Cómo atenderán solicitudes de acceso, corrección o eliminación',800],
    ['providers','Proveedores, ubicación y transferencias de datos',800],
    ['minors','Cómo gestionarán los datos de menores',800]
  ];
  const checks=[
    ['menu','Carta publicada'],['tables','Mesas y salones habilitados'],['hours','Horario de reservas configurado y activo'],
    ['bookingNotice','Enlace y versión del aviso de reservas'],['clubNotice','Enlace y versión del aviso del club'],
    ['bookingCaptcha','Clave pública de Turnstile para reservas'],['clubCaptcha','Clave pública de Turnstile para el club'],
    ['budget','Límites de envío configurados']
  ];
  const switches=[['requests','Solicitudes web'],['bookingMail','Correos de reservas'],['club','Inscripción al club'],['promos','Promociones'],['coupons','Emisión de cupones']];
  function create({root,rpc,onSessionError=()=>{}}){
    const section=root.closest('details');
    let ctx={},generation=0,data=null,busy=false,dirty=false,purpose='booking';
    const current=v=>generation===v && ctx.allowed;
    function reset(){
      generation++;busy=false;data=null;dirty=false;purpose='booking';ctx={};section.open=false;root.replaceChildren();
    }
    function setContext(next){
      if(next.rid!==ctx.rid||next.userId!==ctx.userId||!next.allowed)reset();
      ctx=next;
    }
    function row([key,label],enabled){
      const value=data.checks[key];
      const status=typeof value!=='boolean'?'Sin verificar':enabled?(value?'Activo':'En pausa'):(value?'Configurado':'Pendiente');
      return '<li><span>'+label+'</span><strong class="'+(value===true?'configured':'pending')+'">'+status+'</strong></li>';
    }
    function body(){
      const form=root.querySelector('form');
      return Object.fromEntries(fields.map(([key])=>[key,form.elements.namedItem(key).value.trim()]));
    }
    function preview(){
      const doc=body();
      const booking=purpose==='booking';
      const lines=[
        'BORRADOR PRIVADO · '+ctx.name,
        'Versión interna '+(dirty?'sin guardar':data.revision||'inicial'),
        '', booking?'Reservas':'Club de beneficios',
        booking?'Usamos tu nombre, correo, fecha, hora y número de personas para gestionar la solicitud y enviarte avisos de tu reserva. Verificar tu correo permite revisar la solicitud. Tu mesa se confirma cuando el restaurante la acepta. Solicitar una reserva no te inscribe en promociones.':
        'La inscripción es opcional. Si la confirmas, usaremos tu nombre y correo para enviarte novedades y beneficios. Puedes indicar el día y mes de tu cumpleaños para recibir promociones. Puedes darte de baja desde cada correo sin cancelar tus reservas.',
        '', 'Información del restaurante'
      ];
      for(const [key,label] of fields)lines.push(label+'\n'+(doc[key]||'[Por completar]')+'\n');
      lines.push('Documento interno para revisión. Guardar este texto no cambia los avisos públicos ni activa los formularios.');
      root.querySelector('[data-preview]').textContent=lines.join('\n');
      root.querySelector('[data-copy]').textContent=booking?'Copiar aviso de reservas':'Copiar aviso del club';
      const pending=fields.filter(([key])=>!doc[key]).length;
      root.querySelector('[data-count]').textContent=pending?pending+(pending===1?' campo por completar':' campos por completar'):'Campos completos. Falta revisar el contenido.';
    }
    function render(){
      const editor=data.editable===true;
      const draft=data.draft||{};
      root.innerHTML='<div class="launch-head"><h3>Estado de '+esc(ctx.name)+'</h3><button type="button" class="secondary" data-refresh>Actualizar</button></div>'+
        '<p>Los estados reflejan la configuración guardada. Verifica aparte el dominio, el remitente y la entrega de correos.</p>'+
        '<ul class="launch-checks">'+checks.map(c=>row(c,false)).join('')+'</ul>'+
        '<h3>Controles de apertura</h3><ul class="launch-checks">'+switches.map(c=>row(c,true)).join('')+'</ul>'+
        (editor?'<h3>Avisos de privacidad</h3><p>Los dos avisos comparten los datos del restaurante. Solo la cuenta propietaria puede leer y guardar el borrador. No incluyas datos de clientes ni contraseñas.</p>'+
          '<form autocomplete="off"><fieldset><div class="launch-fields">'+fields.map(([key,label,max],i)=>{
            const attr=' name="'+key+'" maxlength="'+max+'"';
            return '<label>'+label+(i<2?'<input type="'+(i===1?'email':'text')+'"'+attr+' value="'+esc(draft[key])+'">':'<textarea rows="4"'+attr+'>'+esc(draft[key])+'</textarea>')+'</label>';
          }).join('')+'</div><p data-count></p><div class="launch-actions"><button type="submit">Guardar borrador</button>'+
          '</div></fieldset></form>'+
          '<div class="launch-actions notice-actions"><label>Aviso para revisar<select data-purpose><option value="booking">Reservas</option><option value="club">Club de beneficios</option></select></label>'+
          '<button type="button" class="secondary" data-copy>Copiar aviso</button></div>'+
          '<p role="status" aria-live="polite" data-feedback></p>'+
          '<details><summary>Vista previa del borrador</summary><div tabindex="0" data-preview></div></details>':
          '<p class="notice">El borrador está reservado a la cuenta propietaria del restaurante.</p>');
      if(editor){
        root.querySelector('[data-feedback]').textContent=data.revision?'Versión interna '+data.revision+' · '+new Date(data.updated).toLocaleString('es-CL',{timeZone:'America/Santiago'}):'Aún no hay versiones guardadas.';
        root.querySelector('[data-purpose]').value=purpose;
        preview();
      }
    }
    async function load(){
      if(!ctx.allowed||!ctx.rid||busy||!section.open)return;
      if(dirty&&!window.confirm('¿Descartar los cambios sin guardar y cargar la última versión?'))return;
      const v=++generation;busy=true;dirty=false;data=null;
      root.innerHTML='<p role="status">Consultando el estado del restaurante…</p>';
      try{
        const result=await rpc('turnia_opening_review',{p_restaurant:ctx.rid});
        if(!current(v))return;
        if(!result?.checks||!Number.isInteger(result.revision)||typeof result.editable!=='boolean')throw Error('invalid');
        data=result;render();
      }catch(e){
        if(!current(v))return;
        data=null;
        root.innerHTML='<p role="status">No se pudo consultar el estado de este restaurante.</p><button type="button" data-refresh>Reintentar</button>';
        onSessionError(e);
      }finally{if(current(v))busy=false;}
    }
    section.addEventListener('toggle',()=>{if(section.open&&!dirty)void load();});
    root.addEventListener('input',event=>{
      if(!busy&&data?.editable&&event.target.closest('form')){
        dirty=true;preview();root.querySelector('[data-feedback]').textContent='Cambios sin guardar.';
      }
    });
    root.addEventListener('change',event=>{
      if(!ctx.allowed||!data?.editable||!event.target.matches('[data-purpose]'))return;
      purpose=event.target.value==='club'?'club':'booking';
      preview();
    });
    root.addEventListener('click',async event=>{
      if(!ctx.allowed||busy)return;
      if(event.target.closest('[data-refresh]')){void load();return;}
      if(!data?.editable||!event.target.closest('[data-copy]'))return;
      const v=generation,selected=purpose;
      const box=root.querySelector('[data-preview]');
      try{
        await navigator.clipboard.writeText(box.textContent);
        if(current(v)&&selected===purpose)root.querySelector('[data-feedback]').textContent='Aviso '+(selected==='booking'?'de reservas':'del club')+' copiado para revisión privada.'+(dirty?' Hay cambios sin guardar.':'');
      }catch{
        if(!current(v)||selected!==purpose)return;
        box.parentElement.open=true;box.focus();
        root.querySelector('[data-feedback]').textContent='Selecciona y copia el texto de la vista previa.';
      }
    });
    root.addEventListener('submit',async event=>{
      event.preventDefault();
      const form=event.target;
      if(!ctx.allowed||busy||!data?.editable||!form.reportValidity())return;
      const doc=body(),feedback=root.querySelector('[data-feedback]');
      if(doc.email&&!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(doc.email)){feedback.textContent='Revisa el correo de contacto.';return;}
      const v=++generation;
      busy=true;form.querySelector('fieldset').disabled=true;
      feedback.textContent='Guardando borrador…';
      try{
        const saved=await rpc('turnia_save_privacy_draft',{p_restaurant:ctx.rid,p_revision:data.revision,p_document:doc});
        if(!current(v))return;
        if(!Number.isInteger(saved?.revision)||saved.revision<=data.revision)throw Error('invalid');
        data={...data,revision:saved.revision,updated:saved.updated,draft:doc};dirty=false;
        preview();feedback.textContent='Versión '+saved.revision+' guardada. El aviso sigue siendo privado.';
      }catch(e){
        if(!current(v))return;
        dirty=true;preview();
        feedback.textContent=e?.code==='PT409'?'Otra sesión guardó una nueva versión. Copia tus cambios antes de actualizar.':'No se pudo guardar el borrador. Conservamos el texto en esta pantalla.';
        onSessionError(e);
      }finally{
        if(current(v)){busy=false;form.querySelector('fieldset').disabled=false;}
      }
    });
    return {setContext,reset};
  }
  window.TurniaOpeningReview={create};
})();
