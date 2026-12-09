const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section id="campaigns"></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#campaigns');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/marketing-campaigns.js','utf8'));
 const calls=[],response={campaigns:[],total:0,subscribed:4,months:{12:2}};
 const editor=w.TurniaCampaigns.create({root,rpc:async(name,args)=>{calls.push({name,args});return name==='turnia_campaign_list'?response:'id';}});
 editor.setContext({rid:'local-a',userId:'owner',name:'Local A',allowed:true});await flush();
 const form=root.querySelector('#campaignForm');form.elements.title.value='Happy hour';form.elements.subject.value='Promoción';form.elements.body.value='<img src=x onerror=alert(1)>';form.elements.audience.value='birthday_month';form.elements.audience.dispatchEvent(new w.Event('input',{bubbles:true}));form.elements.birthday_month.value='12';form.elements.birthday_month.dispatchEvent(new w.Event('input',{bubbles:true}));
 assert.match(root.querySelector('#campaignRecipients').textContent,/2 destinatarios/);
 assert.match(root.querySelector('#campaignPreview').textContent,/<img/);assert.equal(root.querySelector('#campaignPreview img'),null);
 form.dispatchEvent(new w.Event('submit',{cancelable:true,bubbles:true}));await flush();
 assert(calls.some(c=>c.name==='turnia_campaign_save'&&c.args.p_action==='draft'&&c.args.p_document.birthday_month===12));
 editor.setContext({rid:'other',userId:'worker',allowed:false});assert.equal(root.textContent,'');
 dom.window.close();console.log('PASS campaign editor: segment counts, escaped preview, draft and permission reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
