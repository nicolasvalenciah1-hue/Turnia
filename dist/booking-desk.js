'use strict';
(()=>{
 const monthName=new Intl.DateTimeFormat('es-CL',{month:'long',year:'numeric',timeZone:'UTC'});
 const longName=new Intl.DateTimeFormat('es-CL',{dateStyle:'full',timeZone:'UTC'});
 const date=s=>new Date(s+'T12:00:00Z'),iso=d=>d.toISOString().slice(0,10);
 const labels={calendar:'Calendario',day:'Agenda',web:'Solicitudes',floor:'Plano',wait:'Lista de espera',reports:'Reportes',hours:'Horarios',rooms:'Salones y mesas',links:'Enlace y QR'};
 function create({root,rpc,onSessionError,today,selectDay}){
  const host=root.closest('#reservations'),nav=host?.querySelector('#bookingNav'),cal=host?.querySelector('#deskCalendar');
  if(!nav||!cal)return;
  let view='',ctx,anchor,weekly=false,token=0;
  function reset(){
   token++;view='';anchor=null;weekly=false;nav.replaceChildren();cal.replaceChildren();delete host.dataset.desk;
  }
  async function calendar(){
   const seq=++token;
   const d=date(anchor);
   if(weekly)d.setUTCDate(d.getUTCDate()-d.getUTCDay());else d.setUTCDate(1);
   const length=weekly?7:new Date(Date.UTC(d.getUTCFullYear(),d.getUTCMonth()+1,0)).getUTCDate();
   const end=new Date(d);end.setUTCDate(d.getUTCDate()+length-1);
   const title=weekly?d.toLocaleDateString('es-CL',{timeZone:'UTC'})+' – '+end.toLocaleDateString('es-CL',{timeZone:'UTC'}):monthName.format(d);
   cal.innerHTML='<div class="desk-tools"><div><button data-cal="prev" aria-label="Anterior">‹</button><h2>'+title+'</h2><button data-cal="next" aria-label="Siguiente">›</button></div><div><button data-cal="today">Hoy</button><button data-cal="week" aria-pressed="'+weekly+'">Semana</button><button data-cal="month" aria-pressed="'+!weekly+'">Mes</button></div></div><p role="status">Cargando calendario…</p><div class="desk-key"><span>Reservas</span> Personas</div><div class="desk-grid"></div>';
   const status=cal.querySelector('p'),grid=cal.querySelector('.desk-grid');
   try{
    const list=await rpc('turnia_booking_calendar',{p_restaurant:ctx.rid,p_start:iso(d),p_days:length});
    if(seq!==token)return;
    if(!Array.isArray(list)||list.length!==length)throw Error();
    grid.innerHTML=['Dom','Lun','Mar','Mié','Jue','Vie','Sáb'].map(t=>'<b>'+t+'</b>').join('');
    let total=0,people=0;
    const now=today();
    for(let i=0;i<length;i++){
     const item=list[i],current=new Date(d);current.setUTCDate(d.getUTCDate()+i);
     if(item.date!==iso(current))throw Error();
     const n=Number(item.total)-Number(item.no_show)-Number(item.cancelled),g=Number(item.guests);
     const btn=document.createElement('button');btn.type='button';btn.dataset.day=item.date;
     if(!i)btn.style.gridColumnStart=1+d.getUTCDay();
     if(item.date===now)btn.setAttribute('aria-current','date');
     const text=n+(n===1?' reserva':' reservas')+' · '+g+(g===1?' persona':' personas');
     btn.title=longName.format(current)+' · '+text+' · '+Number(item.cancelled)+' canceladas · '+Number(item.no_show)+' inasistencias';
     btn.setAttribute('aria-label',btn.title);
     btn.innerHTML='<strong>'+current.getUTCDate()+'</strong>'+(n?'<span>'+n+'<em>'+(n===1?' reserva':' reservas')+'</em></span><small>'+g+'<em>'+(g===1?' persona':' personas')+'</em></small>':'');
     grid.append(btn);total+=n;people+=g;
    }
    status.textContent=total+(total===1?' reserva':' reservas')+' · '+people+(people===1?' persona':' personas')+' · Elige un día para abrir su agenda.';
   }catch(e){
    if(seq!==token)return;
    grid.replaceChildren();status.textContent='No pudimos cargar este periodo. Prueba con otra fecha o vuelve a pulsar Calendario.';onSessionError(e);
   }
  }
  function show(page){
   if(!nav.querySelector('[data-view="'+page+'"]'))return;
   view=page;host.dataset.desk=view;token++;
   for(const b of nav.children)b.setAttribute('aria-pressed',String(b.dataset.view===page));
   cal.hidden=view!=='calendar';
   if(!cal.hidden)void calendar();
   if(view==='floor'||view==='links'){
    const el=root.querySelector(view==='floor'?'#bookingFloor':'.res-link');
    if(el)el.open=true;
   }
  }
  function mount(next,day,count){
   ctx=next;anchor=anchor||day;
   const manager=ctx.manage===true;
   if(!view)view=manager?'calendar':'day';
   nav.innerHTML=Object.entries(labels).filter(([key])=>manager||['day','floor','wait'].includes(key)).map(([key,label])=>'<button type="button" data-view="'+key+'">'+label+(key==='web'&&count?' ('+Number(count)+')':'')+'</button>').join('');
   show(view);
  }
  nav.onclick=e=>{const b=e.target.closest('[data-view]');if(b)show(b.dataset.view);};
  cal.onclick=e=>{
   const b=e.target.closest('button');if(!b)return;
   if(b.dataset.day){
    if(selectDay(b.dataset.day)){anchor=b.dataset.day;show('day');host.scrollIntoView?.({block:'start'});}
    return;
   }
   const action=b.dataset.cal;
   if(action==='today')anchor=today();
   else if(['month','week'].includes(action))weekly=action==='week';
   else{
    const d=date(anchor),dir=action==='prev'?-1:1;
    if(weekly)d.setUTCDate(d.getUTCDate()+7*dir);else d.setUTCMonth(d.getUTCMonth()+dir,1);
    anchor=iso(d);
   }
   void calendar();
  };
  host.addEventListener('click',e=>{
   if(e.target.closest('[data-offer]'))show('wait');
  },true);
  return {mount,reset,show};
 }
 window.TurniaDesk={create};
})();
