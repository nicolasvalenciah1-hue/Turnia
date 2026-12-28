const {app,flush}=require('./ui-check.cjs');
const assert=require('node:assert/strict');
const tabs=['campaigns','marketing','marketingRules','marketingCoupons','marketingStats'];
const responses={
 turnia_campaign_list:{campaigns:[{id:'saved',title:'Prueba',status:'draft'}],total:1},
 turnia_marketing_review_get:{source:'campaign',source_id:'saved',document:{revision:1,subject:'Prueba',body:'Texto guardado'}},
 turnia_marketing_admin:{settings:{enabled:false,birthday_discount_percent:10,birthday_lead_days:7},contacts:[],birthdays:[],total_filtered:0},
 turnia_plan_status:{enforced:false},
 turnia_rules_preview:{rules:[],upcoming:[],birthday_discount_percent:10,birthday_lead_days:7},
 turnia_coupon_list:{enabled:false,coupons:[],total:0},
 turnia_marketing_stats:{from:'2026-12-01',to:'2026-12-26',totals:{},daily:[],offers:[]},
 turnia_delivery_stats:{groups:[]},turnia_coupon_attribution:{groups:[]}
};
const rpcOverrides=Object.fromEntries(Object.entries(responses).map(([k,data])=>[k,async()=>({data})]));
(async()=>{
 for(const role of ['owner','admin','viewer']){
  const {d,w,calls,errors}=await app({role,platform:false,rpcOverrides});
  const byId=id=>d.getElementById(id),hub=byId('marketingHub'),allowed=role!=='viewer';
  assert(hub.classList.contains('hide'));
  assert(d.querySelector('link[href^="marketing-hub.css"]'));
  for(const key of ['admin','review','rules','coupons','stats','campaigns'])assert(d.querySelector('script[src^="marketing-'+key+'.js"]'));
  byId('marketingNav').click();await flush();
  assert.equal(!!byId('campaignForm'),allowed);
  for(const tab of tabs){
   const nav=hub.querySelector('[data-tab="'+tab+'"]');nav.click();await flush();
   assert.equal(hub.classList.contains('hide'),!allowed);
   assert.equal(byId(tab).classList.contains('hide'),!allowed);
   assert.equal(byId('marketingNav').classList.contains('active'),allowed);
   if(!allowed)continue;
   assert.equal(hub.querySelector('[aria-current="page"]'),nav);
   assert.equal(hub.querySelectorAll('.active').length,1);
   assert.equal(d.querySelectorAll('.tab:not(.hide)').length,1);
   assert(!byId(tab).textContent.includes('No pudimos'),tab);
   if(tab==='campaigns'){
    byId(tab).querySelector('[data-marketing-review]').click();await flush();
    assert.match(d.querySelector('.marketing-review').textContent,/Texto guardado/);
    d.querySelector('[data-review-close]').click();
   }
   if(tab==='marketing')assert(byId('marketingSettings'));
   if(tab==='marketingRules')assert.equal(d.querySelectorAll('[data-rule]').length,4);
   if(tab==='marketingCoupons')assert(byId('couponIssue').querySelector('fieldset').disabled);
  }
  for(const key of Object.keys(responses))assert.equal(calls.some(c=>c[0]===key),allowed,key);
  assert(!calls.some(([key])=>/dispatch|_issue$|_review_set$|_save$|_redeem$/.test(key)));
  d.querySelector('[data-tab="home"]').click();assert(hub.classList.contains('hide'));
  byId('logout').click();await flush();
  for(const tab of tabs)assert.equal(byId(tab).textContent,'');
  assert.equal(errors.length,0);w.close();
 }
 let resolve;
 const a=await app({platform:false,rpcOverrides:{...rpcOverrides,turnia_marketing_admin:()=>new Promise(r=>{resolve=r;})}});
 a.d.querySelector('#marketingNav').click();await flush();
 a.d.querySelector('#marketingHub [data-tab="marketing"]').click();await flush();
 a.d.querySelector('#logout').click();await flush();
 resolve({data:responses.turnia_marketing_admin});await flush();
 assert.equal(a.d.querySelector('#marketing').textContent,'');
 assert(!a.calls.some(([key])=>key==='turnia_plan_status'));
 assert.equal(a.errors.length,0);a.w.close();
 console.log('PASS marketing hub: five sections, review, owner/admin access, viewer denied, no sends or writes, logout race');
})().catch(e=>{console.error(e);process.exitCode=1;});
