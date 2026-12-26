'use strict';
// Native Node with TypeScript support. No outbound network calls.
const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const {createHash}=require('node:crypto');
const origin='https://turnia.example.test',worker='x'.repeat(32),restaurant_id='00000000-0000-4000-8000-000000000001';
const env={SUPABASE_URL:'https://db.example.test',SUPABASE_SERVICE_ROLE_KEY:'mock'};
for(const name of ['BOOKING','MARKETING']){
 for(const [key,value] of Object.entries({SITE_URL:origin,ALLOWED_ORIGINS:origin,WORKER_SECRET:worker,MAIL_ENABLED:'true',RESEND_KEY:'mock',FROM:'Turnia <noreply@example.test>'})){
  env['TURNIA_'+name+'_'+key]=value;
 }
}
let route,kind,prepared,body;
const calls=[],other=[];
globalThis.Deno={env:{get:key=>env[key]},serve:fn=>route=fn};
const load=async name=>{await import('../supabase/functions/turnia-'+name+'/index.ts');return route;};
const record={id:'job',attempt_id:'attempt',contact_id:'contact',name:'Prueba',email:'qa@example.test',party_size:1,local_start:'2099-12-30 18:00',restaurant_name:'Olivo <QA>'};
globalThis.fetch=async(url,opts)=>{
 const data=JSON.parse(opts.body);
 if(url==='https://api.resend.com/emails'){
   body=data;return Response.json({id:'simulated'});
 }
 if(!url.startsWith(env.SUPABASE_URL+'/rest/v1/rpc/')){other.push(url);throw Error('Unexpected request');}
 const name=url.split('/').pop();
 if(name.endsWith('_claim'))return Response.json({...record,kind});
 if(name.endsWith('_prepare')){prepared=data;return Response.json(name.includes('booking')?{ok:true,cancel_link:true}:true);}
 if(name.endsWith('_consume'))calls.push([name,data]);
 return Response.json(true);
};
(async()=>{
 for(const section of ['booking','marketing']){
   const send=await load(section+'-mail-worker'),consume=await load(section+'-preferences');
   for(const setting of section==='booking'?['verify','accepted']:['club']){
     kind=setting;body=null;prepared=null;
     const r=await send(new Request(origin+'/job',{method:'POST',headers:{'x-turnia-worker-secret':worker},body:JSON.stringify({restaurant_id})}));
     assert.equal((await r.json()).outcome,'accepted');assert.deepEqual(body.to,[record.email]);
     assert(!body.html.includes('<QA>'));assert(body.html.includes('&lt;QA&gt;'));
     if(section==='booking'){assert.match(body.text,/1 persona el 30\/12\/2099 a las 18:00/);assert(!body.text.includes('suscripción'));}
     const message=new JSDOM(body.html);
     const actions=kind==='club'?['confirm','unsubscribe']:[kind==='accepted'?'cancel':'verify'];
     const links=[...message.window.document.querySelectorAll('a')].map(a=>new URL(a.href));
     assert.equal(links.length,actions.length);
     for(const url of links){
       assert.equal(url.origin,origin);assert(!url.search);assert(body.text.includes(url.href));
       const params=new URLSearchParams(url.hash.slice(1)),action=params.get('action'),token=params.get('token');
       assert(actions.includes(action));assert.match(token,/^[a-f0-9]{64}$/);
       const digest=createHash('sha256').update(token).digest('hex');
       assert.equal(digest,prepared[section==='booking'?'p_hash':'p_'+action+'_hash']);
       const page=new JSDOM(fs.readFileSync('dist'+url.pathname,'utf8'),{url:url.href,runScripts:'outside-only'});
       const w=page.window,before=calls.length;
       w.AbortSignal.timeout=()=>new AbortController().signal;
       w.fetch=(endpoint,args)=>consume(new Request(endpoint,{...args,headers:{...args.headers,origin}}));
       w.eval(fs.readFileSync('dist/gestion-correo.js','utf8'));
       assert.equal(calls.length,before);assert.equal(w.location.hash,'');
       w.document.getElementById('action').click();
       for(let i=0;i<30&&!w.document.getElementById('action').hidden;i++)await new Promise(resolve=>setImmediate(resolve));
       assert.equal(w.document.getElementById('status').dataset.state,'done');
       assert.deepEqual(calls.at(-1),['turnia_'+section+'_consume',{p_action:action,p_hash:digest}]);
       w.close();
     }
     message.window.close();
   }
 }
 assert.deepEqual(other,[]);assert.equal(calls.length,4);
 console.log('PASS generated HTML and plain mail links, message to UI to function to RPC, four actions, simulated transport only.');
})().catch(e=>{console.error(e);process.exitCode=1;});
