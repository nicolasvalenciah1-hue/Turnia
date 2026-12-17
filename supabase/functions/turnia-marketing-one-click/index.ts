import {hash,rpc} from "../_shared/marketing-mail.ts";
// RFC 8058: only an explicit POST changes consent. GET/link scanners do not.
Deno.serve(async(req:Request)=>{
 const reply=(status:number)=>new Response(null,{status,headers:{"Cache-Control":"no-store","Referrer-Policy":"no-referrer","X-Content-Type-Options":"nosniff"}});
 if(req.method!=="POST")return reply(405);
 const url=new URL(req.url),token=url.searchParams.get("token");
 if(!token||!(/^[0-9a-f]{64}$/.test(token))||url.searchParams.getAll("token").length!==1)return reply(400);
 const type=req.headers.get("content-type")||"";
 if(!/^(application\/x-www-form-urlencoded|multipart\/form-data)(;|$)/i.test(type))return reply(415);
 try{
 const reader=req.body?.getReader();if(!reader)return reply(400);
 const chunks:Uint8Array[]=[];let size=0;
 while(true){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>2048){await reader.cancel();return reply(413);}chunks.push(value);}
 const bytes=new Uint8Array(size);let offset=0;for(const c of chunks){bytes.set(c,offset);offset+=c.length;}
 const form=await new Response(bytes,{headers:{"Content-Type":type}}).formData();
 if(form.getAll("List-Unsubscribe").length!==1||form.get("List-Unsubscribe")!=="One-Click")return reply(400);
 // Never log the URL, token, body, contact or provider response.
 const result=await rpc("turnia_marketing_consume",{p_hash:await hash(token),p_action:"unsubscribe"});
 return reply(result===true?204:400);
 }catch{return reply(503);}
});
