// Run the actual Edge handlers with a minimal Deno shim and isolated fake fetch.
const assert=require('node:assert/strict'),{createHmac,createHash}=require('node:crypto');
const {pathToFileURL}=require('node:url'),path=require('node:path');
(async()=>{
 const env=new Map([['SUPABASE_URL','https://db.example.test'],['SUPABASE_SERVICE_ROLE_KEY','synthetic-service-role']]);
 let handler,requests=[],respond=()=>true;
 globalThis.Deno={env:{get:k=>env.get(k)},serve:fn=>{handler=fn;}};
 globalThis.fetch=async(url,options)=>{
  assert(['https://db.example.test','https://api.resend.com'].includes(new URL(url).origin),'Unexpected external request');
  const data=JSON.parse(options.body);
  requests.push({url:String(url),data,headers:options.headers});
  const result=respond(String(url),data);
  if(result instanceof Response)return result;
  return Response.json(result);
 };
 const load=async name=>{handler=null;await import(pathToFileURL(path.join(__dirname,'../supabase/functions',name,'index.ts')).href);assert.equal(typeof handler,'function');return handler;};
 const sha=s=>createHash('sha256').update(s).digest('hex');
 const token='f'.repeat(64),one=await load('turnia-marketing-one-click'),url='https://db.example.test/functions/v1/turnia-marketing-one-click?token='+token;
 const post=(body,opts={})=>new Request(url,{method:'POST',headers:{'content-type':'application/x-www-form-urlencoded'},body,...opts});
 assert.equal((await one(new Request(url))).status,405);assert.equal(requests.length,0);
 assert.equal((await one(post('List-Unsubscribe=Other'))).status,400);assert.equal(requests.length,0);
 assert.equal((await one(post('List-Unsubscribe=One-Click'))).status,204);
 assert.deepEqual(requests.at(-1).data,{p_hash:sha(token),p_action:'unsubscribe'});
 const form=new FormData();form.set('List-Unsubscribe','One-Click');
 assert.equal((await one(new Request(url,{method:'POST',body:form}))).status,204);
 assert.equal((await one(post('x'.repeat(2049)))).status,413);
 assert.equal((await one(post('List-Unsubscribe=One-Click&List-Unsubscribe=One-Click'))).status,400);
 respond=()=>false;assert.equal((await one(post('List-Unsubscribe=One-Click'))).status,400);
 const webhook=await load('turnia-marketing-delivery-webhook'),secret=Buffer.alloc(32,19);
 env.set('TURNIA_MARKETING_WEBHOOK_SECRET','whsec_'+secret.toString('base64'));
 const body=JSON.stringify({type:'email.delivered',created_at:new Date().toISOString(),data:{email_id:'provider-synthetic',to:['private@example.test']}});
 const stamp=String(Math.floor(Date.now()/1000)),id='evt_synthetic';
 const sign=(value,ts=stamp)=>'v1,'+createHmac('sha256',secret).update(id+'.'+ts+'.'+value).digest('base64');
 const event=(value=body,ts=stamp,sig=sign(value,ts))=>new Request('https://db.example.test/webhook',{method:'POST',headers:{'svix-id':id,'svix-timestamp':ts,'svix-signature':sig},body:value});
 const before=requests.length;
 assert.equal((await webhook(event(body+' ',stamp,sign(body)))).status,401);
 const stale=String(Number(stamp)-600);assert.equal((await webhook(event(body,stale))).status,401);assert.equal(requests.length,before);
 const invalidEvent=body.replace('provider-synthetic','   ');
 assert.equal((await webhook(event(invalidEvent))).status,400);assert.equal(requests.length,before);
 respond=()=> 'recorded';assert.equal((await webhook(event())).status,204);
 assert.equal(requests.at(-1).data.p_provider_id,'provider-synthetic');assert(!JSON.stringify(requests.at(-1).data).includes('private@example.test'));
 respond=()=> 'duplicate';assert.equal((await webhook(event())).status,204);
 respond=()=> 'unmatched';assert.equal((await webhook(event())).status,503);
 const worker=await load('turnia-marketing-promo-worker'),key='k'.repeat(32),rid='00000000-0000-4000-8000-000000000001';
 env.set('TURNIA_MARKETING_WORKER_SECRET',key);
 const run=(k=key)=>new Request('https://db.example.test/worker',{method:'POST',headers:{'x-turnia-worker-secret':k},body:JSON.stringify({restaurant_id:rid})});
 const count=requests.length;
 assert.equal((await worker(run('wrong'))).status,403);
 assert.equal((await worker(run())).status,503);assert.equal(requests.length,count);
 env.set('TURNIA_MARKETING_MAIL_ENABLED','true');env.set('TURNIA_MARKETING_PROMOTIONS_ENABLED','true');
 env.set('TURNIA_MARKETING_RESEND_KEY','synthetic-provider-key');env.set('TURNIA_MARKETING_FROM','Turnia <test@example.test>');env.set('TURNIA_MARKETING_SITE_URL','https://menu.example.test');
 let prepare=true,providerStatus=200,providerId='synthetic-delivery';
 respond=url=>url.endsWith('/turnia_promo_plan')?0:{deferred:true,reason:'budget'};
 const limitStart=requests.length;
 assert.deepEqual(await (await worker(run())).json(),{ok:true,processed:0,deferred:true,reason:'budget'});
 assert.equal(requests.length,limitStart+2);
 respond=(url,data)=>{
  if(url.endsWith('/turnia_promo_plan'))return 1;
  if(url.endsWith('/turnia_promo_claim'))return {id:'job',attempt_id:'attempt',email:'synthetic@example.test',name:'<b>Cliente</b>',restaurant_name:'Local',public_code:rid,subject:'Beneficio',body:'<img src=x>',cta:'menu',accent:'#167566'};
  if(url.endsWith('/turnia_promo_prepare_coupon'))return prepare?{ok:true,coupon:{code:'a'.repeat(32),discount:10,terms:'Una visita',expires_at:'2099-01-01T00:00:00Z'}}:null;
  if(url.endsWith('/turnia_promo_finish'))return true;
  if(url==='https://api.resend.com/emails')return Response.json({id:providerId},{status:providerStatus});
  throw Error('Unexpected fake endpoint');
 };
 prepare=false;assert.equal((await (await worker(run())).json()).outcome,'skipped');assert.equal(requests.filter(r=>r.url==='https://api.resend.com/emails').length,0);
 prepare=true;assert.equal((await (await worker(run())).json()).outcome,'accepted');
 const sent=requests.filter(r=>r.url==='https://api.resend.com/emails').at(-1),prepared=requests.filter(r=>r.url.endsWith('/turnia_promo_prepare_coupon')).at(-1);
 assert.equal(sent.data.headers['List-Unsubscribe-Post'],'List-Unsubscribe=One-Click');
 const link=new URL(sent.data.headers['List-Unsubscribe'].slice(1,-1));assert.equal(sha(link.searchParams.get('token')),prepared.data.p_hash);
 assert.match(sent.data.html,/10% de descuento/);assert.match(sent.data.html,/aaaa-aaaa-aaaa-aaaa-aaaa-aaaa-aaaa-aaaa/);assert(!sent.data.html.includes('<img src=x>'));
 assert.equal(sent.headers['Idempotency-Key'],'turnia-promo-job');
 for(const invalidId of ['', '   ', 'id with spaces', 'id\n', 'x'.repeat(201), null]){
  providerId=invalidId;
  assert.equal((await (await worker(run())).json()).outcome,'uncertain');
  assert.equal(requests.at(-1).data.p_provider_id,null);
  assert.equal(requests.at(-1).data.p_outcome,'uncertain');
 }
 providerStatus=500;assert.equal((await (await worker(run())).json()).outcome,'uncertain');
 providerStatus=422;assert.equal((await (await worker(run())).json()).outcome,'failed');
 // Each explicit confirmation request uses its own idempotency identity.
 const confirmation=await load('turnia-marketing-mail-worker');let attempt='attempt-one';
 respond=()=>({deferred:true,reason:'not_configured'});
 const missingBudget=requests.length;
 assert.deepEqual(await (await confirmation(run())).json(),{ok:true,processed:0,deferred:true,reason:'not_configured'});
 assert.equal(requests.length,missingBudget+1);
 respond=(url,data)=>{
  if(url.endsWith('/turnia_confirmation_claim'))return {contact_id:'person',attempt_id:attempt,email:'synthetic@example.test',name:'Person',restaurant_name:'Local'};
  if(url.endsWith('/turnia_confirmation_prepare')||url.endsWith('/turnia_confirmation_finish'))return true;
  if(url==='https://api.resend.com/emails')return Response.json({id:attempt==='empty'?'':'confirmation-'+attempt});
  throw Error('Unexpected confirmation endpoint');
 };
 assert.equal((await (await confirmation(run())).json()).outcome,'accepted');
 const firstConfirmation=requests.filter(r=>r.url==='https://api.resend.com/emails').at(-1);
 attempt='attempt-two';assert.equal((await (await confirmation(run())).json()).outcome,'accepted');
 const secondConfirmation=requests.filter(r=>r.url==='https://api.resend.com/emails').at(-1);
 assert.equal(firstConfirmation.headers['Idempotency-Key'],'turnia-confirm-person-attempt-one');
 assert.equal(secondConfirmation.headers['Idempotency-Key'],'turnia-confirm-person-attempt-two');
 assert.notEqual(firstConfirmation.data.html,secondConfirmation.data.html);
 attempt='empty';
 assert.equal((await (await confirmation(run())).json()).outcome,'uncertain');
 assert.equal(requests.at(-1).data.p_provider_id,null);
 assert.equal(requests.at(-1).data.p_outcome,'uncertain');
 const signup=await load('turnia-marketing-signup');
 env.set('TURNIA_MARKETING_ALLOWED_ORIGINS','https://menu.example.test');
 const signupBody={code:rid,name:'Prueba',email:'client@example.test',month:2,day:29,consent:true,version:'v1',notice:{code:rid,purpose:'marketing',version:'v1',text:'Aviso'},captcha:'captcha-test'};
 const register=(overrides={})=>signup(new Request('https://db.example.test/signup',{method:'POST',headers:{origin:'https://menu.example.test','content-type':'application/json'},body:JSON.stringify({...signupBody,...overrides})}));
 let check={success:true,hostname:'menu.example.test',action:'marketing_signup'},captchaCalls=0,writes=[];
 globalThis.fetch=async (url,options)=>{
  if(url==='https://challenges.cloudflare.com/turnstile/v0/siteverify'){
   captchaCalls++;
   assert.deepEqual([...options.body.keys()].sort(),['response','secret']);
   return Response.json(check);
  }
  assert.equal(url,'https://db.example.test/rest/v1/rpc/turnia_marketing_request');
  writes.push(JSON.parse(options.body));
  if(writes.length>1)return new Response(null,{status:412});
  return Response.json(true);
 };
 env.set('TURNSTILE_SECRET_KEY','synthetic');
 assert.equal((await register()).status,503);
 env.set('TURNIA_MARKETING_CONFIRMATION_READY','true');
 for(const invalid of [{consent:false},{notice:null},{notice:{...signupBody.notice,purpose:'booking'}},{day:30},{day:null},{version:' '},{code:[rid]}]){
  assert.equal((await register(invalid)).status,400);
 }
 assert.equal(captchaCalls,0);
 for(const mismatch of [{hostname:'another.test'},{action:'booking_request'},{success:false}]){
  const original=check;check={...original,...mismatch};
  assert.equal((await register()).status,400);check=original;
 }
 assert.equal(writes.length,0);
 assert.equal((await register()).status,202);
 assert.deepEqual(writes,[{p_code:rid,p_name:signupBody.name,p_email:signupBody.email,p_month:2,p_day:29,p_consent:true,p_version:'v1',p_notice:signupBody.notice}]);
 assert.equal((await register()).status,412);
 env.delete('TURNIA_MARKETING_CONFIRMATION_READY');
 const member={...signupBody,name:'',email:'test@example.test',notice:{...signupBody.notice,purpose:'club',version:'club-1'}};
 const join=(overrides={})=>signup(new Request('https://db.example.test/signup?club=join',{method:'POST',headers:{origin:'https://menu.example.test','content-type':'application/json'},body:JSON.stringify({...member,...overrides})}));
 const entries=[];
 globalThis.fetch=async(url,options)=>{
  if(url==='https://challenges.cloudflare.com/turnstile/v0/siteverify')return Response.json(check);
  assert.equal(url,'https://db.example.test/rest/v1/rpc/turnia_menu_club_join');
  entries.push(JSON.parse(options.body));return Response.json(true);
 };
 for(const invalid of [{email:''},{consent:false},{email:'bad'},{day:30},{day:null},{notice:signupBody.notice}])assert.equal((await join(invalid)).status,400);
 assert.equal((await join()).status,400,'A marketing captcha cannot enroll club members');
 check={...check,action:'club_join'};
 assert.equal((await join()).status,202);
 assert.equal((await join({name:'Ana',email:'',month:null,day:null})).status,202);
 assert.equal(entries.length,2);assert(!('captcha' in entries[0]));assert.equal(entries[0].p_notice.purpose,'club');
 assert.equal((await register()).status,503,'Email subscriptions stay disabled');
 console.log('PASS club flow: isolated from the mail gate, voluntary consent, validated day and month, no marketing registration.');
 console.log('PASS marketing signup: voluntary consent, leap day, CAPTCHA domain/action and no token forwarded to database.');
 console.log('PASS marketing Edge simulation: signed webhook, one-click opt-out, disabled gates, coupon approval, provider outcomes; no real network');
})().catch(e=>{console.error(e);process.exitCode=1;});
