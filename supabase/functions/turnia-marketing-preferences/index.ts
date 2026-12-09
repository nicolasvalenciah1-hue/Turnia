import {env,hash,rpc} from "../_shared/marketing-mail.ts";
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin")||"",allowed=env("TURNIA_MARKETING_ALLOWED_ORIGINS").split(",").map(x=>x.trim()).filter(Boolean);
 const headers:Record<string,string>={"Vary":"Origin","Cache-Control":"no-store","Content-Type":"application/json"};
 if(allowed.includes(origin)){headers["Access-Control-Allow-Origin"]=origin;headers["Access-Control-Allow-Methods"]="POST, OPTIONS";headers["Access-Control-Allow-Headers"]="apikey, content-type";}
 const reply=(status:number,ok=false)=>new Response(status===204?null:JSON.stringify({ok}),{status,headers});
 if(!allowed.includes(origin))return reply(403);
 if(req.method==="OPTIONS")return reply(204);
 if(req.method!=="POST")return reply(405);
 if(!req.headers.get("content-type")?.startsWith("application/json"))return reply(415);
 if(Number(req.headers.get("content-length")||0)>1024)return reply(413);
 try{
  const reader=req.body?.getReader();if(!reader)return reply(400);
  let size=0;const chunks:Uint8Array[]=[];
  while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>1024){await reader.cancel();return reply(413);}chunks.push(value);}
  const bytes=new Uint8Array(size);let offset=0;for(const c of chunks){bytes.set(c,offset);offset+=c.length;}
  const b=JSON.parse(new TextDecoder().decode(bytes));
  if(!b||typeof b.token!=="string"||!(/^[0-9a-f]{64}$/.test(b.token))||!["confirm","unsubscribe"].includes(b.action))return reply(400);
  // Opt-outs remain available even when registration and delivery are paused.
  const result=await rpc("turnia_marketing_consume",{p_hash:await hash(b.token),p_action:b.action});
  return reply(result===true?200:400,result===true);
 }catch{return reply(503);}
});
