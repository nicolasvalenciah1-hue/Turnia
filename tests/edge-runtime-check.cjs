'use strict';
const {spawn}=require('node:child_process'),net=require('node:net'),path=require('node:path'),{pathToFileURL}=require('node:url'),assert=require('node:assert/strict');
(async()=>{
 const origin='https://staging.example.test',secret='synthetic-worker-secret-for-isolated-tests';
 for(const name of ['turnia-marketing-signup','turnia-booking-guest','turnia-marketing-mail-worker','turnia-marketing-promo-worker','turnia-booking-mail-worker','turnia-marketing-preferences','turnia-booking-preferences','turnia-marketing-one-click','turnia-marketing-delivery-webhook']){
  const socket=net.createServer();await new Promise(r=>socket.listen(0,'127.0.0.1',r));const port=socket.address().port;await new Promise(r=>socket.close(r));
  const child=spawn(require('../node_modules/deno/install_api.cjs').runInstall(),['run','--no-prompt','--allow-env','--allow-read=supabase/functions','--allow-net=127.0.0.1','tests/helpers/edge-server.ts',pathToFileURL(path.resolve('supabase/functions',name,'index.ts')).href],{env:{PATH:process.env.PATH,TURNIA_TEST_PORT:String(port),DENO_NO_UPDATE_CHECK:'1',TURNIA_MARKETING_ALLOWED_ORIGINS:origin,TURNIA_BOOKING_ALLOWED_ORIGINS:origin,TURNIA_MARKETING_WORKER_SECRET:secret,TURNIA_BOOKING_WORKER_SECRET:secret},stdio:['ignore','pipe','pipe']});
  let logs='';
  try{
   await new Promise((resolve,reject)=>{const timer=setTimeout(()=>reject(Error('Deno startup timeout: '+logs)),10000);child.on('exit',code=>{clearTimeout(timer);reject(Error('Deno startup '+code+': '+logs));});const onData=x=>{logs+=x;if(logs.includes('Listening on')){clearTimeout(timer);resolve();}};child.stdout.on('data',onData);child.stderr.on('data',onData);});
   const url='http://127.0.0.1:'+port;
   const call=async(method,extra={})=>{const r=await fetch(url,{method,headers:{origin,'content-type':'application/json',...extra},...(method==='POST'?{body:'{}'}:{})});await r.arrayBuffer();return r;};
   if(name.includes('worker')){assert.equal((await call('POST')).status,403);assert.equal((await call('POST',{'x-turnia-worker-secret':secret})).status,503);}
   else if(name.endsWith('signup')||name.endsWith('guest')){assert.equal((await call('OPTIONS')).status,204);assert.equal((await call('POST')).status,503);assert.equal((await call('POST',{origin:'https://untrusted.example.test'})).status,403);}
   else {assert.equal((await call('GET')).status,405);assert.equal((await call('POST')).status,name.endsWith('webhook')?503:400);}
   assert(!logs.includes('PermissionDenied'),'Handlers should reject without attempting outbound calls');
  }finally{child.kill('SIGTERM');await new Promise(resolve=>child.exitCode!==null?resolve():child.once('exit',resolve));}
 }
 console.log('PASS native Deno HTTP: nine actual endpoints, CORS, disabled gates, worker secret and non-mutating GET; outbound network denied. Not a Supabase gateway or provider test.');
})().catch(e=>{console.error(e);process.exitCode=1;});
