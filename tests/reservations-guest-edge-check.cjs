const assert=require('node:assert/strict'),path=require('node:path'),{pathToFileURL}=require('node:url');
(async()=>{
 let handler;const env=new Map([['SUPABASE_URL','https://db.example.test'],['SUPABASE_SERVICE_ROLE_KEY','synthetic'],['TURNIA_BOOKING_ALLOWED_ORIGINS','https://turnia.test'],['TURNSTILE_SECRET_KEY','synthetic']]);
 globalThis.Deno={env:{get:k=>env.get(k)},serve:f=>{handler=f;}};
 const calls=[];let verified=true,requestOk=true,action='booking_slots';
 globalThis.fetch=async(url,opts)=>{
 const u=new URL(url);calls.push({url:String(url),body:opts.body});
 if(u.hostname==='challenges.cloudflare.com')return Response.json({success:verified,hostname:'turnia.test',action});
 if(u.origin!=='https://db.example.test')throw Error('external network prohibited');
 if(u.pathname.endsWith('/turnia_booking_guest_config'))return Response.json({name:'Local',duration_minutes:90,advance_days:30,privacy_url:'https://turnia.test/privacy',captcha_site_key:'test'});
 if(u.pathname.endsWith('/turnia_booking_guest_slots'))return Response.json({slots:['2099-01-01T19:00'],duration_minutes:90});
 if(u.pathname.endsWith('/turnia_booking_guest_request'))return requestOk===412?new Response(null,{status:412}):Response.json(requestOk);
 if(u.pathname.endsWith('/turnia_booking_guest_resend'))return Response.json(true);
 throw Error('unexpected endpoint');
 };
 await import(pathToFileURL(path.join(__dirname,'../supabase/functions/turnia-booking-guest/index.ts')).href);
 const code='00000000-0000-4000-8000-000000000001',request_id='00000000-0000-4000-8000-000000000002';
 const req=(data,origin='https://turnia.test')=>new Request('https://db.example.test/guest',{method:'POST',headers:{origin,'content-type':'application/json'},body:JSON.stringify({code,...data})});
 assert.equal((await handler(req({action:'config'}))).status,503);assert.equal(calls.length,0);
 env.set('TURNIA_BOOKING_REQUESTS_READY','true');
 assert.equal((await handler(req({action:'config'},'https://evil.test'))).status,403);assert.equal(calls.length,0);
 env.delete('TURNSTILE_SECRET_KEY');
 assert.equal((await handler(req({action:'config'}))).status,503);
 assert.equal(calls.length,0);
 env.set('TURNSTILE_SECRET_KEY','synthetic');
 assert.equal((await handler(req({action:'config'}))).status,200);
 const slots={action:'slots',date:'2099-01-01',guests:2,captcha:'synthetic'};
 const initialCalls=calls.length;
 for(const date of ['2099-02-29','2099-04-31','2099-13-01']){
  assert.equal((await handler(req({...slots,date}))).status,400);
 }
 assert.equal(calls.length,initialCalls);
 verified=false;assert.equal((await handler(req(slots))).status,400);assert(!calls.some(c=>c.url.endsWith('/turnia_booking_guest_slots')));
 verified=true;const available=await handler(req(slots));assert.equal(available.status,200);assert.deepEqual((await available.json()).slots,['2099-01-01T19:00']);
 action='booking_request';const booking={action:'request',guests:2,captcha:'synthetic',start:'2099-01-01T19:00',request_id,name:'Test',email:'test@example.test',privacy_ack:true,notice:{code,purpose:'booking',text:'Aviso'}};
 const beforeInvalid=calls.length;
 assert.equal((await handler(req({...booking,notice:null}))).status,400);
 assert.equal((await handler(req({...booking,notice:{...booking.notice,purpose:'marketing'}}))).status,400);
 assert.equal((await handler(req({...booking,privacy_ack:false}))).status,400);
 for(const start of ['2099-02-29T14:00','2099-04-31T15:00','2099-12-31T24:00','2099-01-01T14:60']){
  assert.equal((await handler(req({...booking,start}))).status,400);
 }
 assert.equal(calls.length,beforeInvalid);
 const accepted=await handler(req(booking));assert.equal(accepted.status,202);assert.deepEqual(await accepted.json(),{received:true,confirmed:false});
 const sent=JSON.parse(calls.filter(c=>c.url.endsWith('/turnia_booking_guest_request')).at(-1).body);assert.equal(sent.p_request,request_id);assert.equal(sent.p_email,'test@example.test');assert(!('captcha' in sent));
 assert.deepEqual(sent.p_notice,booking.notice);
 requestOk=412;assert.equal((await handler(req(booking))).status,412);
 requestOk=false;assert.equal((await handler(req(booking))).status,409);
 const resend={action:'resend',request_id,email:'test@example.test',captcha:'synthetic'};
 assert.equal((await handler(req(resend))).status,400,'Wrong CAPTCHA action');
 action='booking_resend';assert.equal((await handler(req(resend))).status,202);
 assert.deepEqual(JSON.parse(calls.filter(c=>c.url.endsWith('/turnia_booking_guest_resend')).at(-1).body),{p_code:code,p_request:request_id,p_email:'test@example.test'});
 verified=false;assert.equal((await handler(req(resend))).status,400);
 console.log('PASS reservations guest edge: disabled gate, origin, CAPTCHA, explicit privacy notice and pending-only response');
})().catch(e=>{console.error(e);process.exitCode=1;});
