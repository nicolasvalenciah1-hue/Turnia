const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="marketingRules"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#marketingRules');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-rules.js','utf8'));
 const calls=[],response={mode:'simulation',birthday_discount_percent:10,birthday_lead_days:7,rules:[],upcoming:[]};
 const editor=w.TurniaMarketingRules.create({root,rpc:async(name,args)=>{calls.push({name,args});return response;}});
 editor.setContext({rid:'local-a',userId:'owner',name:'Local A',allowed:true});await flush();
 assert.equal(root.querySelectorAll('form[data-rule]').length,4);
 assert.match(root.textContent,/simulación/i);
 const form=root.querySelector('[data-rule="happy_hour"]');form.elements.enabled.checked=true;form.elements.weekday.value='5';form.elements.local_time.value='11:00';form.dispatchEvent(new w.Event('submit',{cancelable:true,bubbles:true}));await flush();
 assert(calls.some(c=>c.name==='turnia_rules_save'&&c.args.p_kind==='happy_hour'&&c.args.p_document.weekday===5&&c.args.p_document.enabled===true));
 editor.setContext({rid:'local-b',userId:'worker',allowed:false});assert.equal(root.textContent,'');
 dom.window.close();console.log('PASS automation settings: four rules, simulation, schedule and permission reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
