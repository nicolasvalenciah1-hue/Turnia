const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="marketing"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#marketing');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-admin.js','utf8'));
 let requests=[],resolveLate;
 const result={settings:{enabled:false,birthday_discount_percent:10,birthday_lead_days:7},counts:{total:1,subscribed:1,pending:0,unsubscribed:0,birthdays:1},contacts:[{name:'<img src=x onerror=alert(1)>',email:'test@example.test',status:'subscribed',birthday_day:10,birthday_month:12}],birthdays:[{name:'Cliente',next_birthday:'2026-12-10'}],total_filtered:1};
 const admin=w.TurniaMarketingAdmin.create({root,rpc:async(name,args)=>{requests.push({name,args});if(args.p_restaurant==='late')return new Promise(r=>{resolveLate=r;});return result;}});
 admin.setContext({rid:'a',userId:'owner',name:'Local A',allowed:true});await flush();
 assert.match(root.textContent,/Clientes registrados/);assert.match(root.textContent,/test@example.test/);assert.equal(root.querySelector('img'),null);
 const search=root.querySelector('#marketingSearch');search.elements.search.value='cliente';search.elements.status.value='subscribed';search.dispatchEvent(new w.Event('submit',{cancelable:true}));await flush();
 assert.equal(requests.at(-1).args.p_search,'cliente');assert.equal(requests.at(-1).args.p_status,'subscribed');
 const form=root.querySelector('#marketingSettings');form.elements.discount.value='15';form.dispatchEvent(new w.Event('submit',{cancelable:true}));await flush();
 assert(requests.some(r=>r.name==='turnia_marketing_save'&&r.args.p_discount===15&&r.args.p_pause===false));
 admin.setContext({rid:'late',userId:'owner',allowed:true});await flush();admin.setContext({rid:'b',userId:'worker',allowed:false});resolveLate(result);await flush();
 assert.equal(root.textContent,'');assert.equal(root.querySelector('table'),null);
 dom.window.close();console.log('PASS marketing admin: safe rendering, search, benefits and stale tenant response isolation.');
})().catch(e=>{console.error(e);process.exitCode=1;});
