const fs=require('node:fs'),assert=require('node:assert/strict'),{JSDOM}=require('jsdom');
const html=fs.readFileSync('dist/index.html','utf8'),app=fs.readFileSync('dist/app.js','utf8');
const dom=new JSDOM(html,{runScripts:'outside-only'}),w=dom.window,d=w.document;
const ids=['marketing','campaigns','marketingRules','marketingCoupons','marketingStats'];
assert.equal(d.querySelectorAll('.side-nav [data-tab="marketing"]').length,1);
for(const id of ids){assert.equal(d.querySelectorAll('#marketingHub [data-tab="'+id+'"]').length,1);assert.equal(d.querySelectorAll('#'+id+'.tab').length,1);}
assert.equal(d.querySelectorAll('.side-nav [data-tab="campaigns"],.side-nav [data-tab="marketingRules"],.side-nav [data-tab="marketingCoupons"],.side-nav [data-tab="marketingStats"]').length,0);
assert(d.querySelector('#marketingHub').classList.contains('hide'));
assert(d.querySelector('link[href^="marketing-hub.css"]'));
const start=app.indexOf('const marketingTabs = new Set('),end=app.indexOf('function updatePermissions()',start);
assert(start>=0&&end>start);
w.eval(`let tab='home',teamSpace=false,editable=true,personal=false,context={platform_admin:false};
const $=id=>document.getElementById(id),canEdit=()=>editable,canUseReception=()=>false,personalOnly=()=>personal,canViewNotifications=()=>false,hasWorkerLink=()=>true,closeDrawer=()=>{},renderTour=()=>{};
const titles=Object.fromEntries(['home','mytips','marketing','campaigns','marketingRules','marketingCoupons','marketingStats'].map(k=>[k,k]));
const stub={open:()=>{}},marketingEditor=stub,campaignEditor=stub,rulesEditor=stub,couponEditor=stub,statsEditor=stub;
`+app.slice(start,end)+`
window.runHub=(name,allowed=true,team=false,only=false)=>{editable=allowed;teamSpace=team;personal=only;setTab(name);return tab;};`);
for(const id of ids){assert.equal(w.runHub(id),id);assert(!d.querySelector('#marketingHub').classList.contains('hide'));assert(d.querySelector('#marketingNav').classList.contains('active'));assert.equal(d.querySelector('#marketingHub [aria-current="page"]').dataset.tab,id);assert(!d.getElementById(id).classList.contains('hide'));}
assert.equal(w.runHub('home'),'home');assert(d.querySelector('#marketingHub').classList.contains('hide'));
assert.equal(w.runHub('marketingStats',false),'home');assert(d.querySelector('#marketingHub').classList.contains('hide'));
assert.equal(w.runHub('marketingCoupons',true,true),'home');
assert.equal(w.runHub('campaigns',true,false,true),'mytips');
assert(d.querySelector('#marketingHub').classList.contains('hide'));dom.window.close();
console.log('PASS marketing hub navigation and permission guards');
