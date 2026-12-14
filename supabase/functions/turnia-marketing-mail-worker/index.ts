import {env,randomToken,hash,rpc,confirmationTemplate} from "../_shared/marketing-mail.ts";
function same(a:string,b:string){if(a.length!==b.length)return false;let n=0;for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i);return n===0;}
Deno.serve(async(req:Request)=>{
 const response=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
 const workerKey=env("TURNIA_MARKETING_WORKER_SECRET");
 if(req.method!=="POST")return response(405,{ok:false});
 if(workerKey.length<32||!same(req.headers.get("x-turnia-worker-secret")||"",workerKey))return response(403,{ok:false});
 if(env("TURNIA_MARKETING_MAIL_ENABLED")!=="true")return response(503,{ok:false,mode:"disabled"});
 const providerKey=env("TURNIA_MARKETING_RESEND_KEY"),from=env("TURNIA_MARKETING_FROM"),site=env("TURNIA_MARKETING_SITE_URL");
 let origin:URL;
 try{origin=new URL(site);if(origin.protocol!=="https:"||origin.username||origin.password||!providerKey||!from||/[\r\n]/.test(from))throw Error("config");}catch{return response(503,{ok:false});}
 let job;
 try{job=await rpc("turnia_confirmation_claim");
 if(job?.deferred===true)return response(200,{ok:true,processed:0,deferred:true,reason:job.reason==="budget"?"budget":"not_configured"});
 if(!job)return response(200,{ok:true,processed:0});}catch{return response(503,{ok:false});}
 const ids={p_contact:job.contact_id,p_attempt:job.attempt_id};
 async function finish(outcome:string,providerId:string|null,reason:string|null){return await rpc("turnia_confirmation_finish",{...ids,p_outcome:outcome,p_provider_id:providerId,p_reason:reason});}
 let outcome="uncertain",providerId:string|null=null,reason:string|null="provider_outcome_unknown";
 try{
  const confirm=randomToken(),unsubscribe=randomToken();
  if(!await rpc("turnia_confirmation_prepare",{...ids,p_confirm_hash:await hash(confirm),p_unsubscribe_hash:await hash(unsubscribe)})){outcome="skipped";reason="no_longer_eligible";}
  else{
   const link=(action:string,token:string)=>{const u=new URL("/marketing-preferencias.html",origin);u.hash=new URLSearchParams({action,token}).toString();return u.href;};
   const content=confirmationTemplate(job.name,job.restaurant_name,link("confirm",confirm),link("unsubscribe",unsubscribe));
   const r=await fetch("https://api.resend.com/emails",{method:"POST",headers:{Authorization:"Bearer "+providerKey,"Content-Type":"application/json","Idempotency-Key":"turnia-confirm-"+job.contact_id+"-"+job.attempt_id},body:JSON.stringify({from,to:[job.email],...content}),signal:AbortSignal.timeout(15000)});
   if(r.ok){const body=await r.json();if(typeof body.id==="string"&&body.id.length<=200){outcome="accepted";providerId=body.id;reason=null;}}
   else if([400,401,403,422,429].includes(r.status)){outcome="failed";reason="provider_"+r.status;}
  }
 }catch{/* no retries for ambiguous provider outcomes */}
 try{if(!await finish(outcome,providerId,reason))return response(503,{ok:false});}catch{return response(503,{ok:false});}
 return response(200,{ok:true,processed:1,outcome});
});
