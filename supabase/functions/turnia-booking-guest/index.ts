import {env,rpc} from "../_shared/marketing-mail.ts";
const uuid=(v:unknown)=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")||"",allowed=env("TURNIA_BOOKING_ALLOWED_ORIGINS").split(",").map(x=>x.trim()).filter(Boolean);
 const headers:Record<string,string>={"Cache-Control":"no-store","Vary":"Origin","Content-Type":"application/json"};
 if(allowed.includes(origin)){headers["Access-Control-Allow-Origin"]=origin;headers["Access-Control-Allow-Methods"]="POST, OPTIONS";headers["Access-Control-Allow-Headers"]="apikey, content-type";}
 const reply=(status:number,body:unknown=null)=>new Response(status===204?null:JSON.stringify(body),{status,headers});
 if(!allowed.includes(origin))return reply(403);
 if(req.method==="OPTIONS")return reply(204);
 if(req.method!=="POST")return reply(405);
 if(env("TURNIA_BOOKING_REQUESTS_READY")!=="true")return reply(503);
 try{
 if(!req.headers.get("content-type")?.startsWith("application/json"))return reply(415);
 const reader=req.body?.getReader();if(!reader)return reply(400);let size=0;let raw="";const decoder=new TextDecoder();
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>8192){await reader.cancel();return reply(413);}raw+=decoder.decode(value,{stream:true});}raw+=decoder.decode();
 const b=JSON.parse(raw);if(!b||!uuid(b.code))return reply(400);
 if(b.action==="config"){const cfg=await rpc("turnia_booking_guest_config",{p_code:b.code});return cfg?reply(200,cfg):reply(404);}
 if(!["slots","request","resend"].includes(b.action)||(b.action!=="resend"&&(!Number.isInteger(b.guests)||b.guests<1||b.guests>40))||typeof b.captcha!=="string"||!b.captcha||b.captcha.length>2048)return reply(400);
 const secret=env("TURNSTILE_SECRET_KEY");if(!secret)return reply(503);
 const verification=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{method:"POST",body:new URLSearchParams({secret,response:b.captcha}),signal:AbortSignal.timeout(8000)});
 if(!verification.ok)return reply(503);
 const verified=await verification.json();if(verified.success!==true||verified.hostname!==new URL(origin).hostname||verified.action!=="booking_"+b.action)return reply(400);
 if(b.action==="resend"){
 if(!uuid(b.request_id)||typeof b.email!=="string"||b.email.length>254||!(/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email.trim())))return reply(400);
 await rpc("turnia_booking_guest_resend",{p_code:b.code,p_request:b.request_id,p_email:b.email});
 return reply(202,{received:true});
 }
 if(b.action==="slots"){
 if(typeof b.date!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(b.date))return reply(400);
 const result=await rpc("turnia_booking_guest_slots",{p_code:b.code,p_date:b.date,p_guests:b.guests});return result?reply(200,result):reply(400);
 }
 if(!uuid(b.request_id)||typeof b.name!=="string"||!b.name.trim()||b.name.length>100||typeof b.email!=="string"||b.email.length>254||!(/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email.trim()))||typeof b.start!=="string"||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(b.start)||b.privacy_ack!==true)return reply(400);
 const result=await rpc("turnia_booking_guest_request",{p_code:b.code,p_request:b.request_id,p_name:b.name,p_email:b.email,p_guests:b.guests,p_start:b.start});
 return result===true?reply(202,{received:true,confirmed:false}):reply(409,{received:false});
 }catch{return reply(503);}
});
