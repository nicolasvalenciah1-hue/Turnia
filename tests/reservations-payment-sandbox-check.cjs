const assert=require('node:assert/strict'),path=require('node:path'),{pathToFileURL}=require('node:url'),{createHmac}=require('node:crypto');
(async()=>{
 const m=await import(pathToFileURL(path.join(__dirname,'../supabase/functions/_shared/booking-mercadopago-sandbox.ts')).href);
 const q={id:'00000000-0000-4000-8000-000000000001',amount_clp:20000,expires_at:new Date(Date.now()+15*60000).toISOString()};
 const calls=[];let payment={id:123,live_mode:false,collector_id:456,external_reference:q.id,currency_id:'CLP',transaction_amount:20000,status:'approved',date_approved:new Date().toISOString(),transaction_amount_refunded:0};
 const c={token:'TEST-synthetic123456789',collectorId:'456',returnOrigin:'https://turnia.test',transport:async(url,args)=>{calls.push({url,args});return Response.json(url.endsWith('/checkout/preferences')?{id:'pref-test',external_reference:q.id,sandbox_init_point:'https://sandbox.mercadopago.com/checkout/pay?pref_id=pref-test'}:payment);}};
 assert.throws(()=>m.preferenceBody(q,{...c,token:'APP_USR-not-allowed'}),/test credentials/);assert.equal(calls.length,0);
 const b=m.preferenceBody(q,c);assert.equal(b.items[0].unit_price,20000);assert.equal(b.external_reference,q.id);assert.equal(b.expires,true);
 assert.match((await m.createTestPreference(q,c)).sandboxUrl,/^https:\/\/sandbox\.mercadopago\.com\//);
 assert.equal((await m.readVerifiedTestPayment(q,c,'123')).state,'approved');
 payment={...payment,transaction_amount:1};assert.equal((await m.readVerifiedTestPayment(q,c,'123')).state,'review');
 payment={...payment,transaction_amount:20000,live_mode:true};assert.equal((await m.readVerifiedTestPayment(q,c,'123')).state,'review');
 payment={...payment,live_mode:false,collector_id:999};assert.equal((await m.readVerifiedTestPayment(q,c,'123')).state,'review');
 payment={...payment,collector_id:456,date_approved:new Date(Date.parse(q.expires_at)+1000).toISOString()};assert.equal((await m.readVerifiedTestPayment(q,c,'123')).state,'review');
 const secret='synthetic-secret-for-tests',ts=String(Math.floor(Date.now()/1000)),rid='test-request',sign=(t)=>'ts='+t+',v1='+createHmac('sha256',secret).update('id:123;request-id:'+rid+';ts:'+t+';').digest('hex');
 assert.equal(await m.validPaymentSignature(secret,'123',rid,sign(ts)),true);assert.equal(await m.validPaymentSignature(secret,'124',rid,sign(ts)),false);assert.equal(await m.validPaymentSignature(secret,'123',rid,sign(String(Number(ts)-600))),false);
 console.log('PASS Mercado Pago sandbox contract: explicit test credentials, CLP quote, verified collector/reference/mode, signature and no real network');
})().catch(e=>{console.error(e);process.exitCode=1;});
