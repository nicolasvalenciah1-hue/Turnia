'use strict';
(() => {
 const M=window.TurniaMenu, esc=M.escape;
 // Keep a four-module white margin and integer pixels in every download.
 function makeQR(url){
  if(!window.qrcode||!url)throw Error('No se pudo generar el QR. Recarga Turnia.');
  const qr=window.qrcode(0,'M');qr.addData(url);qr.make();return qr;
 }
 function renderQR(url,published){
  const qr=makeQR(url),count=qr.getModuleCount(),modules=count+8;
  const scale=Math.floor((published?900:1600)/modules),size=modules*scale;
  const canvas=document.createElement('canvas');
  canvas.width=published?1200:size;canvas.height=published?1600:size;
  const ctx=canvas.getContext('2d');
  if(!ctx)throw Error('No pudimos crear la imagen. Descarga el QR en SVG.');
  const left=Math.floor((canvas.width-size)/2),top=published?Math.floor(880-size/2):0;
  if(published){
   const accent=/^#[0-9a-f]{6}$/i.test(published.accent)?published.accent:'#167566';
   ctx.fillStyle='#f8f6ed';ctx.fillRect(0,0,1200,1600);
   ctx.fillStyle=accent;ctx.fillRect(0,0,1200,32);
   ctx.strokeStyle='#183f36';ctx.lineWidth=3;ctx.strokeRect(48,78,1104,1468);
   ctx.textAlign='center';ctx.fillStyle='#183f36';
   ctx.font='bold 33px sans-serif';ctx.fillText('C A R T A   D I G I T A L',600,185);
   const name=published.name.trim().replace(/\s+/g,' ');
   let font=94;
   do{ctx.font='bold '+font+'px Georgia, serif';font-=2;}while(ctx.measureText(name).width>960&&font>=40);
   const lines=[name];
   if(ctx.measureText(name).width>960){
    const chars=Array.from(name),mid=Math.floor(chars.length/2);
    let split=mid;
    for(let delta=0;delta<=mid/3;delta++){
     if(chars[mid+delta]===' '){split=mid+delta;break;}
     if(chars[mid-delta]===' '){split=mid-delta;break;}
    }
    lines.splice(0,1,chars.slice(0,split).join('').trim(),chars.slice(split).join('').trim());
   }
   lines.forEach((line,i)=>ctx.fillText(line,600,lines.length===1?333:295+i*63,960));
   ctx.fillStyle=accent;ctx.fillRect(535,394,130,8);
   ctx.fillStyle='#183f36';ctx.font='bold 50px sans-serif';ctx.fillText('Escanea para ver la carta',600,1414,985);
   ctx.font='30px sans-serif';ctx.fillText('T U R N I A    ·    Cada turno cuenta',600,1494);
   canvas.setAttribute('role','img');canvas.setAttribute('aria-label','Tarjeta con QR de la carta publicada de '+name);
  }
  ctx.fillStyle='#fff';ctx.fillRect(left,top,size,size);ctx.fillStyle='#000';
  for(let row=0;row<count;row++)for(let col=0;col<count;col++){
   if(qr.isDark(row,col))ctx.fillRect(left+(col+4)*scale,top+(row+4)*scale,scale,scale);
  }
  return canvas;
 }
 function downloadQR(href,filename){
  if(!href||href==='data:,')throw Error('No se pudo descargar la imagen. Prueba con el formato SVG.');
  const a=document.createElement('a');a.href=href;a.download=filename;
  document.body.append(a);a.click();a.remove();
 }
 function create({root,rpc,storage,errorText=e=>e.message,onSessionError=()=>{}}){
  let context={allowed:false},generation=0,loaded=false,busy=false,dirty=false,doc=null,state=null,status='',tone='';
  const key=c=>[c.rid,c.userId,c.allowed,c.owner].join('|');
  const current=(version,rid)=>generation===version&&context.allowed&&context.rid===rid;
  const publicURL=()=>{if(!state?.public_code)return '';const u=new URL('carta.html',location.href);u.searchParams.set('c',state.public_code);return u.href;};
  function reset(){generation++;loaded=false;busy=false;dirty=false;doc=null;state=null;status='';root.innerHTML='';}
  function setContext(next){if(key(next)!==key(context)){reset();context=next;if(!root.classList.contains('hide'))void open();}else context=next;}
  function message(text,kind='info'){status=text;tone=kind;const el=root.querySelector('#menuAdminStatus');if(el){el.textContent=text;el.className='notice '+kind+' menu-form-status';}}
  function flags(){root.querySelectorAll('fieldset').forEach(f=>f.disabled=busy||!context.allowed);
   const chip=root.querySelector('#menuEditorState');if(chip)chip.textContent=dirty?'Cambios sin guardar':state?.published?(state.has_draft_changes?'Publicado · hay un borrador nuevo':'Carta publicada'):'Borrador privado';
  }
  function changed(){dirty=true;message('Tienes cambios sin guardar. Guarda el borrador o publica cuando esté listo.');flags();}
  function imageControl(value,cat='',item='',logo=false){return `${value?`<img class="menu-photo-preview" src="${esc(M.imageURL(value))}" alt="${logo?'Logo':'Foto del producto'}"><button type="button" class="ghost small" data-menu-action="remove-image" data-cat="${cat}" data-item="${item}" data-logo="${logo}">Quitar imagen</button>`:''}<label class="menu-file">${logo?'Subir logo':'Subir fotografía'}<input type="file" accept="image/jpeg,image/png,image/webp" data-upload="${logo?'logo':'item'}" data-cat="${cat}" data-item="${item}"></label>`;}
  function subcategoryEditor(c){
   return `<div class="menu-subcategory-editor"><p class="state-text">Subcategorías opcionales. Los productos sin subcategoría aparecen primero. Quitar una subcategoría conserva sus productos.</p>${(c.subcategories||[]).map((sub,n)=>`<div class="menu-subcategory-row"><label>Subcategoría ${n+1}<input data-menu-field="name" data-cat="${c.id}" data-sub="${sub.id}" value="${esc(sub.name)}" maxlength="70"></label><div class="menu-actions-small"><button type="button" class="ghost small" data-menu-action="subcategory-up" data-cat="${c.id}" data-sub="${sub.id}" aria-label="Subir subcategoría" ${n===0?'disabled':''}>↑</button><button type="button" class="ghost small" data-menu-action="subcategory-down" data-cat="${c.id}" data-sub="${sub.id}" aria-label="Bajar subcategoría" ${n===c.subcategories.length-1?'disabled':''}>↓</button><button type="button" class="danger small" data-menu-action="remove-subcategory" data-cat="${c.id}" data-sub="${sub.id}">Quitar subcategoría</button></div></div>`).join('')}<button type="button" class="secondary small" data-menu-action="add-subcategory" data-cat="${c.id}">+ Subcategoría</button></div>`;
  }
  function subcategorySelect(c,i){
   if(!c.subcategories?.length)return '';
   return `<div class="full"><label for="subcategory-${i.id}">Subcategoría del producto</label><select id="subcategory-${i.id}" data-menu-field="subcategory_id" data-cat="${c.id}" data-item="${i.id}"><option value="">Sin subcategoría</option>${c.subcategories.map(sub=>`<option value="${sub.id}" ${sub.id===i.subcategory_id?'selected':''}>${esc(sub.name)}</option>`).join('')}</select></div>`;
  }
  const categoryLabel=c=>c.name+(c.visible?'':' (oculta)');
  function moveControl(c,i){
   if(doc.categories.length<2)return '';
   return `<div class="full"><label for="move-${i.id}">Mover a otra categoría</label><select id="move-${i.id}" data-menu-move="${i.id}" aria-describedby="move-help-${i.id}"><option value="">Elige una categoría</option>${doc.categories.filter(dest=>dest.id!==c.id).map(dest=>`<option value="${dest.id}">${esc(categoryLabel(dest))}</option>`).join('')}</select><p id="move-help-${i.id}" class="state-text">Conserva los datos del producto y queda sin subcategoría en el destino. Se aplica a la carta pública al publicar.</p><button type="button" class="secondary small" data-menu-action="move-item" data-cat="${c.id}" data-item="${i.id}">Mover producto</button></div>`;
  }
  function paint(){
   if(!context.allowed){root.innerHTML='';return;}
   if(!doc){root.innerHTML='<div class="panel"><h1>Carta digital</h1><p id="menuAdminStatus" class="notice" role="status"></p><button type="button" data-menu-action="reload" class="secondary">Volver a cargar</button></div>';message(status||'Cargando tu carta…',tone);return;}
   root.classList.add('menu-admin');
   root.innerHTML=`<div class="page-heading"><div><p class="eyebrow">TU RESTAURANTE, A LA VISTA</p><h1>Carta digital</h1><p class="muted">Prepara tu carta y compártela con un solo QR.</p></div><span id="menuEditorState" class="menu-status-chip"></span></div>
   <p id="menuAdminStatus" class="notice menu-form-status" role="status" aria-live="polite"></p>
   ${context.owner?'<details class="panel menu-inbox" id="menuClub"></details><details class="panel menu-inbox" id="menuInbox"></details>':""}
   <div class="menu-editor-layout"><div><fieldset><div class="panel"><h2>La identidad de tu carta</h2>
   <label for="menuName">Nombre público del restaurante</label><input id="menuName" data-menu-field="name" value="${esc(doc.name)}" maxlength="80" required>
   <label for="menuIntro" class="spaced">Mensaje de bienvenida</label><textarea id="menuIntro" data-menu-field="intro" maxlength="500" rows="2" placeholder="Unas palabras para recibir a tus clientes">${esc(doc.intro)}</textarea>
   <div class="grid two spaced"><div><label for="menuAccent">Color de la carta</label><input id="menuAccent" class="menu-color-input" type="color" data-menu-field="accent" value="${esc(doc.accent)}"></div><div>${imageControl(doc.logo,'','',true)}</div></div>
   <p class="state-text">Sube JPG, PNG o WebP de hasta 5 MB. Las imágenes de la carta son públicas; utiliza solo fotos y logos que puedas compartir.</p>
   <label for="menuFooter">Nota al pie</label><textarea id="menuFooter" data-menu-field="footer" maxlength="300" rows="2" placeholder="Por ejemplo, información del servicio">${esc(doc.footer)}</textarea></div>
   <div class="panel"><div class="panel-heading"><div><h2>Categorías y productos</h2><p class="muted">Organiza el orden en que tus clientes verán la carta.</p></div><button type="button" class="secondary small" data-menu-action="add-category">+ Categoría</button></div>
   ${doc.categories.length?'':'<p class="empty">Comienza con una categoría, como Entradas, Fondos o Bebidas.</p>'}
   ${doc.categories.map((c,ci)=>`<section class="menu-category-editor" data-category-editor="${c.id}"><div class="menu-editor-top"><input aria-label="Nombre de categoría ${ci+1}" data-menu-field="name" data-cat="${c.id}" value="${esc(c.name)}" maxlength="70"><div class="menu-actions-small"><button type="button" class="ghost" data-menu-action="category-up" data-cat="${c.id}" aria-label="Subir categoría" ${ci===0?'disabled':''}>↑</button><button type="button" class="ghost" data-menu-action="category-down" data-cat="${c.id}" aria-label="Bajar categoría" ${ci===doc.categories.length-1?'disabled':''}>↓</button><button type="button" class="danger small" data-menu-action="remove-category" data-cat="${c.id}">Eliminar</button></div></div>
   <label class="menu-checkline"><input type="checkbox" data-menu-field="visible" data-cat="${c.id}" ${c.visible?'checked':''}> Mostrar esta categoría</label>${subcategoryEditor(c)}
   ${c.items.map((i,ii)=>`<article class="menu-product-editor"><div class="menu-product-fields"><div><label for="name-${i.id}">Nombre del producto</label><input id="name-${i.id}" data-menu-field="name" data-cat="${c.id}" data-item="${i.id}" value="${esc(i.name)}" maxlength="100"></div><div><label for="price-${i.id}">Precio final (CLP)</label><input id="price-${i.id}" type="number" min="0" max="100000000" step="1" inputmode="numeric" data-menu-field="price" data-cat="${c.id}" data-item="${i.id}" value="${esc(i.price)}"></div><div class="full"><label for="description-${i.id}">Descripción</label><textarea id="description-${i.id}" rows="2" maxlength="500" data-menu-field="description" data-cat="${c.id}" data-item="${i.id}">${esc(i.description)}</textarea></div>${subcategorySelect(c,i)}${moveControl(c,i)}</div>
   <div class="grid two"><div><label class="menu-checkline"><input type="checkbox" data-menu-field="available" data-cat="${c.id}" data-item="${i.id}" ${i.available?'checked':''}> Disponible hoy</label><label class="menu-checkline"><input type="checkbox" data-menu-field="visible" data-cat="${c.id}" data-item="${i.id}" ${i.visible?'checked':''}> Visible en la carta</label></div><div>${imageControl(i.image,c.id,i.id)}</div></div><div class="menu-actions-small spaced"><button type="button" class="ghost small" data-menu-action="item-up" data-cat="${c.id}" data-item="${i.id}" aria-label="Subir producto" ${ii===0?'disabled':''}>↑</button><button type="button" class="ghost small" data-menu-action="item-down" data-cat="${c.id}" data-item="${i.id}" aria-label="Bajar producto" ${ii===c.items.length-1?'disabled':''}>↓</button><button type="button" class="danger small" data-menu-action="remove-item" data-cat="${c.id}" data-item="${i.id}">Eliminar producto</button></div></article>`).join('')}
   <button type="button" class="secondary small spaced" data-menu-action="add-item" data-cat="${c.id}">+ Producto</button></section>`).join('')}</div></fieldset></div>
   <aside class="panel menu-share"><h2>${state.published?'Tu carta está publicada':'Tu carta es privada'}</h2><p class="menu-publish-note">Guardar borrador conserva tus cambios en privado. Publicar actualiza lo que ven los clientes, incluidos precios y productos agotados.</p><fieldset><div class="menu-admin-actions"><button type="button" data-menu-action="save">Guardar borrador</button><button type="button" class="secondary" data-menu-action="preview">Vista previa</button><button type="button" data-menu-action="publish">Publicar carta</button></div>
   ${state?.published?'<button type="button" class="danger small spaced" data-menu-action="unpublish">Pausar carta pública</button>':''}
   <button type="button" class="ghost small spaced" data-menu-action="reload">Recargar versión guardada</button></fieldset>
   <div id="menuQR"></div>${publicURL()?`<a id="menuPublicLink" class="menu-link" href="${esc(publicURL())}" target="_blank" rel="noopener">${esc(publicURL())}</a><p class="state-text">${state.published?'Este enlace muestra la versión publicada.':'El enlace estará disponible para tus clientes cuando publiques la carta.'}</p><fieldset><div class="menu-admin-actions"><button type="button" class="secondary small" data-menu-action="copy">Copiar enlace</button>${state.published&&typeof navigator.share==='function'?'<button type="button" class="secondary small" data-menu-action="share">Compartir enlace</button>':''}
    <button type="button" class="secondary small" data-menu-action="png">Descargar QR en PNG</button>
    <button type="button" class="ghost small" data-menu-action="download">Descargar QR en SVG</button>
    ${state.published?'<button type="button" class="small" data-menu-action="card" aria-expanded="false" aria-controls="menuCardPreview">Tarjeta para la mesa</button>':''}
    </div><div id="menuCardPreview" hidden></div></fieldset>`:'<p class="state-text">Guarda el primer borrador para obtener tu enlace y QR permanentes.</p>'}
   <p class="menu-publish-note">El mismo QR sigue funcionando al cambiar productos, precios o el nombre de la carta.</p></aside></div>
   <section id="menuDraftPreview" class="menu-preview spaced" hidden aria-label="Vista previa privada"><p class="menu-eyebrow">VISTA PREVIA DEL BORRADOR</p><header id="menuPreviewHeader" class="menu-hero"></header><div id="menuPreviewItems"></div></section>`;
   const club=root.querySelector('#menuClub');if(club)window.TurniaMenuClub?.mount(club,{rpc,rid:context.rid,onSessionError});
   const inbox=root.querySelector('#menuInbox');if(inbox)window.TurniaMenuInbox?.mount(inbox,{rpc,rid:context.rid,onSessionError});
   if(publicURL()&&window.qrcode){const qr=makeQR(publicURL());root.querySelector('#menuQR').innerHTML=qr.createSvgTag({cellSize:5,margin:20,scalable:true,alt:'QR de tu carta digital'});}
   message(status,tone);flags();
  }
  async function open(){if(!context.allowed||loaded||busy)return;const version=generation,rid=context.rid;busy=true;status='Cargando tu carta…';paint();
   try{const result=await rpc('turnia_menu_admin',{p_restaurant:rid});if(!current(version,rid))return;
    if(!result||typeof result.revision!=='number')throw Error('La carta digital aún no está habilitada para este local.');
    state=result;doc=result.draft||M.blank(context.name);loaded=true;dirty=false;status='';
   }catch(e){if(!current(version,rid))return;onSessionError(e);status=/PGRST202|function.*not.*exist/i.test((e.code||'')+' '+e.message)?'La carta digital aún no está habilitada. Puedes seguir utilizando las demás funciones de Turnia.':errorText(e);tone='error';}
   finally{if(current(version,rid)){busy=false;paint();}}
  }
  function validate(){
   if(doc.name.trim().length<2)throw Error('Escribe el nombre del restaurante (mínimo 2 caracteres).');
   for(const c of doc.categories){if(!c.name.trim())throw Error('Escribe el nombre de cada categoría.');for(const sub of c.subcategories||[]){if(!sub.name.trim())throw Error('Escribe el nombre de cada subcategoría.');}for(const i of c.items){if(i.subcategory_id&&!(c.subcategories||[]).some(sub=>sub.id===i.subcategory_id))throw Error('Revisa la subcategoría de cada producto.');}for(const i of c.items){if(!i.name.trim()||!Number.isSafeInteger(i.price)||i.price<0||i.price>100000000)throw Error('Revisa los nombres y precios enteros de todos los productos.');}}
  }
  async function save(action){
   if(!context.allowed||!loaded||busy)return;if(action!=='unpublish')validate();
   if(action==='publish'&&!window.confirm('¿Publicar esta versión? Los clientes verán estos productos, precios y disponibilidad.'))return;
   if(action==='unpublish'&&!window.confirm('¿Pausar la carta? El QR mostrará que no está disponible hasta que la publiques nuevamente.'))return;
   if(action==='unpublish'&&dirty)throw Error('Guarda primero el borrador para conservar tus cambios antes de pausar la carta.');
   const version=generation,rid=context.rid;busy=true;flags();message('Guardando…');
   try{const result=await rpc('turnia_menu_save',{p_restaurant:rid,p_document:doc,p_revision:state.revision,p_action:action});if(!current(version,rid))return;
    state=result;doc=result.draft;dirty=false;status=action==='publish'?'Carta publicada. El QR ya muestra esta versión.':action==='unpublish'?'Carta pausada. El borrador y el QR se conservan.':'Borrador guardado. La carta pública no cambió.';tone='success';
   }catch(e){if(current(version,rid)){onSessionError(e);message(errorText(e),'error');}}
   finally{if(current(version,rid)){busy=false;paint();}}
  }
  async function upload(input){
   const file=input.files?.[0];if(!file||busy||!context.allowed||!loaded)return;
   const version=generation,rid=context.rid;
   if(!['image/jpeg','image/png','image/webp'].includes(file.type)||file.size>5*1024*1024)throw Error('Elige una imagen JPG, PNG o WebP de hasta 5 MB.');
   if(!storage)throw Error('No pudimos conectar con las fotografías. Recarga Turnia.');
   busy=true;flags();message('Preparando fotografía…');
   try{
    const bitmap=await createImageBitmap(file);
    if(bitmap.width*bitmap.height>40000000){bitmap.close();throw Error('La imagen es demasiado grande. Usa una foto de menor resolución.');}
    const scale=Math.min(1,1200/Math.max(bitmap.width,bitmap.height));const canvas=document.createElement('canvas');
    canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
    const drawing=canvas.getContext('2d');drawing.fillStyle='#ffffff';drawing.fillRect(0,0,canvas.width,canvas.height);drawing.drawImage(bitmap,0,0,canvas.width,canvas.height);bitmap.close();
    const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',.82));if(!blob)throw Error('No pudimos preparar esa fotografía.');
    if(!current(version,rid))return;
    const path=rid+'/'+crypto.randomUUID()+'.jpg';const bucket=storage.from('turnia-menu-images');
    const response=await bucket.upload(path,blob,{contentType:'image/jpeg',upsert:false,cacheControl:'31536000'});if(response.error)throw response.error;
    if(!current(version,rid))return;const url=bucket.getPublicUrl(path).data.publicUrl;
    if(input.dataset.upload==='logo')doc.logo=url;
    else{const c=doc.categories.find(c=>c.id===input.dataset.cat);const i=c?.items.find(i=>i.id===input.dataset.item);if(i)i.image=url;}
    changed();status='Fotografía lista. Guarda el borrador o publica para incorporarla a la carta.';
   }catch(e){if(current(version,rid))throw e;}
   finally{if(current(version,rid)){busy=false;paint();}}
  }
  root.addEventListener('input',e=>{
   const el=e.target;if(!el.dataset.menuField||busy||!loaded||!context.allowed)return;
   const c=doc.categories.find(c=>c.id===el.dataset.cat),i=c?.items.find(i=>i.id===el.dataset.item);
   const target=el.dataset.sub?c?.subcategories?.find(s=>s.id===el.dataset.sub):el.dataset.item?i:el.dataset.cat?c:doc;if(!target)return;
   target[el.dataset.menuField]=el.type==='checkbox'?el.checked:el.dataset.menuField==='price'?(el.value===''?null:Number(el.value)):el.value;
   if(el.dataset.sub){root.querySelectorAll('[data-menu-field="subcategory_id"]').forEach(select=>{if(select.dataset.cat===c.id)Array.from(select.options).forEach(o=>{if(o.value===target.id)o.textContent=target.name;});});}
   if(c&&!el.dataset.item&&!el.dataset.sub){root.querySelectorAll('[data-menu-move] option').forEach(o=>{if(o.value===c.id)o.textContent=categoryLabel(c);});}
   changed();
  });
  root.addEventListener('change',e=>{if(e.target.dataset.upload)void upload(e.target).catch(e=>{onSessionError(e);message(errorText(e),'error');});});
  root.addEventListener('click',e=>{const b=e.target.closest('[data-menu-action]');if(!b||b.disabled||busy||!context.allowed)return;
   void (async()=>{
    const action=b.dataset.menuAction;
    if(action==='reload'){if(dirty&&!window.confirm('¿Descartar los cambios sin guardar y cargar la versión guardada?'))return;reset();await open();return;}
    if(!loaded)return;
    if(['save','publish','unpublish'].includes(action)){await save(action==='save'?'draft':action);return;}
    const version=generation,rid=context.rid,url=publicURL();
    const activeLink=()=>current(version,rid)&&url===publicURL()&&root.contains(b);
    if(action==='copy'){
     try{await navigator.clipboard.writeText(url);if(activeLink())message('Enlace copiado.','success');}
     catch{if(activeLink())message('Puedes mantener pulsado el enlace para copiarlo.');}
     return;
    }
    if(action==='share'&&state.published){
     try{await navigator.share({title:'Carta digital',url});}
     catch(err){if(activeLink()&&err.name!=='AbortError')message('Usa «Copiar enlace» para compartir la carta.');}
     return;
    }
    if(action==='download'){
     const svg=root.querySelector('#menuQR svg');if(!svg)throw Error('No se pudo generar el QR. Recarga Turnia.');
     const objectURL=URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(svg)],{type:'image/svg+xml'}));
     downloadQR(objectURL,'carta-turnia-qr.svg');setTimeout(()=>URL.revokeObjectURL(objectURL),30000);return;
    }
    if(action==='png'){downloadQR(renderQR(url).toDataURL('image/png'),'carta-turnia-qr.png');return;}
    if(action==='card'&&state.published){
     const box=root.querySelector('#menuCardPreview');
     if(!box.hidden){box.hidden=true;box.replaceChildren();b.textContent='Tarjeta para la mesa';b.setAttribute('aria-expanded','false');return;}
     b.disabled=true;message('Comprobando la carta publicada…');
     try{
      // Never put the unsaved restaurant name, logo or a private draft on a table card.
      const live=await rpc('turnia_public_menu',{p_code:state.public_code});
      if(!activeLink()||!state.published||busy)return;
      if(typeof live?.name!=='string'||!live.name.trim())throw Error('La carta ya no está disponible. Comprueba la publicación.');
      const card=renderQR(url,live),save=document.createElement('button');
      save.type='button';save.className='secondary small';save.textContent='Descargar tarjeta PNG';
      save.dataset.menuAction='save-card';box.replaceChildren(card,save);box.hidden=false;
      b.textContent='Ocultar tarjeta';b.setAttribute('aria-expanded','true');save.focus();message('Tarjeta lista con el nombre y el color de la carta publicada.','success');
     }catch(err){if(activeLink()){onSessionError(err);if(activeLink())message(errorText(err),'error');}}
     finally{if(activeLink())b.disabled=false;}
     return;
    }
    if(action==='save-card'&&state.published){
     const canvas=root.querySelector('#menuCardPreview canvas');
     if(canvas)downloadQR(canvas.toDataURL('image/png'),'turnia-tarjeta-mesa.png');
     return;
    }
    if(action==='preview'){const preview=root.querySelector('#menuDraftPreview');preview.hidden=!preview.hidden;M.header(root.querySelector('#menuPreviewHeader'),doc);M.render(root.querySelector('#menuPreviewItems'),doc);if(!preview.hidden)preview.scrollIntoView?.({behavior:'smooth',block:'start'});return;}
    const ci=doc.categories.findIndex(c=>c.id===b.dataset.cat),c=doc.categories[ci],ii=c?.items.findIndex(i=>i.id===b.dataset.item),i=c?.items[ii];
    const si=c?.subcategories?.findIndex(s=>s.id===b.dataset.sub)??-1;
    let movedTo=null;
    if(action==='add-category'){if(doc.categories.length>=30)throw Error('Puedes agregar hasta 30 categorías.');doc.categories.push({id:crypto.randomUUID(),name:'Nueva categoría',visible:true,items:[]});}
    else if(action==='add-item'&&c){if(doc.categories.reduce((n,c)=>n+c.items.length,0)>=300)throw Error('Puedes agregar hasta 300 productos.');c.items.push({id:crypto.randomUUID(),name:'Nuevo producto',description:'',price:0,available:true,visible:true,image:''});}
    else if(action==='add-subcategory'&&c){if((c.subcategories||[]).length>=20)throw Error('Puedes agregar hasta 20 subcategorías por categoría.');(c.subcategories||=[]).push({id:crypto.randomUUID(),name:'Nueva subcategoría'});}
    else if(action==='remove-subcategory'&&c&&si>=0){if(!window.confirm('¿Quitar esta subcategoría? Sus productos se conservarán sin subcategoría.'))return;const id=c.subcategories[si].id;for(const item of c.items){if(item.subcategory_id===id)item.subcategory_id='';}c.subcategories.splice(si,1);}
    else if(action==='subcategory-up'&&c&&si>0)[c.subcategories[si-1],c.subcategories[si]]=[c.subcategories[si],c.subcategories[si-1]];
    else if(action==='subcategory-down'&&c&&si>=0&&si<c.subcategories.length-1)[c.subcategories[si+1],c.subcategories[si]]=[c.subcategories[si],c.subcategories[si+1]];
    else if(action==='move-item'&&i){
     const destination=root.querySelector('#move-'+i.id)?.value;
     movedTo=doc.categories.find(dest=>dest.id===destination&&dest.id!==c.id);
     if(!movedTo)throw Error('Elige otra categoría para mover el producto.');
     c.items.splice(ii,1);i.subcategory_id='';movedTo.items.push(i);
    }
    else if(action==='remove-category'&&c){if(!window.confirm('¿Eliminar esta categoría y sus productos del borrador?'))return;doc.categories.splice(ci,1);}
    else if(action==='remove-item'&&i){if(!window.confirm('¿Eliminar este producto del borrador?'))return;c.items.splice(ii,1);}
    else if(action==='remove-image'){if(b.dataset.logo==='true')doc.logo='';else if(i)i.image='';}
    else if(action==='category-up'&&ci>0)[doc.categories[ci-1],doc.categories[ci]]=[doc.categories[ci],doc.categories[ci-1]];
    else if(action==='category-down'&&ci<doc.categories.length-1)[doc.categories[ci+1],doc.categories[ci]]=[doc.categories[ci],doc.categories[ci+1]];
    else if(action==='item-up'&&ii>0)[c.items[ii-1],c.items[ii]]=[c.items[ii],c.items[ii-1]];
    else if(action==='item-down'&&ii<c.items.length-1)[c.items[ii+1],c.items[ii]]=[c.items[ii],c.items[ii+1]];
    else return;
    changed();paint();
    if(movedTo){root.querySelector('#name-'+i.id)?.focus();message('Producto movido a '+movedTo.name+'. Guarda el borrador para conservarlo.'+(movedTo.visible?'':' Esta categoría está oculta en la carta pública.'));}
   })().catch(e=>message(errorText(e),'error'));
  });
  window.addEventListener('beforeunload',e=>{if(dirty){e.preventDefault();e.returnValue='';}});
  return {setContext,open,reset,isDirty:()=>dirty};
 }
 window.TurniaMenuAdmin={create};
})();
