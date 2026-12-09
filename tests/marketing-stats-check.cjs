const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="marketingStats"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#marketingStats');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-stats.js','utf8'));
 const calls=[],response={from:'2026-12-01',to:'2026-12-09',totals:{registrations:2,confirmed_cohort:1,confirmations:1,issued:1,redeemed:1,redeemed_cohort:1,gross_clp:25000,discount_clp:2500},current_subscribers:1,daily:[{d:'2026-12-09',registrations:2,confirmations:1}],offers:[{title:'<img src=x>',offer_key:'test',issued:1,redeemed:1,gross_clp:25000,discount_clp:2500}],confirmation_attempts:{accepted:1}};
 const editor=w.TurniaMarketingStats.create({root,rpc:async(name,args)=>{calls.push({name,args});return name==='turnia_delivery_stats'?{accepted:2,delivered:1,bounced:1,complained:0,suppressed_contacts:1,groups:[{subject:'<img src=x>',source_revision:1,accepted:2,delivered:1,bounced:1,complained:0,failed:0}]}:name==='turnia_coupon_attribution'?{issued:4,redeemed:1,gross_clp:40000,discount_clp:4000,redeemed_in_period:1,groups:[{subject:'<img src=x>',source_revision:1,issued:4,redeemed:1,gross_clp:40000,discount_clp:4000}]}:response;}});
 editor.setContext({rid:'local-a',userId:'owner',name:'Local A',allowed:true});await flush();
 assert.equal(calls[0].args.p_days,30);assert.match(root.textContent,/50,0%/);assert.match(root.textContent,/22.500/);assert.equal(root.querySelector('img'),null);
 assert.match(root.textContent,/no equivalen a ventas verificadas/);
 assert.match(root.textContent,/Quejas de spam/);assert.match(root.textContent,/Contactos bloqueados por entregabilidad/);assert.match(root.textContent,/Canjes vinculados a correos/);assert.match(root.textContent,/25,0%/);assert.match(root.textContent,/no demuestra que la visita o venta/);assert.equal(root.querySelector('img'),null);
 const select=root.querySelector('#marketingStatsDays');select.value='7';select.dispatchEvent(new w.Event('change',{bubbles:true}));await flush();
 assert.equal(calls.at(-1).args.p_days,7);
 editor.setContext({rid:'local-b',userId:'worker',allowed:false});assert.equal(root.textContent,'');
 dom.window.close();console.log('PASS marketing statistics UI: period selection, rates, safe rendering, tenant reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
