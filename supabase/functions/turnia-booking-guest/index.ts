import {checkOnly,verifyTurnstile} from "../_shared/turnstile.ts";
import {env,rpc} from "../_shared/marketing-mail.ts";
const uuid=(v:unknown)=>typeof v==="string"&&/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
function validDate(v:unknown):v is string{
 if(typeof v!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(v)||v.startsWith("0000"))return false;
 const date=new Date(v+"T00:00:00Z");
 return Number.isFinite(date.getTime())&&date.toISOString().slice(0,10)===v;
}
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")||"",allowed=env("TURNIA_BOOKING_ALLOWED_ORIGINS").split(",").map(x=>x.trim()).filter(Boolean);
 const headers:Record<string,string>={"Cache-Control":"no-store","Vary":"Origin","Content-Type":"application/json"};
 if(allowed.includes(origin)){headers["Access-Control-Allow-Origin"]=origin;headers["Access-Control-Allow-Methods"]="POST, OPTIONS";headers["Access-Control-Allow-Headers"]="apikey, content-type";}
 const reply=(status:number,body:unknown=null)=>new Response(status===204?null:JSON.stringify(body),{status,headers});
 if(!allowed.includes(origin))return reply(403);
 if(req.method==="OPTIONS")return reply(204);
 if(req.method!=="POST")return reply(405);
 const secret=env("TURNSTILE_SECRET_KEY");
 if(new URL(req.url).search==="?check=turnstile")return checkOnly(req,headers,secret,origin,"check_booking");
 if(!secret)return reply(503);
 try{
 if(!req.headers.get("content-type")?.startsWith("application/json"))return reply(415);
 const reader=req.body?.getReader();if(!reader)return reply(400);let size=0;let raw="";const decoder=new TextDecoder();
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>8192){await reader.cancel();return reply(413);}raw+=decoder.decode(value,{stream:true});}raw+=decoder.decode();
 let b;
 try{b=JSON.parse(raw);}catch{return reply(400);}
 if(!b||!uuid(b.code))return reply(400);
 // The separately enabled online-receipt channel never uses the email queue.
 if(b.action==="web_status"){
  if(!uuid(b.request_id))return reply(400);
  const receipt=await rpc("turnia_booking_web_status",{p_code:b.code,p_request:b.request_id});
  return receipt?reply(200,receipt):reply(404);
 }
 if(b.action==="web_config"){
  const cfg=await rpc("turnia_booking_web_config",{p_code:b.code});
  return cfg?reply(200,cfg):reply(404);
 }
 if(b.action==="web_slots"||b.action==="web_request"){
  if(!Number.isInteger(b.guests)||b.guests<1||b.guests>40||typeof b.captcha!=="string"||!b.captcha||b.captcha.length>2048)return reply(400);
  const lookup=b.action==="web_slots";
  if(lookup&&!validDate(b.date))return reply(400);
  if(!lookup&&(!uuid(b.request_id)||!uuid(b.table)||typeof b.name!=="string"||!b.name.trim()||b.name.length>100||
    b.privacy_ack!==true||b.notice?.purpose!=="booking"||b.notice.code!==b.code.toLowerCase()||typeof b.notice.text!=="string"||!b.notice.text.trim()||
    typeof b.start!=="string"||!validDate(b.start.slice(0,10))||!/^T(?:[01]\d|2[0-3]):[0-5]\d$/.test(b.start.slice(10))||"email" in b))return reply(400);
  if(!lookup&&b.phone!==undefined&&(typeof b.phone!=="string"||b.phone.length>32||!/^\+?[0-9 ()-]{7,32}$/.test(b.phone)||!/^\d{7,15}$/.test(b.phone.replace(/\D/g,""))))return reply(400);
  if(!lookup&&b.contact_email!==undefined&&(typeof b.contact_email!=="string"||b.contact_email.length>160||!/^[-A-Za-z0-9._+%]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+$/.test(b.contact_email)))return reply(400);
  const checked=await verifyTurnstile(secret,b.captcha,origin,lookup?"booking_slots":"booking_request");
  if(checked!==200)return reply(checked);
  if(lookup){
   const result=await rpc("turnia_booking_web_slots",{p_code:b.code,p_date:b.date,p_guests:b.guests});
   return result?reply(200,result):reply(404);
  }
  const result=await rpc("turnia_booking_web_request",{p_code:b.code,p_request:b.request_id,p_name:b.name,p_guests:b.guests,p_start:b.start,p_table:b.table,p_notice:b.notice,...(b.phone||b.contact_email?{p_phone:b.phone??null,p_contact_email:b.contact_email??null}:{})});
  return result===true?reply(202,{received:true,confirmed:false}):reply(409,{received:false});
 }
 if(env("TURNIA_BOOKING_REQUESTS_READY")!=="true")return reply(503);
 if(b.action==="config"){const cfg=await rpc("turnia_booking_guest_config",{p_code:b.code});return cfg?reply(200,cfg):reply(404);}
 if(!["slots","request","resend"].includes(b.action)||(b.action!=="resend"&&(!Number.isInteger(b.guests)||b.guests<1||b.guests>40))||typeof b.captcha!=="string"||!b.captcha||b.captcha.length>2048)return reply(400);
 if(b.action==="slots"){
  if(!validDate(b.date))return reply(400);
 }else{
  if(!uuid(b.request_id)||typeof b.email!=="string"||b.email.length>254||!(/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email.trim())))return reply(400);
  if(b.action==="request"&&(typeof b.name!=="string"||!b.name.trim()||b.name.length>100||b.privacy_ack!==true||
   b.notice?.purpose!=="booking"||b.notice.code!==b.code.toLowerCase()||typeof b.notice.text!=="string"||!b.notice.text.trim()||
    typeof b.start!=="string"||!validDate(b.start.slice(0,10))||!/^T(?:[01]\d|2[0-3]):[0-5]\d$/.test(b.start.slice(10))))return reply(400);
 }
 const checked=await verifyTurnstile(secret,b.captcha,origin,"booking_"+b.action);
 if(checked!==200)return reply(checked);
 if(b.action==="resend"){
 await rpc("turnia_booking_guest_resend",{p_code:b.code,p_request:b.request_id,p_email:b.email});
 return reply(202,{received:true});
 }
 if(b.action==="slots"){
 const result=await rpc("turnia_booking_guest_slots",{p_code:b.code,p_date:b.date,p_guests:b.guests});return result?reply(200,result):reply(400);
 }
 const result=await rpc("turnia_booking_guest_request",{p_code:b.code,p_request:b.request_id,p_name:b.name,p_email:b.email,p_guests:b.guests,p_start:b.start,p_notice:b.notice});
 return result===true?reply(202,{received:true,confirmed:false}):reply(409,{received:false});
 }catch(error){
  if(error instanceof Error&&error.message==="notice_changed")return reply(412,{received:false});
  return reply(503);
 }
});
