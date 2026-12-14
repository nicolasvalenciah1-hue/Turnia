import {env,randomToken,hash,rpc,escape} from "../_shared/marketing-mail.ts";
function same(a:string,b:string){if(a.length!==b.length)return false;let n=0;for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i);return n===0;}
Deno.serve(async(req:Request)=>{
 const reply=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers:{"Content-Type":"application/json","Cache-Control":"no-store"}});
 const key=env("TURNIA_MARKETING_WORKER_SECRET");
 if(req.method!=="POST")return reply(405,{ok:false});
 if(key.length<32||!same(req.headers.get("x-turnia-worker-secret")||"",key))return reply(403,{ok:false});
 if(env("TURNIA_MARKETING_MAIL_ENABLED")!=="true"||env("TURNIA_MARKETING_PROMOTIONS_ENABLED")!=="true")return reply(503,{ok:false,mode:"disabled"});
 const providerKey=env("TURNIA_MARKETING_RESEND_KEY"),from=env("TURNIA_MARKETING_FROM");
 let origin:URL;
 try{origin=new URL(env("TURNIA_MARKETING_SITE_URL"));if(origin.protocol!=="https:"||origin.username||origin.password||!providerKey||!from||/[\r\n]/.test(from))throw Error("config");}catch{return reply(503,{ok:false});}
 // Restaurant is supplied by a trusted invoker, never by the public menu.
 let rid:string;
 try{const reader=req.body?.getReader();if(!reader)return reply(400,{ok:false});let bytes=0;let body="";const decoder=new TextDecoder();
 while(true){const {done,value}=await reader.read();if(done)break;bytes+=value.length;if(bytes>1024){await reader.cancel();return reply(413,{ok:false});}body+=decoder.decode(value,{stream:true});}
 body+=decoder.decode();rid=JSON.parse(body).restaurant_id;
 if(typeof rid!=="string"||!(/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(rid)))return reply(400,{ok:false});
 }catch{return reply(400,{ok:false});}
 let job,planned:number;
 try{planned=await rpc("turnia_promo_plan",{p_restaurant:rid});job=await rpc("turnia_promo_claim",{p_restaurant:rid});
 if(job?.deferred===true)return reply(200,{ok:true,processed:0,deferred:true,reason:job.reason==="budget"?"budget":"not_configured"});
 if(!job||job.skipped)return reply(200,{ok:true,planned,processed:0,skipped:!!job?.skipped});}catch{return reply(503,{ok:false});}
 const ids={p_job:job.id,p_attempt:job.attempt_id};
 let outcome="uncertain",remote:string|null=null,reason:string|null="provider_outcome_unknown";
 try{
 const token=randomToken(),unsubscribe=new URL("/marketing-preferencias.html",origin);
 unsubscribe.hash=new URLSearchParams({action:"unsubscribe",token}).toString();
 const oneClick=new URL("/functions/v1/turnia-marketing-one-click",env("SUPABASE_URL"));
 if(oneClick.protocol!=="https:")throw Error("config");
 oneClick.searchParams.set("token",token);
 const menu=new URL("/carta.html",origin);menu.searchParams.set("c",job.public_code);
 const subject=String(job.subject).replace(/[\r\n]/g," ").slice(0,150),restaurant=String(job.restaurant_name),name=String(job.name),body=String(job.body);
 const accent=/^#[a-f0-9]{6}$/i.test(job.accent)?job.accent:"#167566";
 let text="Hola "+name+",\n\n"+body+"\n\n"+(job.cta==="menu"?"Consulta la carta: "+menu.href+"\n\n":"")+"Enviado por Turnia en nombre de "+restaurant+".\nCancelar suscripción: "+unsubscribe.href;
 let html='<div style="max-width:560px;margin:auto;padding:24px;font-family:Arial,sans-serif;color:#22382d"><p>CLUB DE BENEFICIOS</p><h1>'+escape(restaurant)+'</h1><p>Hola '+escape(name)+',</p><p>'+escape(body).replace(/\n/g,"<br>")+'</p>'+(job.cta==="menu"?'<p><a style="display:inline-block;padding:12px 20px;color:white;background:'+accent+'" href="'+escape(menu.href)+'">Ver carta digital</a></p>':"")+'<hr><small>Enviado por Turnia en nombre del restaurante. <a href="'+escape(unsubscribe.href)+'">Cancelar suscripción</a></small></div>';
 // Optional reservation CTA for published menus. Never transfer contact details.
 if(job.cta==="menu"){
 try{
 const code=await rpc("turnia_booking_link_for_menu",{p_code:job.public_code});
 if(typeof code==="string"&&/^[0-9a-f-]{36}$/i.test(code)){
 const book=new URL("/reservar.html",origin);book.searchParams.set("c",code);
 text+="\n\nSolicitar una reserva: "+book.href;
 html=html.replace("<hr>",()=>'<p><a href="'+escape(book.href)+'">Solicitar una reserva</a></p><hr>');
 }
 }catch{/* Keep the original menu CTA if booking is unavailable. */}
 }
 // Revalidate as late as possible. A remote send already in flight cannot be recalled.
 const prepared=await rpc("turnia_promo_prepare_coupon",{...ids,p_hash:await hash(token)});
 if(prepared?.ok!==true){outcome="skipped";reason="no_longer_eligible_or_coupon_not_approved";}
 else{
 if(prepared.coupon){
  const coupon=prepared.coupon;
  const expires=new Intl.DateTimeFormat("es-CL",{dateStyle:"medium",timeStyle:"short",timeZone:"America/Santiago"}).format(new Date(coupon.expires_at));
  const formatted=String(coupon.code).match(/.{1,4}/g)?.join("-")||String(coupon.code);
  const offer=String(coupon.discount)+"% de descuento. Código individual: "+formatted+". Válido hasta "+expires+" (Chile continental). Un solo uso. "+String(coupon.terms);
  text+="\n\n"+offer;
  html=html.replace("<hr>",()=>'<div style="border:1px solid #c7d4c9;border-radius:10px;padding:16px;margin:20px 0"><h2>'+escape(String(coupon.discount))+'% de descuento</h2><p>Código individual: <strong style="overflow-wrap:anywhere">'+escape(formatted)+'</strong></p><p>Válido hasta '+escape(expires)+' (Chile continental). Un solo uso.</p><p>'+escape(String(coupon.terms))+'</p></div><hr>');
 }
 const r=await fetch("https://api.resend.com/emails",{method:"POST",headers:{Authorization:"Bearer "+providerKey,"Content-Type":"application/json","Idempotency-Key":"turnia-promo-"+job.id},body:JSON.stringify({from,to:[job.email],subject,text,html,headers:{"List-Unsubscribe":"<"+oneClick.href+">","List-Unsubscribe-Post":"List-Unsubscribe=One-Click"}}),signal:AbortSignal.timeout(15000)});
 if(r.ok){const b=await r.json();if(typeof b.id==="string"&&b.id.length<=200){outcome="accepted";remote=b.id;reason=null;}}
 else if([400,401,403,422,429].includes(r.status)){outcome="failed";reason="provider_"+r.status;}
 }
 }catch{/* Never retry an ambiguous provider outcome automatically. */}
 try{if(!await rpc("turnia_promo_finish",{...ids,p_outcome:outcome,p_provider_id:remote,p_reason:reason}))return reply(503,{ok:false});}catch{return reply(503,{ok:false});}
 return reply(200,{ok:true,planned,processed:1,outcome});
});
