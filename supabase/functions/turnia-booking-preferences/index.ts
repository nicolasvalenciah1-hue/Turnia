import {env,rpc,hash} from "../_shared/marketing-mail.ts";
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")||"",allowed=env("TURNIA_BOOKING_ALLOWED_ORIGINS").split(",").map(x=>x.trim()).filter(Boolean);
 const headers:Record<string,string>={"Cache-Control":"no-store","Vary":"Origin","Content-Type":"application/json"};
 if(allowed.includes(origin)){headers["Access-Control-Allow-Origin"]=origin;headers["Access-Control-Allow-Methods"]="POST, OPTIONS";headers["Access-Control-Allow-Headers"]="apikey, content-type";}
 const reply=(status:number)=>new Response(status===204?null:JSON.stringify({ok:status===200}),{status,headers});
 if(!allowed.includes(origin))return reply(403);
 if(req.method==="OPTIONS")return reply(204);
 if(req.method!=="POST")return reply(405);
 try{
 if(!req.headers.get("content-type")?.startsWith("application/json"))return reply(415);
 const reader=req.body?.getReader();if(!reader)return reply(400);let size=0,raw="";const decoder=new TextDecoder();
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>1024){await reader.cancel();return reply(413);}raw+=decoder.decode(value,{stream:true});}raw+=decoder.decode();
 const b=JSON.parse(raw);
 if(!b||typeof b.token!=="string"||!/^[0-9a-f]{64}$/.test(b.token)||!["verify","cancel"].includes(b.action))return reply(400);
 return reply(await rpc("turnia_booking_consume",{p_hash:await hash(b.token),p_action:b.action})===true?200:400);
 }catch{return reply(503);}
});
