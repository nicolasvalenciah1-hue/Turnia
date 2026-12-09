const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,30));
(async()=>{
 const code='11111111-1111-4111-8111-111111111111';let calls=[],bookingCode='22222222-2222-4222-8222-222222222222',data={name:'Local <script>evil()</script>',intro:'Bienvenidos',accent:'#167566',logo:'javascript:alert(1)',footer:'Carta de prueba',categories:[{id:'c1',name:'Fondos',items:[{id:'i1',name:'Risotto',description:'Arroz y hongos',price:9500,available:false,image:'javascript:alert(1)'},{id:'i2',name:'Ensalada',description:'Hojas verdes',price:6500,available:true,image:''}]},{id:'c2',name:'Bebidas',items:[{id:'i3',name:'Café',description:'',price:2000,available:true,image:''}]}]};
 const dom=new JSDOM(fs.readFileSync('dist/carta.html','utf8'),{url:'https://turnia.test/carta.html?c='+code,runScripts:'outside-only'}),w=dom.window,d=w.document;
 w.fetch=async(url,args)=>{calls.push({url,args});return {ok:true,json:async()=>url.endsWith('/turnia_booking_link_for_menu')?bookingCode:data};};
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/carta.js','utf8'));await flush();
 assert.equal(d.querySelector('#publicMenu').hidden,false);assert.equal(d.querySelectorAll('.menu-dish').length,3);assert(!d.querySelector('#publicMenu script'));assert(!d.querySelector('#publicMenu img'));assert.match(d.body.textContent,/Agotado/);assert.equal(d.querySelector('#menuBookingLink').hidden,false);assert.equal(d.querySelector('#menuBookingAnchor').getAttribute('href'),'reservar.html?c='+bookingCode);
 assert.equal(calls[0].args.credentials,'omit');assert.equal(calls[0].args.cache,'no-store');assert(!calls[0].args.headers.Authorization);
 const search=d.querySelector('#menuSearch');search.value='cafe';search.dispatchEvent(new w.Event('input'));assert.equal(d.querySelectorAll('.menu-dish').length,1,'Accent-insensitive search');
 search.value='';search.dispatchEvent(new w.Event('input'));d.querySelector('[data-menu-category="c1"]').click();assert.equal(d.querySelectorAll('.menu-dish').length,2);
 data=null;d.querySelector('#menuRefresh').click();await flush();assert.equal(d.querySelector('#publicMenu').hidden,true,'Unpublished response removes stale prices');assert.match(d.querySelector('#menuStatus').textContent,/no está disponible/);assert(d.querySelector('#menuBookingLink').hidden);
 w.fetch=async()=>{throw Error('offline');};d.querySelector('#menuRetry').click();await flush();assert.equal(d.querySelector('#publicMenu').hidden,true);assert.match(d.querySelector('#menuStatus').textContent,/conexión/);
 w.close();
 const invalid=new JSDOM(fs.readFileSync('dist/carta.html','utf8'),{url:'https://turnia.test/carta.html',runScripts:'outside-only'});let requested=false;invalid.window.fetch=()=>{requested=true;};invalid.window.eval(fs.readFileSync('dist/menu-common.js','utf8'));invalid.window.eval(fs.readFileSync('dist/carta.js','utf8'));await flush();assert(!requested);assert.match(invalid.window.document.querySelector('#menuStatus').textContent,/no es válido/);invalid.window.close();
 console.log('PASS public menu: anonymous-only requests, categories/search, sold-out items, XSS, invalid URLs, pause and offline stale-price removal.');
})().catch(e=>{console.error(e);process.exitCode=1;});
