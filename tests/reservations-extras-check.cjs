const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
const flush=()=>new Promise(r=>setTimeout(r,20));
(async()=>{
 const dom=new JSDOM('<section class="tab"><div id="extra"></div></section>',{url:'https://turnia.test',runScripts:'outside-only'}),w=dom.window,root=w.document.querySelector('#extra');
 w.eval(fs.readFileSync('dist/menu-common.js','utf8'));w.eval(fs.readFileSync('dist/reservations-extras.js','utf8'));w.confirm=()=>true;
 const calls=[],groups=[],trials=[],policy={mode:'free',amount_clp:0,cancellation_hours:2,terms:'',revision:0};
 const editor=w.TurniaBookingExtras.create({root,rpc:async(name,args)=>{calls.push({name,args});
 if(name==='turnia_booking_group_list')return groups;
 if(name==='turnia_booking_day')return {rooms:[{id:'r',name:'Salón',active:true}],tables:[{id:'a',room_id:'r',name:'Mesa A',capacity:4,active:true},{id:'b',room_id:'r',name:'Mesa B',capacity:4,active:true}]};
 if(name==='turnia_booking_guarantee_list')return {policy,trials,live_enabled:false,simulation:true};
 if(name==='turnia_booking_group_save'){groups.push({id:'g',label:args.p_label,table_ids:args.p_tables,active:true});return 'g';}
 if(name==='turnia_booking_guarantee_save'){Object.assign(policy,args.p_document,{revision:1});return 1;}
 if(name==='turnia_booking_guarantee_quote'){const t={id:'t',amount_clp:policy.amount_clp*args.p_guests,party_size:args.p_guests,state:'quoted',revision:1};trials.push(t);return t;}
 if(name==='turnia_booking_guarantee_simulate'){trials[0].state='approved';trials[0].revision=2;return trials[0];}
 throw Error('unexpected');
 }});
 const submit=f=>f.dispatchEvent(new w.Event('submit',{bubbles:true,cancelable:true}));
 editor.setContext({rid:'a',userId:'owner',allowed:true});await flush();assert.match(root.textContent,/No se cobran pagos/);
 root.querySelector('[data-extra="new"]').click();let f=root.querySelector('#bookingGroup');f.elements.label.value='<img src=x>';for(const el of f.querySelectorAll('[name=table_ids]'))el.checked=true;submit(f);await flush();assert.equal(root.querySelector('img'),null);
 f=root.querySelector('#bookingGuarantee');f.elements.mode.value='per_person';f.elements.amount.value='5000';f.elements.terms.value='Condiciones ficticias';submit(f);await flush();
 f=root.querySelector('#bookingQuote');submit(f);await flush();assert.match(root.textContent,/20.000/);
 root.querySelector('[data-outcome="approved"]').click();await flush();assert.match(root.textContent,/Aprobado \(simulado\)/);
 assert(calls.some(c=>c.name==='turnia_booking_guarantee_simulate'&&c.args.p_currency==='CLP'));
 editor.setContext({rid:'b',userId:'worker',allowed:false});assert.equal(root.textContent,'');dom.window.close();
 console.log('PASS reservations extras: group editor, simulation-only quote/approval, escaped text and permission reset');
})().catch(e=>{console.error(e);process.exitCode=1;});
