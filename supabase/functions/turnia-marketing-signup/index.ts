import {checkOnly,verifyTurnstile} from "../_shared/turnstile.ts";
// Keep signup disabled until confirmation delivery and privacy controls have been verified.
// No credentials or personal data are written to logs.
const env=(name:string)=>Deno.env.get(name)||"";
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")||"";
 const allowed=env("TURNIA_MARKETING_ALLOWED_ORIGINS").split(",").map(x=>x.trim()).filter(Boolean);
 const cors:Record<string,string>={"Vary":"Origin","Cache-Control":"no-store"};
 if(allowed.includes(origin)){
  cors["Access-Control-Allow-Origin"]=origin;
  cors["Access-Control-Allow-Methods"]="POST, OPTIONS";
  cors["Access-Control-Allow-Headers"]="apikey, content-type";
 }
 const reply=(status:number)=>new Response(status===204?null:JSON.stringify({ok:status===202}),{status,headers:{...cors,"Content-Type":"application/json"}});
 if(!allowed.includes(origin))return reply(403);
 if(req.method==="OPTIONS")return reply(204);
 if(req.method!=="POST")return reply(405);
 const secret=env("TURNSTILE_SECRET_KEY"), role=env("SUPABASE_SERVICE_ROLE_KEY"), base=env("SUPABASE_URL");
 if(new URL(req.url).search==="?check=turnstile")return checkOnly(req,cors,secret,origin,"check_club");
 const club=new URL(req.url).search==="?club=join";
 // A local club entry is not an email subscription. The marketing path retains its gate.
 // Hard operational gate: don't collect real contacts until confirmation delivery is operational.
 if((!club&&env("TURNIA_MARKETING_CONFIRMATION_READY")!=="true")||!secret||!role||!base)return reply(503);
 try{
  if(!req.headers.get("content-type")?.startsWith("application/json"))return reply(415);
  if(Number(req.headers.get("content-length")||0)>8192)return reply(413);
  const reader=req.body?.getReader(); if(!reader)return reply(400);
  let size=0;const chunks:Uint8Array[]=[];
  while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>8192){await reader.cancel();return reply(413);}chunks.push(value);}
  const bytes=new Uint8Array(size);let offset=0;for(const chunk of chunks){bytes.set(chunk,offset);offset+=chunk.length;}
  let b;
  try{b=JSON.parse(new TextDecoder("utf-8",{fatal:true}).decode(bytes));}catch{return reply(400);}
  if(club){
   if(!b||typeof b.code!=="string"||!/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(b.code)||
    typeof b.name!=="string"||b.name.length>100||typeof b.email!=="string"||b.email.length>254||
    (!b.name.trim()&&!b.email.trim())||(b.email.trim()&&!/^[^\s@]+@[^\s@]+[.][^\s@]+$/.test(b.email.trim()))||
    b.consent!==true||b.notice?.purpose!=="club"||b.notice.code!==b.code.toLowerCase()||b.notice.version!=="club-1"||
    typeof b.notice.text!=="string"||!b.notice.text.trim())return reply(400);
   if(!((b.month===null&&b.day===null)||(Number.isInteger(b.month)&&Number.isInteger(b.day)&&b.month>=1&&b.month<=12&&b.day>=1&&b.day<=[31,29,31,30,31,30,31,31,30,31,30,31][b.month-1])))return reply(400);
   const checked=await verifyTurnstile(secret,b.captcha,origin,"club_join");
   if(checked!==200)return reply(checked);
   const result=await fetch(base+"/rest/v1/rpc/turnia_menu_club_join",{method:"POST",headers:{apikey:role,Authorization:"Bearer "+role,"Content-Type":"application/json"},
    body:JSON.stringify({p_code:b.code,p_name:b.name.trim(),p_email:b.email.trim(),p_month:b.month,p_day:b.day,p_consent:true,p_notice:b.notice}),signal:AbortSignal.timeout(8000)});
   if(result.status===412||result.status===429)return reply(result.status);
   if(!result.ok)return reply(503);
   return reply(await result.json()===true?202:400);
  }
  if(!b||typeof b!=="object"||typeof b.code!=="string"||!(/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(b.code||""))||
   typeof b.name!=="string"||b.name.trim().length<1||b.name.length>100||
   typeof b.email!=="string"||b.email.length>254||!(/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(b.email.trim()))||
   b.consent!==true||b.notice?.purpose!=="marketing"||b.notice.code!==b.code.toLowerCase()||b.notice.version!==b.version||
   typeof b.notice.text!=="string"||!b.notice.text.trim()||typeof b.version!=="string"||!b.version.trim()||b.version.length>100||typeof b.captcha!=="string"||b.captcha.length<1||b.captcha.length>2048)return reply(400);
  if(!((b.month===null&&b.day===null)||(Number.isInteger(b.month)&&Number.isInteger(b.day)&&b.month>=1&&b.month<=12&&b.day>=1&&b.day<=[31,29,31,30,31,30,31,31,30,31,30,31][b.month-1])))return reply(400);
  const checked=await verifyTurnstile(secret,b.captcha,origin,"marketing_signup");
  if(checked!==200)return reply(checked);
  const result=await fetch(base+"/rest/v1/rpc/turnia_marketing_request",{method:"POST",headers:{apikey:role,Authorization:"Bearer "+role,"Content-Type":"application/json"},body:JSON.stringify({p_code:b.code,p_name:b.name,p_email:b.email,p_month:b.month,p_day:b.day,p_consent:true,p_version:b.version,p_notice:b.notice}),signal:AbortSignal.timeout(8000)});
  if(result.status===412)return reply(412);
  if(!result.ok)return reply(503);
  if(await result.json()!==true)return reply(400);
  return reply(202);
 }catch{return reply(503);}
});
