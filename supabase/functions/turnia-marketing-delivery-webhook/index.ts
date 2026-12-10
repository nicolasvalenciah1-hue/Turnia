import {env,rpc} from "../_shared/marketing-mail.ts";
// Verify exact bytes with Web Crypto, timestamp tolerance and provider message ID.
Deno.serve(async(req:Request)=>{
 const reply=(status:number)=>new Response(null,{status,headers:{"Cache-Control":"no-store"}});
 if(req.method!=="POST")return reply(405);
 const secret=env("TURNIA_MARKETING_WEBHOOK_SECRET");
 if(!secret.startsWith("whsec_"))return reply(503);
 const id=req.headers.get("svix-id")||"",stamp=req.headers.get("svix-timestamp")||"",sig=req.headers.get("svix-signature")||"";
 if(!/^[A-Za-z0-9_-]{1,200}$/.test(id)||!/^\d{1,12}$/.test(stamp)||Math.abs(Date.now()/1000-Number(stamp))>300||!sig||sig.length>4096)return reply(401);
 let raw:Uint8Array;
 try{
 const reader=req.body?.getReader();if(!reader)return reply(400);
 const chunks:Uint8Array[]=[];let size=0;
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>65536){await reader.cancel();return reply(413);}chunks.push(value);}
 raw=new Uint8Array(size);let offset=0;for(const c of chunks){raw.set(c,offset);offset+=c.length;}
 const key=await crypto.subtle.importKey("raw",Uint8Array.from(atob(secret.slice(6)),x=>x.charCodeAt(0)),{name:"HMAC",hash:"SHA-256"},false,["verify"]);
 const prefix=new TextEncoder().encode(id+"."+stamp+".");const signed=new Uint8Array(prefix.length+raw.length);signed.set(prefix);signed.set(raw,prefix.length);
 let ok=false;for(const item of sig.split(/\s+/)){if(!item.startsWith("v1,"))continue;try{const bytes=Uint8Array.from(atob(item.slice(3)),x=>x.charCodeAt(0));if(await crypto.subtle.verify("HMAC",key,bytes,signed))ok=true;}catch{/* malformed signature */}}
 if(!ok)return reply(401);
 }catch{return reply(400);}
 let event;
 try{event=JSON.parse(new TextDecoder("utf-8",{fatal:true}).decode(raw));}catch{return reply(400);}
 const kind=typeof event?.type==="string"&&event.type.startsWith("email.")?event.type.slice(6):"";
 if(!["delivered","delivery_delayed","bounced","complained","failed","suppressed"].includes(kind))return reply(204);
 const pid=event?.data?.email_id,occurred=event?.created_at;
 if(typeof pid!=="string"||pid.length<1||pid.length>200||typeof occurred!=="string"||!Number.isFinite(Date.parse(occurred)))return reply(400);
 try{
 const result=await rpc("turnia_delivery_record",{p_event_id:id,p_provider_id:pid,p_kind:kind,p_occurred_at:occurred});
 if(result==="recorded"||result==="duplicate")return reply(204);
 if(result==="invalid")return reply(400);
 // Receipt can arrive before the worker stores the provider ID. Retry/reconcile.
 return reply(503);
 }catch{return reply(503);}
});
