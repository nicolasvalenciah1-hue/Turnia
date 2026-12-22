'use strict';
const assert = require('node:assert/strict');
const {app,flush} = require('./ui-check.cjs');
const jsQR = require('jsqr');

module.exports = async function checkQR(){
 const code='22222222-2222-4222-8222-222222222222';
 let live={name:'Comedor del Valle',accent:'#993343'},shared;
 const {d,w,errors}=await app({platform:false,rpcOverrides:{
  turnia_menu_admin:async()=>({data:{public_code:code,draft:null,published:true,revision:1}}),
  turnia_public_menu:async({p_code})=>{assert.equal(p_code,code);return {data:await live};}
 }});
 const action=name=>d.querySelector('[data-menu-action="'+name+'"]');
 const click=async name=>{action(name).click();await flush();};
 const labels=[],downloads=[];
 // Rasterize only rectangles. The end-to-end check in Chrome also reads the encoded files.
 const surfaces=new WeakMap();
 w.HTMLCanvasElement.prototype.getContext=function(){
  const width=this.width,pixels=new Uint8ClampedArray(width*this.height*4);
  surfaces.set(this,pixels);
  return {fillText:text=>labels.push(text),measureText:text=>({width:text.length*43}),strokeRect(){},
   fillRect(x,y,b,h){
    assert([x,y,b,h].every(Number.isInteger));
    const color=this.fillStyle==='#000'?0:255;
    for(let j=y;j<y+h;j++)pixels.fill(color,(j*width+x)*4,(j*width+x+b)*4);
   }};
 };
 w.HTMLCanvasElement.prototype.toDataURL=function(type){
  assert.equal(type,'image/png');
  const pixels=surfaces.get(this);
  for(let i=3;i<pixels.length;i+=4)pixels[i]=255;
  const result=jsQR(pixels,this.width,this.height);
  return 'data:image/png,'+(result?.data||'unreadable');
 };
 w.HTMLAnchorElement.prototype.click=function(){downloads.push([this.download,this.href]);};
 w.navigator.share=async data=>{shared=data.url;};
 try{
  d.querySelector('#menuNav').click();await flush();
  const url=new URL('carta.html?c='+code,w.location.href).href;
  const field=d.querySelector('#menuName');
  field.value='Borrador confidencial';field.dispatchEvent(new w.Event('input',{bubbles:true}));
  await click('share');assert.equal(shared,url);
  await click('png');await click('card');
  const canvas=d.querySelector('#menuCardPreview canvas');
  assert.deepEqual([canvas.width,canvas.height],[1200,1600]);
  assert(labels.includes(live.name)&&!labels.join('').includes(field.value));
  assert.equal(action('card').getAttribute('aria-expanded'),'true');
  await click('save-card');
  assert.deepEqual(downloads,[['carta-turnia-qr.png','data:image/png,'+url],['turnia-tarjeta-mesa.png','data:image/png,'+url]]);
  assert.equal(field.value,'Borrador confidencial');
  await click('card');assert(!action('save-card'));
  live=null;await click('card');assert(!action('save-card'));
  assert.match(d.querySelector('#menuAdminStatus').textContent,/disponible/);
  let resolve;live=new Promise(r=>{resolve=r;});
  await click('card');assert(action('card').disabled);
  w.confirm=()=>true;d.querySelector('#logout').click();await flush();
  resolve({name:'Respuesta tardía'});await flush();
  assert(!action('save-card'));assert(!labels.includes('Respuesta tardía'));assert.equal(errors.length,0);
  console.log('PASS menu exports: both QR matrices decoded, sharing, published name, unavailable menu and logout.');
 }finally{w.close();}
};
