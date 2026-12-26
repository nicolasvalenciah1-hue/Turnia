const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="marketingCoupons"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#marketingCoupons');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-coupons.js','utf8'));w.confirm=()=>true;
 const calls=[],code='a'.repeat(32);
 const editor=w.TurniaCoupons.create({root,rpc:async(name,args)=>{calls.push({name,args});if(name==='turnia_coupon_validate')return {status:'valid',title:'<img src=x>',discount:10,terms:'Una visita'};if(name==='turnia_coupon_redeem')return {status:'redeemed',discount_amount:2500};return {enabled:false,total:0,counts:{},coupons:[]};}});
 editor.setContext({rid:'local-a',userId:'owner',name:'Local A',allowed:true});await flush();
 assert.equal(root.querySelector('#couponIssue fieldset').disabled,true);
 let f=root.querySelector('#couponValidate');f.elements.code.value=code;f.dispatchEvent(new w.Event('submit',{cancelable:true,bubbles:true}));await flush();
 assert(root.querySelector('#couponRedeem'));assert.equal(root.querySelector('img'),null);
 f=root.querySelector('#couponRedeem');f.elements.subtotal.value='25000';f.dispatchEvent(new w.Event('submit',{cancelable:true,bubbles:true}));await flush();
 assert(calls.some(c=>c.name==='turnia_coupon_redeem'&&c.args.p_code===code&&c.args.p_subtotal===25000));
 assert.equal(root.querySelector('#couponRedeem'),null);
 editor.setContext({rid:'local-b',userId:'worker',allowed:false});assert.equal(root.textContent,'');
 dom.window.close();console.log('PASS coupon UI: disabled issuance, validation, redemption and tenant reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
