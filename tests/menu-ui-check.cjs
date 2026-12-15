const assert=require('node:assert/strict'),fs=require('node:fs'),jsQR=require('jsqr'),qrcode=require('qrcode-generator');
const {app,flush}=require('./ui-check.cjs');
(async()=>{
 let state={revision:0,public_code:null,published:false,draft:null},fail=false;
 const code='11111111-1111-4111-8111-111111111111';
 const a=await app({platform:false,rpcOverrides:{
  turnia_menu_admin:async()=>({data:structuredClone(state)}),
  turnia_menu_save:async args=>{if(fail)return {error:{code:'40001',message:'La carta cambió en otra sesión. Recarga antes de guardar.'}};
   state={revision:state.revision+1,public_code:code,published:args.p_action==='publish'?true:args.p_action==='unpublish'?false:state.published,draft:structuredClone(args.p_document),has_draft_changes:args.p_action==='draft'};return {data:structuredClone(state)};}
 }});
 const click=async action=>{a.d.querySelector(`[data-menu-action="${action}"]`).click();await flush();};
 const input=(selector,value)=>{const el=a.d.querySelector(selector);if(el.type==='checkbox')el.checked=value;else el.value=value;el.dispatchEvent(new a.w.Event('input',{bubbles:true}));};
 assert(!a.d.querySelector('#menuNav').classList.contains('hide'));a.d.querySelector('#menuNav').click();await flush();
 assert(a.d.querySelector('#menuName'));await click('add-category');await click('add-item');
 input('[data-menu-field="name"][data-item]','<img src=x onerror=alert(1)>');input('[data-menu-field="price"]','9500');
 input('#menuName','La Mesa');await click('save');assert.equal(state.revision,1);assert.equal(state.published,false);
 assert.match(a.d.querySelector('#menuPublicLink').href,/c=11111111/);assert(a.d.querySelector('#menuQR svg'));
 await click('publish');assert.equal(state.published,true);const url=a.d.querySelector('#menuPublicLink').href;
 input('[data-menu-field="available"]',false);await click('preview');assert.match(a.d.querySelector('#menuPreviewItems').textContent,/Agotado/);assert(!a.d.querySelector('#menuPreviewItems img'),'Escaped name cannot inject markup');
 fail=true;await click('save');assert.match(a.d.querySelector('#menuAdminStatus').textContent,/otra sesión/);assert.equal(a.d.querySelector('[data-menu-field="available"]').checked,false,'Save failure preserves draft');fail=false;
 await click('save');assert.equal(a.d.querySelector('#menuPublicLink').href,url);await click('unpublish');assert.equal(state.published,false);
 // Add and reorder optional groups, assign an existing product, remove without deleting it.
 await click('add-subcategory');
 const subInput=()=>a.d.querySelector('[data-menu-field="name"][data-sub]');
 const firstSub=subInput().dataset.sub;
 input('[data-menu-field="name"][data-sub]','Clásicos <img src=x>');
 input('[data-menu-field="subcategory_id"]',firstSub);
 await click('add-subcategory');
 const secondSub=a.d.querySelectorAll('[data-menu-field="name"][data-sub]')[1].dataset.sub;
 a.d.querySelectorAll('[data-menu-action="subcategory-up"]')[1].click();await flush();
 assert.equal(subInput().dataset.sub,secondSub);
 await click('save');assert.equal(state.draft.categories[0].subcategories[1].id,firstSub);
 assert.equal(state.draft.categories[0].items[0].subcategory_id,firstSub);
 await click('preview');assert.match(a.d.querySelector('#menuPreviewItems').textContent,/Clásicos/);
 assert(!a.d.querySelector('#menuPreviewItems img'));assert.equal(a.d.querySelectorAll('#menuPreviewItems .menu-subcategory').length,1,'Empty group is not displayed');
 a.d.querySelectorAll('[data-menu-action="remove-subcategory"]')[1].click();await flush();
 await click('save');assert.equal(state.draft.categories[0].items.length,1);assert.equal(state.draft.categories[0].items[0].subcategory_id,'');
 assert.equal(state.draft.categories[0].subcategories.length,1);assert.equal(a.d.querySelector('#menuPublicLink').href,url);
 // Reorganize an existing product without recreating it or publishing implicitly.
 state.draft.categories[0].items[0].image=a.w.TurniaMenu.imageBase+code+'/'+code+'.jpg';
 await click('reload');input('[data-menu-field="subcategory_id"]',secondSub);
 input('[data-menu-field="description"]','Descripción que debe conservarse');
 await click('add-category');
 const destination=a.d.querySelectorAll('[data-category-editor]')[1].dataset.categoryEditor;
 input('[data-menu-field="name"][data-cat="'+destination+'"]','Bebidas <img src=x>');
 input('[data-menu-field="visible"][data-cat="'+destination+'"]',false);
 assert.match(a.d.querySelector('[data-menu-move] option[value="'+destination+'"]').textContent,/oculta/);
 await click('save');const preserved=structuredClone(state.draft.categories[0].items[0]),beforeMove=state.revision;
 await click('move-item');assert.match(a.d.querySelector('#menuAdminStatus').textContent,/Elige otra categoría/);
 input('[data-menu-field="price"]','12500');
 a.d.querySelector('[data-menu-move]').value=destination;await click('move-item');
 assert.equal(state.revision,beforeMove,'Moving does not call the save endpoint');
 assert.equal(a.d.activeElement.id,'name-'+preserved.id);
 assert.match(a.d.querySelector('#menuAdminStatus').textContent,/oculta/);
 assert.equal(a.d.querySelectorAll('.menu-product-editor').length,1);
 fail=true;await click('save');assert.match(a.d.querySelector('#menuAdminStatus').textContent,/otra sesión/);
 assert.equal(a.d.querySelector('[data-menu-field="price"]').value,'12500');fail=false;
 await click('save');assert.equal(state.draft.categories[0].items.length,0);
 assert.deepEqual(state.draft.categories[1].items,[{...preserved,price:12500,subcategory_id:''}]);
 assert.equal(state.published,false);assert.equal(a.d.querySelector('#menuPublicLink').href,url);
 await click('preview');assert.equal(a.d.querySelectorAll('#menuPreviewItems .menu-dish').length,0,'Hidden destination is respected');
 input('[data-menu-field="visible"][data-cat="'+destination+'"]',true);await click('publish');
 assert.equal(state.published,true);assert.deepEqual(state.draft.categories[1].items,[{...preserved,price:12500,subcategory_id:''}]);
 a.d.querySelector('#restaurant').value='r2';a.w.confirm=()=>false;
 input('#menuName','Sin guardar');a.d.querySelector('#restaurant').dispatchEvent(new a.w.Event('change'));await flush();assert.equal(a.d.querySelector('#restaurant').value,'r1','Cancelled workspace change retains draft');
 a.w.confirm=()=>true;a.d.querySelector('#logout').click();await flush();assert.equal(a.d.querySelector('#menu').textContent,'','Logout clears private drafts');
 const v=await app({role:'viewer',platform:false,restaurantContext:{read_scope:'personal',worker_id:'w1'}});assert(v.d.querySelector('#menuNav').classList.contains('hide'));v.d.querySelector('#menuNav').click();await flush();assert(!v.calls.some(x=>x[0]==='turnia_menu_admin'));
 let resolveOld;const b=await app({platform:false,rpcOverrides:{turnia_menu_admin:args=>args.p_restaurant==='r1'?new Promise(resolve=>{resolveOld=resolve;}):Promise.resolve({data:{revision:0,public_code:null,published:false,draft:null}})}});
 b.d.querySelector('#menuNav').click();await flush();b.d.querySelector('#restaurant').value='r2';b.d.querySelector('#restaurant').dispatchEvent(new b.w.Event('change'));await flush();await flush();resolveOld({data:{revision:3,draft:{name:'OLD PRIVATE DATA'},public_code:code,published:true}});await flush();assert(!b.d.querySelector('#menu').textContent.includes('OLD PRIVATE DATA'));assert.equal(b.d.querySelector('#menuName').value,'Local dos');
 const team=await app({platform:false,rpcOverrides:{turnia_is_worker_team:async()=>({data:true})}});assert(team.d.querySelector('#menuNav').classList.contains('hide'));
 const qr=qrcode(0,'M');qr.addData(url);qr.make();const scale=5,margin=4,size=(qr.getModuleCount()+margin*2)*scale,pixels=new Uint8ClampedArray(size*size*4);pixels.fill(255);
 for(let y=0;y<qr.getModuleCount();y++)for(let x=0;x<qr.getModuleCount();x++)if(qr.isDark(y,x))for(let dy=0;dy<scale;dy++)for(let dx=0;dx<scale;dx++){const pos=(((y+margin)*scale+dy)*size+(x+margin)*scale+dx)*4;pixels[pos]=pixels[pos+1]=pixels[pos+2]=0;}
 assert.equal(jsQR(pixels,size,size).data,url,'Independent decoder reads the generated permanent URL');
 assert.equal(fs.readFileSync('dist/vendor/qrcode.js','utf8'),fs.readFileSync(require.resolve('qrcode-generator'),'utf8'),'Vendored generator matches pinned dependency');
 for(const x of [a,v,b,team])x.w.close();
 console.log('PASS menu UI: editor, publish/pause, private preview, XSS, conflicts, stable decoded QR, personal/team restrictions, logout and late workspace responses.');
})().catch(e=>{console.error(e);process.exitCode=1;});
