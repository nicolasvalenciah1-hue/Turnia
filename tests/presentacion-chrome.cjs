'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
const assert=require('node:assert/strict');

// Only the disposable test document receives this script. The download has no instrumentation.
async function tour(){
 const one=s=>document.querySelector(s);
 const check=(ok,label)=>{if(!ok)throw Error(label);};
 async function settle(){
  // Local RPCs and renderer hydration use microtasks, with no HTTP or timers required.
  for(let i=0;i<50;i++)await Promise.resolve();
 }
 const click=async s=>{check(one(s),s);one(s).click();await settle();};
 await settle();
 const stages=['home','distribution','history','menu','reservations','marketing','campaigns','marketingCoupons'];
 for(const id of stages){
  if(id!=='home')await click('#demoNext');
  check(one('#'+id+':not(.hide)'),id);
  check(one('#demoNext').getBoundingClientRect().right<=innerWidth+1,id+' toolbar');
  if(id==='menu'){
   await click('[data-menu-action=card]');
   const card=one('#menuCardPreview canvas');
   check(card&&card.width===1200&&card.height===1600,'card');
   check(card.toDataURL().startsWith('data:image/png;base64,'),'PNG');
   check(card.getBoundingClientRect().right<=innerWidth+1,'card width');
   check(window.demoMenuText().includes('DEMO TURNIA'),'demo QR');
   await click('[data-guest]');await click('#availableOnly');
   check(one('#menuMatches').textContent==='5 productos','in stock');
   await click('#menuClear');await click('#marketingReopen');await click('#marketingConsent');
   await click('#marketingSkip');check(!one('#marketingConsent').checked,'skip');
   await click('#demoBack');
  }
  if(id==='reservations')check(one('#reservationsAgenda').textContent.includes('Valentina'),'agenda');
 }
 return 'ok';
}
module.exports=function verify(executable,html){
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'turnia-demo-'));
 try{
  const file=path.join(dir,'demo.html');
  const probe='<output id="tourResult"></output><script>('+tour+')().then(v=>document.getElementById("tourResult").textContent=v,e=>document.getElementById("tourResult").textContent=e.message)</script>';
  fs.writeFileSync(file,html.replace('</body>',()=>probe+'</body>'));
  for(const width of [360,1280]){
   const dom=execFileSync(executable,['--headless','--disable-background-networking','--no-first-run','--user-data-dir='+dir+'/profile','--window-size='+width+',850','--dump-dom',pathToFileURL(file).href],{timeout:30000,maxBuffer:5000000,encoding:'utf8',stdio:['ignore','pipe','pipe']});
   const result=dom.match(/<output id="tourResult">([^<]*)<\/output>/)?.[1];
   assert.equal(result,'ok','Tour at '+width+'px: '+result);
  }
  console.log('PASS offline Chrome tour: eight sections, demo card, menu, consent and reservations, 360 and 1280 requested.');
 }finally{fs.rmSync(dir,{recursive:true,force:true,maxRetries:3});}
};
