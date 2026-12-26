// Never log the response token, the secret, or Cloudflare's response.
export async function verifyTurnstile(secret:string, response:string, origin:string, action:string){
  if(!secret) return 503;
  if(typeof response!=='string'||!response.trim()||response.length>2048) return 400;
  try {
    const check=await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify",{
      method:"POST",body:new URLSearchParams({secret,response}),signal:AbortSignal.timeout(8000)
    });
    if(!check.ok) return 503;
    const result=await check.json();
    if(result.success===true && result.hostname===new URL(origin).hostname && result.action===action) return 200;
    if(Array.isArray(result['error-codes']) && result['error-codes'].some((v:string)=>
      ['missing-input-secret','invalid-input-secret','internal-error'].includes(v))) return 503;
    return 400;
  }catch{return 503;}
}

// Only consumes a dedicated check token. This path has no database or mail dependencies.
export async function checkOnly(req:Request,headers:Record<string,string>,secret:string,origin:string,action:'check_booking'|'check_club'){
  const reply=(status:number)=>new Response(JSON.stringify({verified:status===200,action}),{
    status,headers:{...headers,'Content-Type':'application/json','Cache-Control':'no-store'}
  });
  if(req.headers.get('content-type')?.split(';')[0].trim()!=='application/json')return reply(415);
  const reader=req.body?.getReader();
  if(!reader)return reply(400);
  try{
    const decoder=new TextDecoder('utf-8',{fatal:true});
    let raw='',size=0;
    while(true){
      const {done,value}=await reader.read();
      if(done)break;
      size+=value.byteLength;
      if(size>4096){await reader.cancel();return reply(413);}
      raw+=decoder.decode(value,{stream:true});
    }
    const b=JSON.parse(raw+decoder.decode());
    if(!b||Object.keys(b).length!==1||typeof b.captcha!=='string'||!/^\S{1,2048}$/.test(b.captcha))return reply(400);
    return reply(await verifyTurnstile(secret,b.captcha,origin,action));
  }catch{return reply(400);}
}
