// Memory adapter for the presentation export only. No network or persistent session.
const storage={get:()=> '{"done":true}',set(){}},keepSession=false,recoveryLinkPending=false,invalidAuthLink=false;
const demoUser={id:'demo',email:'olivo@example.invalid',user_metadata:{}};
const demoName='Olivo · Copiapó';
const demoDate=(delta=0)=>{
  const d=new Date(demoChile+'T12:00:00Z');
  d.setUTCDate(d.getUTCDate()+delta);
  return d.toISOString().slice(0,10);
};
const chileParts=Object.fromEntries(new Intl.DateTimeFormat('es-CL',{timeZone:'America/Santiago',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date()).map(part=>[part.type,part.value]));
const demoChile=[chileParts.year,chileParts.month,chileParts.day].join('-');
const demoAreas=['Garzones','Cocina','Barra'].map((name,i)=>({id:'a'+i,name,percentage:[65,20,15][i]}));
const demoTeam=['Ana Silva','Bruno Paz','Camila Soto','Diego Lara','Elena Ruiz','Felipe Díaz'].map((name,i)=>({id:'w'+i,name,area_id:'a'+[0,0,0,1,1,2][i],active:true}));
const demoData={propina_workers:demoTeam,propina_areas:demoAreas,propina_days:[],propina_daily_distribution:[],propina_shifts:[],turnia_tip_closures:[],turnia_special_allocations:[]};
function demoDay(date,p){
  const db=demoData,day_id='day-'+date,work_date=date,scope='DAY';
  const {gross,shared,special}=TurniaSpecial.reconcile(p.gross,p.tips,p.workers.map(w=>w.worker_id));
  if(demoAreas.some(area=>area.percentage>0&&!p.workers.some(w=>demoTeam.some(t=>t.id===w.worker_id&&t.area_id===area.id))))
    throw Error('Falta personal en un área con porcentaje.');
  const revision=1+(db.turnia_tip_closures.find(c=>c.work_date===date)?.revision||0);
  for(const key of ['propina_days','propina_shifts','propina_daily_distribution','turnia_tip_closures','turnia_special_allocations'])
    db[key]=db[key].filter(r=>r.work_date!==date);
  db.turnia_tip_closures.push({scope,work_date,revision,gross_clp:gross,special_clp:special,payload:p});
  db.propina_days.push({id:day_id,work_date,amount_clp:shared,hours_per_shift:p.hours});
  db.propina_shifts.push(...p.workers.map(w=>({...w,day_id,work_date})));
  const split=(amount,rows,weight)=>{
    const sum=rows.reduce((s,r)=>s+weight(r),0);
    const raw=rows.map(r=>weight(r)*amount/sum),values=raw.map(Math.floor);
    const rest=amount-values.reduce((a,b)=>a+b,0);
    raw.map((v,i)=>({i,r:v-values[i]})).sort((a,b)=>b.r-a.r).slice(0,rest).forEach(r=>values[r.i]++);
    return values;
  };
  const budgets=split(shared,demoAreas,a=>a.percentage);
  demoAreas.forEach(({id:area_id,name:area_name,percentage},i)=>{
    const people=p.workers.filter(w=>demoTeam.find(t=>t.id===w.worker_id).area_id===area_id);
    const amounts=split(budgets[i],people,w=>w.hours*w.participation);
    people.forEach(({worker_id,hours},j)=>{
      const worker_name=demoTeam.find(w=>w.id===worker_id).name;
      const row={worker_id,worker_name,area_id,area_name,work_date,day_id,hours,percentage};
      db.propina_daily_distribution.push({...row,calculated_clp:amounts[j]});
      for(const tip of p.tips)for(const a of tip.allocations)if(a.worker_id===worker_id)
        db.turnia_special_allocations.push({...row,scope,amount_clp:a.amount});
    });
  });
}
[120000,96500,142000,114000].forEach((gross,i)=>demoDay(demoDate(-i),{gross,hours:8,tips:[],workers:demoTeam.map(({id},j)=>({worker_id:id,hours:[8,8,4,8,8,8][j],participation:1,agreed:false,note:''}))}));
const demoCategory=(name,items)=>({id:crypto.randomUUID(),name,visible:true,items:items.map(([name,description,price])=>({id:crypto.randomUUID(),name,description,price,available:true,visible:true,image:''}))});
const demoMenu={revision:1,published:true,draft:{name:'Olivo',intro:'Cocina de temporada · Copiapó',footer:'Pregunta por las opciones sin gluten.',logo:'',accent:'#216354',categories:[
  demoCategory('Para compartir',[['Focaccia de la casa','Romero fresco, aceite de oliva y sal de mar.',4900],['Burrata con tomates','Tomates asados, albahaca y almendras tostadas.',8900]]),
  demoCategory('Pastas frescas',[['Ravioles de zapallo','Mantequilla de salvia, nuez moscada y parmesano.',12900],['Fetuccini al pesto','Pasta al huevo, albahaca y piñones.',11500]]),
  demoCategory('Postres',[['Tiramisú','Mascarpone, espresso y cacao amargo.',5200],['Panna cotta','Vainilla y compota de frutos rojos.',4600]])]}};
demoMenu.draft.categories[2].items[1].available=false;
let demoPublished=structuredClone(demoMenu.draft);
const demoRooms=['Salón','Terraza'].map((name,i)=>({id:'r'+i,name,active:true}));
const demoTables=[4,2,4,6,2,4].map((capacity,i)=>({id:'t'+i,room_id:i<3?'r0':'r1',name:'Mesa '+(i+1),capacity,active:true}));
const demoBookings=[];
function demoBook(id,d){
  const seats=demoTables.filter(t=>t.active&&d.table_ids.includes(t.id));
  if(seats.reduce((n,t)=>n+t.capacity,0)<d.party_size||new Set(seats.map(t=>t.room_id)).size>1)throw Error('Revisa la capacidad y el salón de las mesas.');
  // Offset for the selected service date in Santiago, independent of the presenter's device.
  const offset=new Intl.DateTimeFormat('en-US',{timeZone:'America/Santiago',timeZoneName:'longOffset'}).formatToParts(new Date(d.local_start+'Z')).find(v=>v.type==='timeZoneName').value.slice(3);
  const start=Date.parse(d.local_start+offset),end=start+d.duration_minutes*60000;
  if(demoBookings.some(b=>b.id!==id&&['pending','seated','confirmed'].includes(b.status)&&b.table_ids.some(t=>d.table_ids.includes(t))&&start<Date.parse(b.ends_at)&&end>Date.parse(b.starts_at)))throw Error('Mesa ocupada en ese horario.');
  const row={...d,id:id||crypto.randomUUID(),table_id:d.table_ids[0],starts_at:new Date(start).toISOString(),ends_at:new Date(end).toISOString(),revision:1};
  const old=demoBookings.find(b=>b.id===id);
  if(old)Object.assign(old,row,{revision:old.revision+1});else demoBookings.push(row);
  return row;
}
['Valentina Ríos','Javier Sol','Isabel León'].forEach((guest_name,i)=>demoBook(null,{guest_name,guest_contact:'',party_size:[4,2,5][i],local_start:demoChile+'T'+['19:00','19:30','20:00'][i],duration_minutes:90,source:'manual',status:['confirmed','seated','pending'][i],note:'',table_ids:['t'+[0,1,3][i]]}));
const demoContacts=['Valentina Ríos','Javier Sol','Isabel León','Patricio Vera'].map((name,i)=>({id:'c'+i,name,email:'cliente'+(i+1)+'@example.invalid',status:['subscribed','subscribed','pending','unsubscribed'][i],birthday_day:i===0?Number(demoDate(5).slice(-2)):null,birthday_month:i===0?Number(demoDate(5).slice(5,7)):null}));
const demoSettings={enabled:true,birthday_discount_percent:15,birthday_lead_days:7};
const demoCampaigns=[{id:'camp',revision:1,title:'Cumpleaños en Olivo',subject:'Tu cumpleaños merece una mesa especial',body:'Celebra en Olivo con tus personas favoritas. Presenta tu cupón en el salón para disfrutar el descuento en pastas frescas durante el mes de tu cumpleaños.',discount:15,cta:'menu',accent:'#216354',status:'draft',audience:'birthday_month',birthday_month:demoContacts[0].birthday_month}];
const demoRules=[],demoCoupons=[{id:'olivo',code:'OLIVO15',title:'Cumpleaños en Olivo',terms:'Pastas frescas en el salón. Un uso por persona.',discount:15,expires_at:demoDate(14)+'T23:59:59Z'}];
const demoId=()=>crypto.randomUUID();
function demoRPC(name,a){
  const subscribed=demoContacts.filter(c=>c.status==='subscribed');
  const used=demoCoupons.filter(c=>c.redeemed_at);
  const discount_clp=used.reduce((n,c)=>n+c.discount_amount,0);
  const gross_clp=used.reduce((n,c)=>n+c.subtotal,0);
  switch(name){
    case 'propina_account_context':return {display_name:'Nicolás Valencia',platform_admin:false,can_create:false,restaurants:[{id:'olivo',name:demoName,role:'owner'}]};
    case 'propina_restaurant_business_profile':return {};
    case 'turnia_is_worker_team':return false;
    case 'propina_membership_context':return [{restaurant_id:'olivo',status:'active',payment_status:'trial',days_remaining:90,expires_at:demoDate(90)+'T12:00:00Z',responsible_email:demoUser.email}];
    case 'turnia_close_day':if(a.p_scope==='DAY'){demoDay(a.p_date,a.p_payload);return true;}break;
    case 'turnia_menu_admin':return demoMenu;
    case 'turnia_public_menu':return demoPublished;
    case 'turnia_menu_save':
      demoMenu.draft=structuredClone(a.p_document);demoMenu.revision++;
      demoMenu.has_draft_changes=a.p_action==='draft';
      if(a.p_action==='publish')demoPublished=structuredClone(demoMenu.draft);
      return demoMenu;
    case 'turnia_booking_day':return {rooms:demoRooms,tables:demoTables,bookings:demoBookings.filter(b=>b.local_start.startsWith(a.p_date)).sort((b,c)=>b.local_start.localeCompare(c.local_start))};
    case 'turnia_booking_request_list':return {requests:[],requests_enabled:false};
    case 'turnia_booking_save':return demoBook(a.p_id,a.p_document);
    case 'turnia_booking_status':{
      const b=demoBookings.find(b=>b.id===a.p_id);b.status=a.p_status;b.revision++;return b;}
    case 'turnia_booking_room_save':
    case 'turnia_booking_table_save':{
      const room=name.endsWith('room_save'),list=room?demoRooms:demoTables,id=room?a.p_room:a.p_table;
      const item={id:id||demoId(),name:a.p_name,active:a.p_active,...room?{}:{room_id:a.p_room,capacity:a.p_capacity}};
      if(id)Object.assign(list.find(r=>r.id===id),item);else list.push(item);return item.id;}
    case 'turnia_plan_status':return {enforced:false,rights:{label:'Piloto de ejemplo',active:true,valid_until:demoDate(90),contact_limit:250,promo_limit:500},contact_usage:demoContacts.length,monthly_attempts:0,billing_enabled:false};
    case 'turnia_marketing_admin':{
      const contacts=demoContacts.filter(c=>(!a.p_status||a.p_status==='all'||c.status===a.p_status)&&(c.name+' '+c.email).toLowerCase().includes((a.p_search||'').toLowerCase()));
      return {contacts,settings:demoSettings,birthdays:[{name:demoContacts[0].name,next_birthday:demoDate(5)}],total_filtered:contacts.length,counts:{total:demoContacts.length,subscribed:subscribed.length,pending:demoContacts.filter(c=>c.status==='pending').length,unsubscribed:1,birthdays:1}};}
    case 'turnia_marketing_save':Object.assign(demoSettings,{birthday_discount_percent:a.p_discount,birthday_lead_days:a.p_lead,enabled:!a.p_pause});return true;
    case 'turnia_campaign_list':return {campaigns:demoCampaigns,total:demoCampaigns.length,subscribed:subscribed.length,months:{[demoContacts[0].birthday_month]:1}};
    case 'turnia_campaign_save':{
      const c={...a.p_document,id:a.p_id||demoId(),revision:a.p_revision+1,status:a.p_action};
      if(a.p_id)Object.assign(demoCampaigns.find(x=>x.id===a.p_id),c);else demoCampaigns.unshift(c);return c.id;}
    case 'turnia_rules_preview':return {...demoSettings,mode:'simulation',rules:demoRules,upcoming:[]};
    case 'turnia_rules_save':{
      const r={...a.p_document,revision:a.p_revision+1,kind:a.p_kind},old=demoRules.find(x=>x.kind===a.p_kind);
      if(old)Object.assign(old,r);else demoRules.push(r);return true;}
    case 'turnia_coupon_list':return {enabled:true,total:demoCoupons.length,coupons:demoCoupons,counts:{issued:demoCoupons.length,redeemed:used.length,revoked:demoCoupons.filter(c=>c.revoked_at).length,discount_clp}};
    case 'turnia_coupon_issue':{
      const c={...a.p_document,id:demoId(),code:demoId().slice(0,8).toUpperCase(),expires_at:demoDate(a.p_document.valid_days)+'T23:59:59Z'};demoCoupons.unshift(c);return c;}
    case 'turnia_coupon_revoke':demoCoupons.find(c=>c.id===a.p_id).revoked_at=new Date().toISOString();return true;
    case 'turnia_coupon_validate':
    case 'turnia_coupon_redeem':{
      const c=demoCoupons.find(c=>c.code===a.p_code.trim().toUpperCase());
      if(!c||c.revoked_at||c.redeemed_at||Date.parse(c.expires_at)<Date.now())return {status:c?.redeemed_at?'redeemed':'invalid'};
      if(name==='turnia_coupon_validate')return {...c,status:'valid'};
      Object.assign(c,{redeemed_at:new Date().toISOString(),subtotal:a.p_subtotal,discount_amount:Math.round(a.p_subtotal*c.discount/100)});
      return {...c,status:'redeemed'};}
    case 'turnia_marketing_stats':return {from:demoDate(1-a.p_days),to:demoDate(),totals:{registrations:demoContacts.length,confirmed_cohort:2,confirmations:2,issued:demoCoupons.length,redeemed:used.length,redeemed_cohort:used.length,gross_clp,discount_clp},current_subscribers:2,daily:[],offers:[],confirmation_attempts:{}};
    case 'turnia_delivery_stats':
    case 'turnia_coupon_attribution':return {groups:[]};
  }
  throw Error('Acción fuera del recorrido de demostración.');
}
const sb={
  auth:{getSession:async()=>({data:{session:{user:demoUser}}}),getUser:async()=>({data:{user:demoUser}}),onAuthStateChange(){}},
  from:table=>({select:()=>({eq:async()=>({data:structuredClone(demoData[table]||[])})})}),
  rpc:async(name,args)=>({data:structuredClone(demoRPC(name,args))})
};
