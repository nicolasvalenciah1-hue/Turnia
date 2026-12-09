'use strict';
(()=>{
 const esc=window.TurniaMenu.escape, num=n=>Number(n||0).toLocaleString('es-CL'), money=n=>new Intl.NumberFormat('es-CL',{style:'currency',currency:'CLP'}).format(Number(n||0)), rate=(a,b)=>Number(b)>0?(100*Number(a||0)/Number(b)).toFixed(1).replace('.',',')+'%':'—';
 function create({root,rpc,onSessionError=()=>{}}){
 let ctx={allowed:false},generation=0,data=null,days=30,busy=false,msg='';
 const valid=v=>v===generation&&ctx.allowed;
 function reset(){generation++;data=null;days=30;busy=false;msg='';root.replaceChildren();}
 function setContext(next){if(next.rid!==ctx.rid||next.userId!==ctx.userId||next.allowed!==ctx.allowed){reset();ctx=next;if(!root.classList.contains('hide'))void open();}else ctx=next;}
 function chart(rows){
 const max=Math.max(1,...rows.flatMap(r=>[Number(r.registrations)||0,Number(r.confirmations)||0]));
 return '<div style="overflow-x:auto"><div style="display:flex;align-items:end;gap:3px;height:130px;min-width:'+Math.max(220,rows.length*8)+'px" aria-hidden="true">'+rows.map(r=>'<div title="'+esc(r.d+': '+num(r.registrations)+' altas, '+num(r.confirmations)+' confirmaciones')+'" style="flex:1;display:flex;align-items:end;gap:1px;height:100%"><span style="flex:1;background:#167566;height:'+Math.max(0,Number(r.registrations)/max*100)+'%"></span><span style="flex:1;background:#819ab6;height:'+Math.max(0,Number(r.confirmations)/max*100)+'%"></span></div>').join('')+'</div></div><p class="muted">Verde: altas · Azul: confirmaciones</p>';
 }
 function paint(){
 if(!ctx.allowed){root.replaceChildren();return;}
 const t=data?.totals||{},a=data?.confirmation_attempts||{};
 root.innerHTML='<div class="page-heading"><div><p class="eyebrow">TURNIA MARKETING</p><h1>Estadísticas comerciales</h1><p class="muted">'+esc(ctx.name||'Tu restaurante')+' · Información agregada, sin datos personales.</p></div></div><p class="notice" role="status">'+esc(msg)+'</p>'+
 '<div class="panel"><label>Periodo<select id="marketingStatsDays" '+(busy?'disabled':'')+'>'+[7,30,90].map(n=>'<option value="'+n+'" '+(days===n?'selected':'')+'>Últimos '+n+' días</option>').join('')+'</select></label><button class="secondary" type="button" data-stats="reload" '+(busy?'disabled':'')+'>Actualizar</button></div>'+
 (!data?'':'<p class="muted">'+esc(data.from)+' a '+esc(data.to)+' · Chile continental</p>'+
 '<div class="grid two">'+[['Nuevos registros',num(t.registrations)],['Suscriptores activos hoy',num(data.current_subscribers)],['Confirmaciones en el periodo',num(t.confirmations)],['Bajas en el periodo',num(t.optouts)],['Confirmación de altas del periodo',rate(t.confirmed_cohort,t.registrations)],['Cupones emitidos',num(t.issued)],['Cupones canjeados',num(t.redeemed)],['Canje de cupones emitidos en el periodo',rate(t.redeemed_cohort,t.issued)],['Subtotal elegible registrado',money(t.gross_clp)],['Descuentos registrados',money(t.discount_clp)],['Subtotal menos descuento',money(Number(t.gross_clp||0)-Number(t.discount_clp||0))]].map(([label,val])=>'<div class="panel"><p class="muted">'+label+'</p><h2>'+esc(val)+'</h2></div>').join('')+'</div>'+
 '<p class="muted">Las tasas comparan cohortes del mismo periodo. Los canjes del periodo pueden corresponder a cupones emitidos antes. Los subtotales son declarados al canjear: no equivalen a ventas verificadas, ingresos incrementales ni pagos.</p>'+
 '<div class="panel"><h2>Evolución de registros</h2>'+chart(data.daily)+'<details><summary>Ver datos diarios</summary><div style="overflow-x:auto"><table><thead><tr><th>Fecha</th><th>Altas</th><th>Confirmaciones</th><th>Bajas</th><th>Emitidos</th><th>Canjeados</th></tr></thead><tbody>'+data.daily.map(r=>'<tr><td>'+esc(r.d)+'</td>'+['registrations','confirmations','optouts','issued','redeemed'].map(k=>'<td>'+num(r[k])+'</td>').join('')+'</tr>').join('')+'</tbody></table></div></details></div>'+
 '<div class="panel"><h2>Promociones por canjes</h2><p class="muted">Hasta 20 promociones agrupadas por identificador de oferta, no por campaña de correo.</p>'+(data.offers.length?'<div style="overflow-x:auto"><table><thead><tr><th>Promoción</th><th>Emitidos</th><th>Canjes</th><th>Subtotal</th><th>Descuento</th></tr></thead><tbody>'+data.offers.map(o=>'<tr><td>'+esc(o.title)+'<br><small>'+esc(o.offer_key)+'</small></td><td>'+num(o.issued)+'</td><td>'+num(o.redeemed)+'</td><td>'+money(o.gross_clp)+'</td><td>'+money(o.discount_clp)+'</td></tr>').join('')+'</tbody></table></div>':'<p>Sin promociones registradas en este periodo.</p>')+'</div>'+
 '<div class="panel"><h2>Confirmaciones por correo</h2><p class="muted">Intentos iniciados en este periodo; aceptación del proveedor no equivale a entrega al buzón.</p><p>Aceptados: '+num(a.accepted)+' · Fallidos: '+num(a.failed)+' · Inciertos: '+num(a.uncertain)+' · En proceso: '+num(a.processing)+' · Omitidos: '+num(a.skipped)+'</p></div>'+
 '<div class="panel"><h2>Rendimiento de campañas de correo</h2><p>Sin medición disponible hasta conectar el motor promocional y los eventos de entrega. No se muestran aperturas, clics, ventas atribuidas ni ROI ficticios.</p></div>');
 }
 async function open(force=false){if(!ctx.allowed||!ctx.rid||busy||(!force&&data))return;const v=++generation;busy=true;data=null;msg='Cargando estadísticas…';paint();try{const r=await rpc('turnia_marketing_stats',{p_restaurant:ctx.rid,p_days:days});if(!valid(v))return;if(!r?.totals||!Array.isArray(r.daily)||!Array.isArray(r.offers))throw Error('invalid');data=r;msg='';}catch(e){if(valid(v)){onSessionError(e);msg='No pudimos cargar las estadísticas. Intenta actualizar.';}}finally{if(valid(v)){busy=false;paint();}}}
 root.addEventListener('change',e=>{if(e.target.id==='marketingStatsDays'&&!busy){const next=Number(e.target.value);if([7,30,90].includes(next)){days=next;void open(true);}}});
 root.addEventListener('click',e=>{if(e.target.closest('[data-stats="reload"]'))void open(true);});
 return {setContext,reset,open};
 }
 window.TurniaMarketingStats={create};
})();
