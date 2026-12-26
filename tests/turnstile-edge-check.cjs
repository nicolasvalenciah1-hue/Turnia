// Run with Node 22.18+ (native TypeScript stripping).
const assert=require('node:assert/strict');
(async()=>{
 const origin='https://turnia-kkbm.onrender.com';
 let handler,answer,n=0;
 const env={TURNIA_BOOKING_ALLOWED_ORIGINS:origin,TURNIA_MARKETING_ALLOWED_ORIGINS:origin,TURNSTILE_SECRET_KEY:'synthetic'};
 globalThis.Deno={env:{get:k=>env[k]},serve:fn=>handler=fn};
 const urls=[];
 globalThis.fetch=async(url,opts)=>{
   urls.push(url);
   assert.equal(opts.body.get('secret'),'synthetic');
   assert.equal(opts.body.get('response'),'synthetic-response');
   return Response.json(answer);
 };
 for(const [slug,action] of [['turnia-booking-guest','check_booking'],['turnia-marketing-signup','check_club']]){
   await import('../supabase/functions/'+slug+'/index.ts');
   const call=(data={captcha:'synthetic-response'},host=origin,query='?check=turnstile')=>handler(new Request('https://example.test/'+slug+query,{method:'POST',headers:{origin:host,'content-type':'application/json'},body:JSON.stringify(data)}));
   assert.equal((await call(undefined,'https://other.test')).status,403);
   assert.equal((await call(undefined,origin,'')).status,503);
   assert.equal((await call({captcha:'t',email:'x'})).status,400);
   assert.equal((await call({captcha:'a'.repeat(2049)})).status,400);
   assert.equal((await call({captcha:'a'.repeat(5000)})).status,413);
   assert.equal(urls.length,n);
   const correct={success:true,action,hostname:new URL(origin).hostname};
   for(const diff of [{success:false},{action:'marketing_signup'},{hostname:'bad.test'}]){
     answer={...correct,...diff};
     assert.equal((await call()).status,400);
   }
   answer={'error-codes':['invalid-input-secret']};
   assert.equal((await call()).status,503);
   answer=correct;
   const r=await call();
   assert.equal(r.status,200);
   assert.deepEqual(await r.json(),{verified:true,action});
   n+=5;assert.equal(urls.length,n);
   assert(urls.every(url=>url==='https://challenges.cloudflare.com/turnstile/v0/siteverify'));
 }
 console.log('PASS verification only: no customer data, DB, or mail; host, action, size, failure and disabled gates verified');
})().catch(e=>{console.error(e);process.exitCode=1;});
