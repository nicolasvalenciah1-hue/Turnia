import {validProviderId,env,rpc,randomToken,hash,escape} from "../_shared/marketing-mail.ts";
function same(a:string,b:string){if(a.length!==b.length)return false;let n=0;for(let i=0;i<a.length;i++)n|=a.charCodeAt(i)^b.charCodeAt(i);return n===0;}
Deno.serve(async(req:Request)=>{
 const reply=(status:number,body:unknown)=>new Response(JSON.stringify(body),{status,headers:{"Cache-Control":"no-store","Content-Type":"application/json"}});
 if(req.method!=="POST")return reply(405,{ok:false});
 const key=env("TURNIA_BOOKING_WORKER_SECRET");
 if(key.length<32||!same(key,req.headers.get("x-turnia-worker-secret")||""))return reply(403,{ok:false});
 if(env("TURNIA_BOOKING_MAIL_ENABLED")!=="true")return reply(503,{ok:false,mode:"disabled"});
 const provider=env("TURNIA_BOOKING_RESEND_KEY"),from=env("TURNIA_BOOKING_FROM");
 let origin:URL,rid:string;
 try{
 origin=new URL(env("TURNIA_BOOKING_SITE_URL"));if(origin.protocol!=="https:"||origin.username||origin.password||!provider||!from||/[\r\n]/.test(from))throw Error("configuration");
 const reader=req.body?.getReader();if(!reader)return reply(400,{ok:false});
 let raw="",size=0;const decoder=new TextDecoder();
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>1024){await reader.cancel();return reply(413,{ok:false});}raw+=decoder.decode(value,{stream:true});}
 raw+=decoder.decode();rid=JSON.parse(raw).restaurant_id;
 if(typeof rid!=="string"||!/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(rid))return reply(400,{ok:false});
 }catch{return reply(400,{ok:false});}
 let job;
 try{job=await rpc("turnia_booking_mail_claim",{p_restaurant:rid});if(job?.deferred===true)return reply(200,{ok:true,processed:0,deferred:true,reason:job.reason==="budget"?"budget":"not_configured"});
 if(!job||job.skipped)return reply(200,{ok:true,processed:0});}catch{return reply(503,{ok:false});}
 const ids={p_job:job.id,p_attempt:job.attempt_id};
 let outcome="uncertain",remote:string|null=null;
 try{
 const token=randomToken(),prepared=await rpc("turnia_booking_mail_prepare",{...ids,p_hash:await hash(token)});
 if(prepared?.ok!==true)outcome="skipped";
 else{
 const restaurant=String(job.restaurant_name),name=String(job.name),when=String(job.local_start).replace(/^(\d{4})-(\d{2})-(\d{2}) (\d{2}:\d{2})$/,"$3/$2/$1 a las $4")+" (hora de Santiago)",party=job.party_size===1?"1 persona":String(job.party_size)+" personas";
 let subject="",message="",link:URL|null=null,linkLabel="";
 if(job.kind==="verify"){subject="Verifica tu solicitud de reserva";message="Confirma tu correo para que "+restaurant+" pueda revisar tu solicitud para "+party+" el "+when+". Esto no confirma una mesa. Si no hiciste la solicitud, ignora este correo.";linkLabel="Verificar solicitud";link=new URL("/reservar-preferencias.html",origin);link.hash=new URLSearchParams({action:"verify",token}).toString();}
 else if(job.kind==="accepted"){subject=job.updated===true?"Tu reserva fue actualizada":"Tu reserva está confirmada";message=restaurant+(job.updated===true?" actualizó tu reserva para ":" ha confirmado tu reserva para ")+party+" el "+when+".";if(prepared.cancel_link===true){linkLabel="Cancelar reserva";link=new URL("/reservar-preferencias.html",origin);link.hash=new URLSearchParams({action:"cancel",token}).toString();message+=" Puedes cancelar en línea hasta dos horas antes del horario reservado. El enlace te pedirá confirmar la cancelación.";}}
 else if(job.kind==="declined"){subject="Actualización de tu solicitud";message=restaurant+" no pudo confirmar tu solicitud para el "+when+". No tienes una reserva confirmada.";}
 else if(job.kind==="cancelled"){subject="Tu reserva fue cancelada";message="La reserva en "+restaurant+" para "+party+" el "+when+" ha sido cancelada. Si deseas otra fecha, contacta al restaurante.";}
 else if(job.kind==="reminder"){subject="Recordatorio de tu reserva";message="Te esperamos en "+restaurant+" el "+when+", para "+party+". Para cambios, contacta al restaurante.";}
 else throw Error("invalid kind");
 const text="Hola "+name+",\n\n"+message+(link?"\n\n"+linkLabel+"\n"+link.href:"")+"\n\nTurnia · Gestión de reservas";
 const html='<div style="font:16px/1.5 Arial,sans-serif;max-width:520px;margin:auto;padding:24px;color:#14283f"><p style="color:#086870;font-size:13px;letter-spacing:2px">TURNIA · RESERVAS</p><h1>'+escape(restaurant)+'</h1><p>Hola '+escape(name)+',</p><p>'+escape(message)+'</p>'+(link?'<p><a style="display:inline-block;background:#14283f;color:#fff;border-radius:10px;padding:14px 20px;text-decoration:none" href="'+escape(link.href)+'">'+escape(linkLabel)+'</a></p>':'')+'<hr><small>Este mensaje se refiere únicamente a tu reserva.</small></div>';
 const r=await fetch("https://api.resend.com/emails",{method:"POST",headers:{Authorization:"Bearer "+provider,"Content-Type":"application/json","Idempotency-Key":"turnia-booking-"+job.id},body:JSON.stringify({from,to:[job.email],subject,text,html}),signal:AbortSignal.timeout(15000)});
 if(r.ok){const b=await r.json();if(validProviderId(b?.id)){outcome="accepted";remote=b.id;}}
 else if([400,401,403,422,429].includes(r.status))outcome="failed";
 }
 }catch{/* Ambiguous provider result: do not automatically retry. */}
 try{if(!await rpc("turnia_booking_mail_finish",{...ids,p_outcome:outcome,p_provider_id:remote}))return reply(503,{ok:false});}catch{return reply(503,{ok:false});}
 return reply(200,{ok:true,processed:1,outcome});
});
