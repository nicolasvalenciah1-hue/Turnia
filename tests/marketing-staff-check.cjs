const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section class="tab"><div id="couponStaffPanel" class="hide"></div></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#couponStaffPanel');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-staff.js','utf8'));w.confirm=()=>true;
 const calls=[],code='a'.repeat(32);
 const editor=w.TurniaCouponStaff.create({root,rpc:async(name,args)=>{calls.push({name,args});if(name==='turnia_coupon_staff_list')return [{user_id:'u2',worker_name:'<img src=x>',allowed:false}];if(name==='turnia_coupon_staff_allowed')return args.p_restaurant==='a';if(name==='turnia_coupon_staff_set')return true;if(name==='turnia_coupon_validate')return {status:'valid',title:'<img src=x>',discount:10,terms:'Una visita'};if(name==='turnia_coupon_redeem')return {status:'redeemed',discount_amount:2500};throw Error('unexpected');}});
 editor.setContext({rid:'a',userId:'u1',mode:'owner'});await flush();assert.equal(root.querySelector('img'),null);
 root.querySelector('[data-staff-action="toggle"]').click();await flush();assert(calls.some(c=>c.name==='turnia_coupon_staff_set'&&c.args.p_allow===true));
 editor.setContext({rid:'a',userId:'u2',mode:'staff'});await flush();assert.equal(root.querySelector('[data-staff-action="toggle"]'),null);
 let f=root.querySelector('#staffCouponValidate');f.elements.code.value=code;f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));await flush();assert.equal(root.querySelector('img'),null);
 f=root.querySelector('#staffCouponRedeem');f.elements.subtotal.value='25000';f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));await flush();assert.match(root.textContent,/2.500/);assert(calls.some(c=>c.name==='turnia_coupon_redeem'&&c.args.p_subtotal===25000));
 editor.setContext({rid:'b',userId:'u2',mode:'staff'});await flush();assert(root.classList.contains('hide'));assert.equal(root.textContent,'');
 editor.reset();dom.window.close();console.log('PASS staff coupon UI: owner grant, restricted redemption and tenant reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
