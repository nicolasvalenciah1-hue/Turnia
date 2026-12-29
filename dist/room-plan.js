'use strict';
(()=>{
 const escape=window.TurniaMenu.escape;
 const marks={
  door:['Entrada','M5 20V4h12v16M2 20h19M10 12h11m-3-3 3 3-3 3'],
  bar:['Barra','M3 4h18l-9 10L3 4M12 14v6M7 20h10M7 8h10'],
  kitchen:['Cocina','M6 14a5 5 0 0 1 1-10 6 6 0 0 1 10 0 5 5 0 0 1 1 10v6H6zM6 16h12'],
  wc:['Baños','M7 3a2 2 0 1 0 .1 0M17 3a2 2 0 1 0 .1 0M3 15V9h7v6M5 10v11M8 10v11M17 9l-4 8h8zM16 17v4M18 17v4'],
  wall:['Muro','M2 5h20v14H2zM2 12h20M8 5v7m8 0v7'],
  plant:['Planta','M12 21C10 10 16 4 22 3q0 12-10 12M11 17Q1 17 2 6q7 0 9 8M7 21h10'],
  cash:['Caja','M3 9h18v11H3zM7 9V4h10v5M3 15h18M7 12h1m3 0h1m3 0h1'],
  exit:['Salida','M13 4H4v16h9M9 12h12m-5-5 5 5-5 5'],
  stairs:['Escalera','M2 19h5v-5h5V9h5V4h5']
 };
 const shapes={round:'Redonda',square:'Cuadrada',long:'Horizontal',tall:'Vertical'};
 const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.7"><path d="'+marks[k][1]+'"/></svg>';
 function mount(host,{room,tables,editable,save,afterSave,demo=false,warning=''}){
  const tableById=new Map(tables.map(t=>[t.id,t]));
  const original={plan:structuredClone(room.floor_plan),tables:tables.map(t=>({id:t.id,revision:t.floor_revision,slot:t.floor_slot,shape:t.plan_shape||(t.capacity<=2?'round':t.capacity>4?'long':'square')}))};
  original.plan.rows=Math.max(original.plan.rows,Math.ceil(Math.max(0,...original.tables.map(t=>t.slot||0))/original.plan.cols));
  let state=structuredClone(original),selected=null,tool='',undo=[],redo=[],editing=false,busy=false,drag=null;
  const dialog=document.createElement('dialog'),base=document.createElement('div');
  host.replaceChildren(base,dialog);
  base.className='tp';dialog.className='tp tp-dialog';dialog.setAttribute('aria-label','Diseñar salón');
  const current=()=>editing?dialog:base;
  const get=()=>state.tables.find(t=>t.id===selected);
  const markSlot=()=>selected?.startsWith('@')?Number(selected.slice(1)):0;
  const dirty=()=>JSON.stringify(state)!==JSON.stringify(original);
  const message=s=>{current().querySelector('.tp-message').textContent=s;};
  const reset=()=>{selected=null;tool='';};
  function change(fn){
   const copy=structuredClone(state);fn();
   if(JSON.stringify(copy)!==JSON.stringify(state)){undo.push(copy);if(undo.length>80)undo.shift();redo=[];}
   render();
  }
  function resize(cols,rows){
   const remap=n=>Math.floor((n-1)/state.plan.cols)*cols+(n-1)%state.plan.cols+1;
   const used=[...Object.keys(state.plan.marks).map(Number),...state.tables.map(t=>t.slot).filter(Boolean)];
   if(cols*rows>144||cols<3||rows<3||cols>12||rows>24)return message('El plano admite hasta 144 casillas.');
   if(used.some(n=>(n-1)%state.plan.cols>=cols||remap(n)>cols*rows))return message('Primero mueve los elementos del borde que quieres quitar.');
   change(()=>{
    for(const t of state.tables)if(t.slot)t.slot=remap(t.slot);
    state.plan={cols,rows,marks:Object.fromEntries(Object.entries(state.plan.marks).map(([n,k])=>[remap(+n),k]))};reset();
   });
  }
  function move(n){
   const t=get(),m=markSlot(),occupied=state.tables.find(a=>a.slot===n);
   if(!editing||(!t&&!tool&&!m))return;
   if(state.plan.marks[n]||occupied)return message('Esa casilla está ocupada. Elige otra libre.');
   change(()=>{
    if(t)t.slot=n;
    else {state.plan.marks[n]=tool||state.plan.marks[m];if(m)delete state.plan.marks[m];}
    reset();
   });
  }
  function seat(t){
   const info=tableById.get(t.id),cap=Number(info.capacity);
   const short=escape(info.name.replace(/^mesa\s+/i,'').replace(/^terraza\s+/i,'T'));
   const cls=info.kind||'idle';
   const chairs=Math.min(8,cap);
   let seats='';
   const rect=t.shape!=='round';
   for(let i=0;i<chairs;i++){
    if(!rect){seats+='<i style="--a:'+((i*360/chairs)+(chairs===2?90:0))+'deg"></i>';continue;}
    const horizontal=t.shape!=='tall';
    const ends=chairs>=4?2:0;
    const across=chairs-ends,top=Math.ceil(across/2);
    const fraction=(i<top?i+1:i-top+1)/(1+(i<top?top:across-top));
    let x=i<across?fraction*100:i===across?-11:111;
    let y=i<across?(i<top?-10:110):50;
    let angle=i<across?(i<top?0:180):i===across?270:90;
    if(!horizontal){[x,y]=[100-y,x];angle+=90;}
    seats+='<i style="--x:'+x+'%;--y:'+y+'%;--angle:'+angle+'deg"></i>';
   }
   return '<span class="tp-desk tp-'+t.shape+(rect?' tp-rect':'')+' tp-'+cls+'">'+seats+'<strong>'+short+'</strong><small>'+cap+' pl.</small></span>';
  }
  function render(){
   const {plan:p,tables:ts}=state,el=current(),t=get(),m=markSlot();
   const total=tables.reduce((n,i)=>n+Number(i.capacity),0);
   const tray=ts.filter(x=>!x.slot);
   const board=el.querySelector('.tp-scroll'),sx=board?.scrollLeft||0,sy=board?.scrollTop||0;
   const cells=Array.from({length:p.cols*p.rows},(_,i)=>{
    const n=i+1,item=ts.find(a=>a.slot===n),kind=p.marks[n],key=item?.id||(kind?'@'+n:'');
    const info=item&&tableById.get(item.id);
    const label=info?info.name+' · '+info.capacity+' plazas':kind?marks[kind][0]:'Fila '+(Math.floor(i/p.cols)+1)+', columna '+(i%p.cols+1);
    const contents=item?seat(item):kind?'<span class="tp-site tp-'+kind+'">'+icon(kind)+'<span>'+marks[kind][0]+'</span></span>':'';
    const attrs='data-pos="'+n+'" aria-label="'+escape(label)+'" title="'+escape(label)+'"';
    if(!editing&&!item)return '<div '+attrs+'>'+contents+'</div>';
    return '<button type="button" '+attrs+' data-key="'+escape(key)+'" aria-pressed="'+(selected===key)+'" '+(!key&&!tool&&!selected?'disabled':'')+'>'+contents+'</button>';
   }).join('');
   const command=(k,label,on=false,disabled=false)=>'<button type="button" data-cmd="'+k+'" '+(on?'class="tp-main" ':'')+(disabled?'disabled':'')+'>'+label+'</button>';
   const info=t&&tableById.get(t.id);
   const heading=info?escape(info.name)+' · '+info.capacity+' plazas':m?marks[p.marks[m]][0]:tool?marks[tool][0]:'';
   const trayHtml=tray.length?'<div class="tp-tray"><b>Sin ubicar</b>'+tray.map(x=>'<button type="button" data-key="'+escape(x.id)+'" aria-pressed="'+(selected===x.id)+'">'+escape(tableById.get(x.id).name)+'</button>').join('')+'</div>':'';
   const dims=(label,k,num)=>'<div class="tp-dim"><span>'+label+'</span>'+command(k+'-','−',false,num<=3)+'<b>'+num+'</b>'+command(k+'+','+',false,num>=(k==='cols'?12:24)||((num+1)*(k==='cols'?p.rows:p.cols)>144))+'</div>';
   const tools=Object.keys(marks).map(k=>'<button type="button" data-tool="'+k+'" aria-pressed="'+(tool===k)+'">'+icon(k)+marks[k][0]+'</button>').join('');
   const body=editing?
    '<div class="tp-tools"><h4>Tamaño del plano</h4>'+dims('Columnas','cols',p.cols)+dims('Filas','rows',p.rows)+
    '<h4>Añadir al salón</h4><div class="tp-palette">'+tools+'</div></div>':'';
   const options=t&&editing?'<div class="tp-shapes">'+Object.entries(shapes).map(([k,v])=>'<button type="button" data-shape="'+k+'" aria-pressed="'+(t.shape===k)+'">'+v+'</button>').join('')+'</div>':'';
   const selectedPanel=heading?'<div class="tp-selection"><b>'+heading+'</b>'+options+
    (info?.details||[]).map(x=>'<div>'+escape(x)+'</div>').join('')+
    (editing&&(m||t?.slot)?command('remove',m?'Eliminar elemento':'Quitar del plano'):'')+command('clear','Deseleccionar')+'</div>':'';
   const note=editing?(selected||tool?'Toca una casilla libre para colocar el elemento.':'Arrastra una mesa o tócala y elige otra casilla.'):'Toca una mesa para consultar la agenda. El color resume todo el día.';
   el.innerHTML='<div class="tp-head"><div><h3>'+escape(room.name)+'</h3><p>'+ts.length+' mesas · '+total+' plazas</p></div>'+
     (editing?'<div class="tp-actions">'+command('cancel','Cancelar')+command('save','Guardar plano',true,!dirty()||busy)+'</div>':editable?command('edit','Editar plano',true):'')+'</div>'+
     (warning?'<p role="alert">'+escape(warning)+'</p>':'')+
     '<div class="tp-line"><div class="tp-message" role="status">'+note+'</div>'+
      (editing?'<div class="tp-actions">'+command('undo','Deshacer',false,!undo.length)+command('redo','Rehacer',false,!redo.length)+'</div>':'')+'</div>'+
     '<div class="tp-work"><div class="tp-center">'+trayHtml+
      '<div class="tp-scroll"><div class="tp-grid '+(editing?'tp-edit':'')+'" style="--cols:'+p.cols+'">'+cells+'</div></div>'+
      '<div class="tp-legend"><span>Sin reserva</span><span>Con reserva</span><span>En mesa</span><span>Bloqueo</span></div>'+selectedPanel+'</div>'+body+'</div>'+
      (editing?'<p class="tp-foot">'+(demo?'Esta copia de prueba guarda los cambios solo en este navegador.':'El plano se comparte para todas las fechas. No cambia reservas, cupos ni grupos.')+'</p>':'');
   const sc=el.querySelector('.tp-scroll');sc.scrollLeft=sx;sc.scrollTop=sy;
   for(const b of el.querySelectorAll('.tp-dim button'))b.setAttribute('aria-label',(b.dataset.cmd.endsWith('+')?'Aumentar ':'Reducir ')+b.parentNode.firstChild.textContent.toLowerCase());
  }
  function cancel(){
   if(busy||dirty()&&!window.confirm('¿Descartar los cambios del plano?'))return;
   state=structuredClone(original);reset();undo=[];redo=[];dialog.close();dialog.replaceChildren();editing=false;render();
  }
  async function commit(){
   if(!dirty()||busy||!editable||!editing)return;
   busy=true;dialog.querySelectorAll('button').forEach(b=>b.disabled=true);message('Guardando…');
   try{
    const result=await save(structuredClone(state));
    if(!host.isConnected)return;
    dialog.close();editing=false;afterSave(result,state);
   }catch(e){
    if(!host.isConnected)return;
    busy=false;render();message(e?.code==='PT409'||/cambi|desactualiz/i.test(e?.message||'')?'El salón cambió en otro dispositivo. Cancela y actualiza la agenda.':'No se pudo guardar. Tu diseño sigue aquí. Intenta de nuevo.');
   }finally{busy=false;}
  }
  function click(e){
   const b=e.target.closest('button');if(!b||busy||b.disabled)return;
   e.stopPropagation();
   const {cmd,key,tool:k,shape,pos}=b.dataset;
   if(cmd==='edit'&&editable){editing=true;reset();render();dialog.showModal();return;}
   if(!editing&&key){selected=selected===key?null:key;render();return;}
   if(!editing)return;
   if(cmd==='cancel')return cancel();
   if(cmd==='save')return void commit();
   if(cmd==='undo'||cmd==='redo'){
    const [from,to]=cmd==='undo'?[undo,redo]:[redo,undo];
    if(from.length){to.push(state);state=from.pop();reset();render();}return;
   }
   if(cmd==='remove')return change(()=>{if(get())get().slot=null;else delete state.plan.marks[markSlot()];reset();});
   if(cmd==='clear'){reset();render();return;}
   if(cmd?.startsWith('cols'))return resize(state.plan.cols+(cmd.endsWith('+')?1:-1),state.plan.rows);
   if(cmd?.startsWith('rows'))return resize(state.plan.cols,state.plan.rows+(cmd.endsWith('+')?1:-1));
   if(shape&&get())return change(()=>{get().shape=shape;});
   if(k){tool=tool===k?'':k;selected=null;render();return;}
   if(key){selected=selected===key?null:key;tool='';render();return;}
   if(pos)move(+pos);
  }
  base.onclick=dialog.onclick=click;
  dialog.oncancel=e=>{e.preventDefault();cancel();};
  dialog.onpointerdown=e=>{
   const btn=e.target.closest('[data-pos][data-key]:not([data-key=""])');
   if(!btn||busy||!e.isPrimary||e.button!==0||drag)return;
   btn.setPointerCapture(e.pointerId);
   drag={btn,x:e.clientX,y:e.clientY,id:e.pointerId};
  };
  function hit(e){return document.elementFromPoint(e.clientX,e.clientY)?.closest('.tp-grid [data-pos]');}
  dialog.onpointermove=e=>{
   if(!drag||drag.id!==e.pointerId)return;
   const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
   if(!drag.active&&Math.hypot(dx,dy)<6)return;
   drag.active=true;
   drag.btn.firstElementChild.style.translate=dx+'px '+dy+'px';
   drag.btn.classList.add('tp-drag');
   dialog.querySelector('.tp-target')?.classList.remove('tp-target');
   hit(e)?.classList.add('tp-target');
  };
  dialog.onpointercancel=()=>{if(drag?.active)render();drag=null;};
  dialog.onpointerup=e=>{
   if(!drag||drag.id!==e.pointerId)return;
   const last=drag;drag=null;if(!last.active)return;
   const target=hit(e);
   selected=last.btn.dataset.key;tool='';
   if(target&&!target.dataset.key)move(+target.dataset.pos);
   else{render();if(target&&target!==last.btn)message('Esa posición ya está ocupada.');}
  };
  render();
 }
 window.TurniaPlan={mount};
})();
