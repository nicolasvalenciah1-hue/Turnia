// Isolated Checkout Pro adapter for Work's controlled sandbox tests.
 // Not imported by a deployed Edge endpoint. Never writes booking/payment records.
 // No real credentials or account IDs; transport must be explicitly supplied.
type Quote={id:string,amount_clp:number,expires_at:string};
type Sandbox={token:string,collectorId:string,returnOrigin:string,transport:typeof fetch};
const uuid=/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i;
function config(c:Sandbox){
 if(!/^TEST-[A-Za-z0-9_-]{10,}$/.test(c.token)||!/^\d{1,20}$/.test(c.collectorId)||typeof c.transport!=="function")throw Error("Only explicitly configured test credentials");
 const u=new URL(c.returnOrigin);
 if(u.protocol!=="https:"||u.username||u.password||u.pathname!=="/"||u.search||u.hash)throw Error("Invalid return origin");
 return u;
}
function validateQuote(q:Quote,now=Date.now()){
 const end=Date.parse(q.expires_at);
 if(!uuid.test(q.id)||!Number.isInteger(q.amount_clp)||q.amount_clp<1||q.amount_clp>4000000||!Number.isFinite(end)||end<=now||end>now+30*60000)throw Error("Invalid or expired quote");
}
export function preferenceBody(q:Quote,c:Sandbox,now=Date.now()){
 const origin=config(c);validateQuote(q,now);
 const returnUrl=new URL("/reservar-pago-prueba.html",origin).href;
 return {items:[{id:q.id,title:"Garantía de reserva — PRUEBA",quantity:1,currency_id:"CLP",unit_price:q.amount_clp}],external_reference:q.id,expires:true,expiration_date_from:new Date(now).toISOString(),expiration_date_to:new Date(q.expires_at).toISOString(),back_urls:{success:returnUrl,pending:returnUrl,failure:returnUrl}};
}
export async function createTestPreference(q:Quote,c:Sandbox){
 const body=preferenceBody(q,c);
 const r=await c.transport("https://api.mercadopago.com/checkout/preferences",{method:"POST",headers:{Authorization:"Bearer "+c.token,"Content-Type":"application/json"},body:JSON.stringify(body),signal:AbortSignal.timeout(15000)});
 if(!r.ok)throw Error("Test preference not verified; reconcile before retry");
 const v=await r.json();const url=new URL(String(v.sandbox_init_point||""));
 if(url.protocol!=="https:"||url.hostname!=="sandbox.mercadopago.com"||url.username||url.password||typeof v.id!=="string"||!v.id||v.external_reference!==q.id)throw Error("Invalid sandbox response");
 return {preferenceId:v.id,sandboxUrl:url.href};
}
export async function validPaymentSignature(secret:string,paymentId:string,requestId:string,signature:string,now=Date.now()){
 if(secret.length<16||!/^\d{1,20}$/.test(paymentId)||!/^[A-Za-z0-9-]{1,100}$/.test(requestId)||signature.length>512)return false;
 const parts=signature.split(",").map(x=>x.trim());
 const ts=parts.filter(x=>x.startsWith("ts=")),v=parts.filter(x=>x.startsWith("v1="));
 if(ts.length!==1||v.length!==1||!/^ts=\d{10,13}$/.test(ts[0])||!/^v1=[a-f0-9]{64}$/i.test(v[0]))return false;
 const stamp=ts[0].slice(3),n=Number(stamp),ms=stamp.length===13?n:n*1000;
 if(!Number.isFinite(ms)||Math.abs(now-ms)>5*60000)return false;
 const key=await crypto.subtle.importKey("raw",new TextEncoder().encode(secret),{name:"HMAC",hash:"SHA-256"},false,["verify"]);
 const sig=Uint8Array.from(v[0].slice(3).match(/../g)!,s=>parseInt(s,16));
 return crypto.subtle.verify("HMAC",key,sig,new TextEncoder().encode("id:"+paymentId+";request-id:"+requestId+";ts:"+stamp+";"));
}
export async function readVerifiedTestPayment(q:Quote,c:Sandbox,paymentId:string){
 config(c);
 if(!uuid.test(q.id)||!Number.isInteger(q.amount_clp)||q.amount_clp<1||!/^\d{1,20}$/.test(paymentId))throw Error("Invalid payment lookup");
 const r=await c.transport("https://api.mercadopago.com/v1/payments/"+paymentId,{headers:{Authorization:"Bearer "+c.token},signal:AbortSignal.timeout(15000)});
 if(!r.ok)throw Error("Payment lookup unavailable");
 const v=await r.json();
 if(String(v.id)!==paymentId||v.live_mode!==false||String(v.collector_id)!==c.collectorId||v.external_reference!==q.id||v.currency_id!=="CLP"||typeof v.transaction_amount!=="number"||v.transaction_amount!==q.amount_clp)return {state:"review",paymentId};
 if(v.status==="approved"){
 const paid=Date.parse(v.date_approved),end=Date.parse(q.expires_at);
 if(!Number.isFinite(paid)||!Number.isFinite(end)||paid>end||Number(v.transaction_amount_refunded||0)>0)return {state:"review",paymentId};
 return {state:"approved",paymentId};
 }
 if(["pending","in_process","authorized"].includes(v.status))return {state:"pending",paymentId};
 if(["rejected","cancelled"].includes(v.status))return {state:"rejected",paymentId};
 if(v.status==="refunded"&&v.transaction_amount_refunded===q.amount_clp)return {state:"refunded",paymentId};
 return {state:"review",paymentId};
}
