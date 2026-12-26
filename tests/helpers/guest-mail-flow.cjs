'use strict';
// End-to-end through the actual Edge handlers and local PostgreSQL. Neither
// external network access nor credentials from the developer's shell are used.
const assert=require('node:assert/strict');
const {randomUUID,randomBytes,createHmac}=require('node:crypto');
const {pathToFileURL}=require('node:url');
const path=require('node:path');

module.exports=async function guestMailFlow({db,restaurant,owner,guestCode,day}){
 const origin='https://turnia.example.test',worker=randomUUID(),hookKey=randomBytes(32);
 const config={SUPABASE_URL:'https://db.example.test',SUPABASE_SERVICE_ROLE_KEY:'local-only',
  TURNSTILE_SECRET_KEY:'local-only',TURNIA_BOOKING_REQUESTS_READY:'true',TURNIA_MARKETING_CONFIRMATION_READY:'true',
  TURNIA_MARKETING_WEBHOOK_SECRET:'whsec_'+hookKey.toString('base64')};
 for(const domain of ['BOOKING','MARKETING']){
  for(const [key,value] of Object.entries({WORKER_SECRET:worker,ALLOWED_ORIGINS:origin,MAIL_ENABLED:'true',
   RESEND_KEY:'local-only',FROM:'Turnia <mail@example.test>',SITE_URL:origin}))config['TURNIA_'+domain+'_'+key]=value;
 }
 const originalFetch=globalThis.fetch,originalDeno=globalThis.Deno;
 const mail=[],used=new Set(),unexpected=[];
 let handler;
 const value=async(sql,args=[])=>(await db.query(sql,args)).rows[0].v;
 const load=async name=>{
  handler=undefined;
  await import(pathToFileURL(path.resolve('supabase/functions/turnia-'+name+'/index.ts')).href);
  assert.equal(typeof handler,'function');return handler;
 };
 const post=(fn,data,extra={})=>fn(new Request(origin+'/edge',{method:'POST',headers:{
  origin,'content-type':'application/json',...extra},body:JSON.stringify(data)}));
 async function localRPC(name,args){
  const keys=Object.keys(args);
  assert.match(name,/^turnia_[a-z_]+$/);
  assert(keys.every(k=>/^p_[a-z_]+$/.test(k)));
  await db.exec('savepoint edge_call; set local role service_role');
  try{
   const params=keys.map((k,i)=>k+'=> $'+(i+1)).join(',');
   const result=await value('select public.'+name+'('+params+') as v',Object.values(args));
   return Response.json(result);
  }catch(err){
   if(err.code==='PT412')return new Response(null,{status:412});
   unexpected.push([name,err.code]);return new Response(null,{status:500});
  }finally{
   // Preserve successful writes. Roll back only a failed statement.
   try{await db.exec('reset role; release savepoint edge_call');}
   catch{await db.exec('rollback to savepoint edge_call; release savepoint edge_call');}
  }
 }
 await db.exec('begin');
 try{
  globalThis.Deno={env:{get:key=>config[key]},serve:fn=>{handler=fn;}};
  globalThis.fetch=async(url,opts)=>{
   if(url==='https://challenges.cloudflare.com/turnstile/v0/siteverify'){
    const challenge=opts.body.get('response');
    const success=!!challenge&&!used.has(challenge);
    used.add(challenge);
    return Response.json({success,hostname:new URL(origin).hostname,action:challenge.split(':')[0]});
   }
   if(url==='https://api.resend.com/emails'){
    const id=randomUUID(),body=JSON.parse(opts.body);
    assert(body.to.length===1&&body.to[0].endsWith('@example.test'));
    mail.push({id,body,key:opts.headers['Idempotency-Key']});
    return Response.json({id});
   }
   if(url.startsWith(config.SUPABASE_URL+'/rest/v1/rpc/')){
    assert.equal(opts.headers.Authorization,'Bearer local-only');
    return localRPC(url.split('/').pop(),JSON.parse(opts.body));
   }
   unexpected.push('external request');throw Error('No external network');
  };
  const guest=await load('booking-guest'),signup=await load('marketing-signup');
  const bookingWorker=await load('booking-mail-worker'),clubWorker=await load('marketing-mail-worker');
  const manage=await load('booking-preferences'),preferences=await load('marketing-preferences');
  const webhook=await load('marketing-delivery-webhook'),oneClick=await load('marketing-one-click');
  const dispatch=async(fn)=>{
   const result=await post(fn,{restaurant_id:restaurant},{'x-turnia-worker-secret':worker});
   assert.equal(result.status,200,JSON.stringify(unexpected));return result.json();
  };
  function link(index,action){
   const urls=mail[index].body.text.match(/https:\/\/[^\s]+/g)||[];
   const url=urls.map(x=>new URL(x)).find(u=>new URLSearchParams(u.hash.slice(1)).get('action')===action);
   assert.ok(url&&url.origin===origin&&!url.search);
   assert.equal(url.pathname,action==='verify'?'/reservar-preferencias.html':'/marketing-preferencias.html');
   const token=new URLSearchParams(url.hash.slice(1)).get('token');
   assert.ok(/^[0-9a-f]{64}$/.test(token));return {token,action};
  }
  async function event(index,kind,id=randomUUID()){
   const stamp=Math.floor(Date.now()/1000).toString();
   const payload={type:'email.'+kind,created_at:new Date().toISOString(),data:{email_id:mail[index].id}};
   const signature=createHmac('sha256',hookKey).update(id+'.'+stamp+'.'+JSON.stringify(payload)).digest('base64');
   const res=await post(webhook,payload,{'svix-id':id,'svix-timestamp':stamp,'svix-signature':'v1,'+signature});
   assert.equal(res.status,204,JSON.stringify(unexpected));
  }
  const email='visit@example.test';
  const menu=await value(`insert into propina_private.turnia_menus(restaurant_id,draft,published,published_at,updated_by)
    values($1,'{}','{"name":"Local de prueba"}',now(),$2) returning public_code v`,[restaurant,owner]);
  await db.query(`insert into propina_private.turnia_marketing_settings(restaurant_id,enabled,consent_version,privacy_url,captcha_site_key)
    values($1,true,'v1','https://example.test/policy','synthetic-test-site-key')`,[restaurant]);
  const booking=async(action,args={})=>post(guest,{code:guestCode,action,...args});
  const cfg=await (await booking('config')).json();
  const availability=await (await booking('slots',{date:day,guests:2,captcha:'booking_slots:1'})).json();
  assert(availability.slots.length>0);
  const request={guests:2,request_id:randomUUID(),start:availability.slots[0],name:'Cliente QA',email,
   privacy_ack:true,notice:cfg.notice,captcha:'booking_request:1'};
  assert.equal((await booking('request',{...request,notice:{...cfg.notice,text:'Anterior'},captcha:'booking_request:0'})).status,412);
  assert.equal((await booking('request',request)).status,202);
  assert.equal((await booking('request',request)).status,400);
  assert.equal((await booking('request',{...request,captcha:'booking_request:2'})).status,202);
  const count=()=>value("select count(*)::int v from propina_private.turnia_marketing_contacts where restaurant_id=$1",[restaurant]);
  assert.equal(await count(),0);
  assert.equal((await dispatch(bookingWorker)).processed,0);
  assert.equal(mail.length,0);
  await db.exec('insert into propina_private.turnia_mail_budget(per_minute,per_day,per_31_days,promo_per_day) values(5,10,20,0)');
  assert.equal((await dispatch(bookingWorker)).outcome,'accepted');
  assert.equal((await dispatch(bookingWorker)).processed,0);
  assert.equal(mail.length,1);assert.match(mail[0].body.text,/no confirma una mesa/i);
  const verification=link(0,'verify');
  assert.equal((await post(manage,verification)).status,200);
  assert.equal((await post(manage,verification)).status,200);
  assert.equal(await value("select email_verified_at is not null and booking_id is null and status='pending' v from propina_private.turnia_booking_requests where request_id=$1",[request.request_id]),true);
  assert.equal(await count(),0);
  const notice=await value("select turnia_marketing_config($1)->'notice' v",[menu]);
  const form={code:menu,name:'Cliente QA',email,month:null,day:null,version:'v1',consent:true,notice,captcha:'marketing_signup:1'};
  assert.equal((await post(signup,{...form,consent:false})).status,400);
  assert.equal((await post(signup,{...form,notice:{...notice,url:'https://example.test/old'},captcha:'marketing_signup:0'})).status,412);
  assert.equal(await count(),0);
  assert.equal((await post(signup,form)).status,202);
  assert.equal((await post(signup,{...form,captcha:'marketing_signup:2'})).status,202);
  const status=()=>value("select status v from propina_private.turnia_marketing_contacts where email=$1 and restaurant_id=$2",[email,restaurant]);
  assert.equal(await status(),'pending');
  assert.equal((await dispatch(clubWorker)).outcome,'accepted');
  assert.equal((await dispatch(clubWorker)).processed,0);
  assert.equal(mail.length,2);
  const delivery=randomUUID();
  await event(1,'delivered',delivery);await event(1,'delivered',delivery);
  assert.equal(await value("select count(*)::int v from propina_private.turnia_marketing_delivery_events where event_id=$1",[delivery]),1);
  assert.equal((await post(preferences,link(1,'confirm'))).status,200);
  assert.equal(await status(),'subscribed');
  assert.equal(await value(`select count(*)::int v from propina_private.turnia_marketing_consent_events
   where restaurant_id=$1 and event_type='confirmed' and notice_snapshot=$2::jsonb`,[restaurant,notice]),1);
  const bounced='bounce@example.test';
  assert.equal((await post(signup,{...form,email:bounced,captcha:'marketing_signup:3'})).status,202);
  assert.equal((await dispatch(clubWorker)).outcome,'accepted');
  await event(2,'bounced');
  assert.equal(await value("select mail_suppressed_at is not null v from propina_private.turnia_marketing_contacts where restaurant_id=$1 and email=$2",[restaurant,bounced]),true);
  assert.equal((await post(signup,{...form,email:bounced,captcha:'marketing_signup:4'})).status,202);
  assert.equal((await dispatch(clubWorker)).processed,0);
  assert.equal((await post(preferences,link(2,'confirm'))).status,400);
  // The link was sent under the original notice. Do not confirm different terms
  // or revive a rejected link if the previous policy is later restored.
  const stale='stale@example.test';
  assert.equal((await post(signup,{...form,email:stale,captcha:'marketing_signup:5'})).status,202);
  assert.equal((await dispatch(clubWorker)).outcome,'accepted');
  await db.query("update propina_private.turnia_marketing_settings set privacy_url='https://example.test/revised' where restaurant_id=$1",[restaurant]);
  assert.equal((await post(preferences,link(3,'confirm'))).status,400);
  await db.query('update propina_private.turnia_marketing_settings set privacy_url=$2 where restaurant_id=$1',[restaurant,notice.url]);
  assert.equal((await post(preferences,link(3,'confirm'))).status,400);
  assert.equal(await value("select status v from propina_private.turnia_marketing_contacts where email=$1 and restaurant_id=$2",[stale,restaurant]),'pending');
  await db.query("update propina_private.turnia_marketing_settings set enabled=false,consent_version='v2' where restaurant_id=$1",[restaurant]);
  const stopUrl=origin+'/one-click?token='+link(1,'unsubscribe').token;
  assert.equal((await oneClick(new Request(stopUrl))).status,405);
  assert.equal(await status(),'subscribed');
  const stop=()=>oneClick(new Request(stopUrl,{method:'POST',body:new URLSearchParams({'List-Unsubscribe':'One-Click'})}));
  assert.equal((await stop()).status,204);
  assert.equal((await stop()).status,204);
  assert.equal((await post(preferences,link(1,'confirm'))).status,400);
  assert.equal((await post(preferences,link(1,'unsubscribe'))).status,200);
  assert.equal(await status(),'unsubscribed');
  assert.equal(await value("select count(*)::int v from propina_private.turnia_marketing_consent_events where restaurant_id=$1 and event_type='unsubscribed'",[restaurant]),1);
  assert.equal(mail.length,4);assert.ok(mail.every(m=>m.key));assert.equal(new Set(mail.map(m=>m.key)).size,4);
  assert.deepEqual(unexpected,[]);
  console.log('PASS synthetic guest mail: real Edge handlers and PostgreSQL, notice changes, CAPTCHA replay, reservation verification, opt-in, duplicate delivery, bounce suppression and opt-out during pause. No external calls.');
 }finally{
  globalThis.fetch=originalFetch;
  if(originalDeno===undefined)delete globalThis.Deno;else globalThis.Deno=originalDeno;
  await db.exec('rollback');
 }
};
