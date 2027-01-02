const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const dom=new JSDOM('<div data-service-board></div><table><tr><td><small data-arrival="2027-01-02T13:00:00Z"></small><button data-state="no_show"></button></td></tr></table>',{runScripts:'outside-only',pretendToBeVisual:true});
 const w=dom.window,root=w.document.body;
 w.eval(fs.readFileSync('dist/service-board.js','utf8'));
 let now='2027-01-02T13:19:59Z';
 const board=w.TurniaServiceBoard.create({root,rpc:async(name,args)=>{
  assert.equal(args.p_restaurant,'r');return {now,grace:20,tables:[{room:'Principal',name:'1',state:'free'}],offers:[{guest_name:'<img>',party_size:2,room:'Principal',name:'1'}]};
 }});
 try{
  const paint=async manage=>{board.mount({rid:'r',allowed:true,manage});await new Promise(r=>setTimeout(r,5));};
  await paint(true);assert(root.querySelector('form'));assert.match(root.textContent,/En tolerancia/);assert(root.querySelector('[data-state]').disabled);
  assert(!root.querySelector('img'));assert.match(root.textContent,/Hay cupo/);
  now='2027-01-02T13:20:00Z';await paint(false);assert(!root.querySelector('form'));assert(!root.querySelector('[data-state]').disabled);assert.match(root.textContent,/Con retraso/);
  console.log('PASS service board: reception, grace boundary, waitlist');
 }finally{board.reset();w.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
