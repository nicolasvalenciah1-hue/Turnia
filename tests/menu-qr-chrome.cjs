// Local fixtures only. Chrome uses a disposable profile and a network-denying page policy.
'use strict';
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {pathToFileURL}=require('node:url'),{execFileSync}=require('node:child_process');
const assert=require('node:assert/strict');

async function exercise(){
 const root=document.querySelector('#menu'),code='22222222-2222-4222-8222-222222222222';
 const url=new URL('carta.html?c='+code,location.href).href;
 const results=[],fail=msg=>{throw Error(msg);};
 const editor=window.TurniaMenuAdmin.create({root,rpc:async(name,args)=>{
  if(name==='turnia_menu_admin')return {revision:1,draft:null,published:true,public_code:code};
  if(name==='turnia_public_menu'&&args.p_code===code)return {name:'Café del Valle',accent:'#903939'};
  fail('rpc');
 }});
 const click=async action=>{
  root.querySelector('[data-menu-action="'+action+'"]').click();
  await Promise.resolve();await Promise.resolve();
 };
 HTMLAnchorElement.prototype.click=function(){results.push({name:this.download,src:this.href});};
 editor.setContext({allowed:true,rid:'demo',name:'Borrador',userId:'test'});
 root.classList.remove('hide');await editor.open();
 await click('png');await click('card');await click('save-card');
 if(results.length!==2)fail('exports');
 // Keep both resources in the document until the load event. With --dump-dom,
 // image.decode() alone may finish after Chrome has already serialized the result.
 const c=document.createElement('canvas'),ctx=c.getContext('2d');
 const images=results.map(({src})=>{
  const image=document.createElement('img');
  image.hidden=true;image.src=src;document.body.append(image);
  return image;
 });
 await new Promise(resolve=>window.addEventListener('load',resolve,{once:true}));
 for(const [i,{name,src}] of results.entries()){
  if(!src.startsWith('data:image/png;base64,')||!name.endsWith('.png'))fail('format');
  const image=images[i];if(!image.complete||!image.naturalWidth)fail("load "+i);
  if(i===1&&(image.naturalWidth!==1200||image.naturalHeight!==1600))fail('size');
  c.width=image.naturalWidth;c.height=image.naturalHeight;ctx.drawImage(image,0,0);
  const code=window.jsQR(ctx.getImageData(0,0,c.width,c.height).data,c.width,c.height);
  if(code?.data!==url)fail('decode '+i);
 }
 if(document.documentElement.scrollWidth>innerWidth)fail('width '+innerWidth);
 return 'decoded';
}

module.exports=function verifyChrome(executable){
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'turnia-qr-'));
 try{
  const file=path.join(dir,'check.html');
  const src=p=>fs.readFileSync(p,'utf8');
  const inline=js=>'<script>'+js.replace(/<\/script/gi,'<\\/script')+'</script>';
  fs.writeFileSync(file,`<!doctype html><meta charset="utf-8">
   <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src data:">
   <style>${src('dist/styles.css')}\n${src('dist/menu.css')}</style><body>
   <section id="menu" class="tab hide menu-admin"></section><output id="result"></output>
   ${['dist/vendor/qrcode.js','dist/menu-common.js','dist/menu-admin.js',require.resolve('jsqr')].map(p=>inline(src(p))).join('')}
   ${inline('('+exercise+')().then(v=>document.querySelector("output").textContent=v,e=>document.querySelector("output").textContent=e.message)')}`);
  for(const width of [360,1280]){
   const html=execFileSync(executable,['--headless','--disable-background-networking','--no-first-run',
    '--user-data-dir='+dir+'/profile','--window-size='+width+',850',
    '--dump-dom',pathToFileURL(file).href],{timeout:30000,maxBuffer:4000000,encoding:'utf8',stdio:['ignore','pipe','pipe']});
   assert.equal(html.match(/<output id="result">([^<]*)<\/output>/)?.[1],'decoded','PNG and table card at '+width+'px: '+html.match(/<output id="result">([^<]*)<\/output>/)?.[1]);
  }
  console.log('PASS Chrome: exported PNG and table card decoded at 360 and 1280 px.');
 }finally{fs.rmSync(dir,{recursive:true,force:true,maxRetries:3});}
};
