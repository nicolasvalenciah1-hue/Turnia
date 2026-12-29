'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),{JSDOM}=require('jsdom'),jsQR=require('jsqr');
const pause=()=>new Promise(done=>setTimeout(done,20));
(async()=>{
 const dom=new JSDOM('<section></section>',{url:'https://turnia.test/?session=ignored#private',runScripts:'outside-only'});
 const w=dom.window,root=w.document.querySelector('section');
 try{
 for(const name of ['vendor/qrcode','menu-common','reservations-admin'])w.eval(fs.readFileSync('dist/'+name+'.js','utf8'));
 const code='33333333-3333-4333-8333-333333333333',url='https://turnia.test/reservar.html?c='+code;
 let enabled=false,shared,copied,download,decoded;
 w.navigator.clipboard={writeText:async s=>{copied=s;}};
 w.navigator.share=async p=>{shared=p.url;};w.confirm=()=>false;
 w.HTMLAnchorElement.prototype.click=function(){download=this.download;};
 w.HTMLCanvasElement.prototype.getContext=function(){
   const width=this.width,pixels=new Uint8ClampedArray(width*width*4);
   this.toDataURL=()=>{for(let i=3;i<pixels.length;i+=4)pixels[i]=255;decoded=jsQR(pixels,width,width)?.data;return 'data:image/png,';};
   return {fillRect(x,y,b,h){for(let i=y;i<y+h;i++)pixels.fill(this.fillStyle==='#000'?0:255,(i*width+x)*4,(i*width+x+b)*4);}};
 };
 const editor=w.TurniaReservations.create({root,rpc:async(name,args)=>{
   if(name==='turnia_booking_day')return {rooms:[],tables:[],bookings:[]};
   if(name==='turnia_booking_request_list')return {requests:[],requests_enabled:enabled,code:args.p_restaurant==='a'?code:null};
   return {blocks:[]};
 }});
 const q=s=>root.querySelector(s),action=k=>q('[data-res-link="'+k+'"]').click();
 const who={userId:'x',rid:'a',allowed:true,manage:true,name:'Demo <img>'};
 editor.setContext(who);await pause();
 assert.match(q('.res-link').textContent,/En pausa/);assert(!q('.res-link img'));
 q('.res-link').open=true;await pause();
 assert(q('.rl-code svg'));assert.equal(q('.res-link a').href,url);
 action('copy');await pause();assert.equal(copied,url);
 action('share');assert.equal(shared,undefined);
 action('png');assert.equal(decoded,url);assert.match(download,/\.png$/);
 enabled=true;await editor.open(true);
 assert.match(q('.res-link').textContent,/Activo/);action('share');assert.equal(shared,url);
 editor.setContext({...who,rid:'b'});await pause();assert(!root.innerHTML.includes(code));
 editor.setContext({...who,manage:false});await pause();assert(!q('.res-link'));
 editor.reset();assert(!root.textContent);
 console.log('PASS booking QR, PNG decode, copy, paused share, active share, local isolation and reset');
 }finally{w.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
