// Server only. Do not log request bodies, tokens or provider responses.
// A successful HTTP status alone cannot identify a message for reconciliation.
export function validProviderId(value:unknown):value is string{
 return typeof value==="string"&&value.length>0&&value.length<=200&&!/[\s\x00-\x1f\x7f]/.test(value);
}
export const env=(name:string)=>Deno.env.get(name)||"";
export const hex=(b:Uint8Array)=>Array.from(b,x=>x.toString(16).padStart(2,"0")).join("");
export const randomToken=()=>hex(crypto.getRandomValues(new Uint8Array(32)));
export const hash=async(value:string)=>hex(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(value))));
export async function rpc(name:string,args:Record<string,unknown>={}){
 const role=env("SUPABASE_SERVICE_ROLE_KEY"),base=env("SUPABASE_URL");
 if(!role||!base)throw Error("configuration");
 const r=await fetch(base+"/rest/v1/rpc/"+name,{method:"POST",headers:{apikey:role,Authorization:"Bearer "+role,"Content-Type":"application/json"},body:JSON.stringify(args),signal:AbortSignal.timeout(8000)});
 if(r.status===412&&name==="turnia_booking_guest_request")throw Error("notice_changed");
 if(!r.ok)throw Error("database");return await r.json();
}
const entities:Record<string,string>={"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"};
export const escape=(s:string)=>s.replace(/[&<>"']/g,c=>entities[c]||c);
export function confirmationTemplate(name:string,restaurant:string,confirm:string,unsubscribe:string){
 const subject="Confirma tu suscripción a "+restaurant.replace(/[\r\n]/g," ").slice(0,80);
 const text="Hola "+name+",\n\nConfirma que deseas recibir novedades y promociones de "+restaurant+". El enlace de confirmación vence en 48 horas.\n"+confirm+"\n\nSi no solicitaste este registro, puedes ignorar este correo o cancelar tu solicitud.\n"+unsubscribe;
 const html='<div style="max-width:560px;margin:auto;padding:24px;font:16px/1.5 Arial,sans-serif;color:#14283f"><p style="font-size:12px;letter-spacing:2px">TURNIA · CLUB DE BENEFICIOS</p><h1>'+escape(restaurant)+'</h1><p>Hola '+escape(name)+',</p><p>Confirma que deseas recibir novedades y promociones de este restaurante. El enlace vence en 48 horas.</p><p><a style="display:inline-block;background:#14283f;color:white;text-decoration:none;padding:14px 22px;border-radius:8px" href="'+escape(confirm)+'">Confirmar suscripción</a></p><p>Si no solicitaste este registro, ignora este mensaje o <a href="'+escape(unsubscribe)+'">cancela tu solicitud</a>.</p><hr><small>Enviado por Turnia en nombre del restaurante.</small></div>';
 return {subject,text,html};
}
