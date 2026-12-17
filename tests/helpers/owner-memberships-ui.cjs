'use strict';
const assert=require('node:assert/strict');
const {app,flush}=require('../ui-check.cjs');
module.exports=async function testOwnerMemberships(){
 const expires_at='2027-03-17T18:00:00Z';
 const restaurants=Array.from({length:11},(_,i)=>({id:'r'+i,name:i?'Local '+i:'Café <img src=x>',access:i===10?'suspended':'active',
    status:i?'current':'expiring',payment:i?'paid':'trial',expires_at}));
 const data={as_of:'2026-12-17T18:00:00Z',users:7,open_tickets:2,restaurants};
 const history=[{starts_at:data.as_of,expires_at,days:90,payment:'trial',renewal:false}];
 let summary=async()=>({data}),periods=async()=>({data:history});
 let ops={at:data.as_of,plans:6,menus:3,incidents:2,queues:['booking','club','promo','support'].map(channel=>({channel,waiting:3,failed:0,uncertain:channel==='support'?null:1}))};
 const a=await app({rpcOverrides:{
   propina_platform_snapshot:async()=>({data:{restaurants:[],invitations:[]}}),
   turnia_owner_operations:async()=>({data:ops}),
   turnia_owner_memberships:({rid})=>rid?periods(rid):summary(),
   turnia_issue_trial:async({invitee_email})=>({data:{email:invitee_email,token:'a'.repeat(64),expires_at,duration_days:90,payment_status:'trial',price_clp:0}})
 }});
 const el=id=>a.d.getElementById(id),change=(id,value,ev='change')=>{el(id).value=value;el(id).dispatchEvent(new a.w.Event(ev));};
 el('ownerNav').click();await flush();
 assert.match(el('operationsCounts').textContent,/3Cartas publicadas2Incidencias abiertas6Consultas/);
 assert.equal(el('operationsQueues').children.length,4);
 assert.match(el('operationsSummary').textContent,/sin confirmar/);
 ops.queues[0].channel='<img src=x>';el('refreshOperations').click();await flush();
 assert.match(el('operationsSummary').textContent,/No se pudo/);assert(!el('operationsQueues').childElementCount);
 assert.equal(el('membershipRows').children.length,10);
 assert.equal(el('membershipRows').querySelector('img'),null);
 assert.match(el('membershipMetrics').textContent,/10Locales activos7Cuentas únicas1Pruebas activas1Vencen en 7 días2Tickets abiertos/);
 el('membershipNext').click();assert.match(el('membershipRows').textContent,/Suspendido/);
 change('membershipFilter','trial');assert.equal(el('membershipRows').children.length,1);
 change('membershipSearch','cafe','input');assert.match(el('membershipRows').textContent,/Café/);
 const toggle=()=>el('membershipRows').querySelector('button').click();
 toggle();await flush();assert.match(el('membershipRows').textContent,/90 días/);
 assert.equal(a.calls.find(c=>c[0]==='turnia_owner_memberships'&&c[1].rid)[1].rid,'r0');
 toggle();assert.doesNotMatch(el('membershipRows').textContent,/90 días/);
 let resume;
 periods=()=>new Promise(r=>{resume=r;});toggle();await flush();
 change('membershipFilter','expired');resume({data:history});await flush();
 assert.equal(el('membershipRows').textContent,'');
 change('membershipDuration','trial90');assert(!el('trial90Hint').classList.contains('hide'));
 change('adminRole','viewer');assert.equal(el('membershipDuration').value,'30');
 change('adminRole','restaurant_owner');change('membershipDuration','trial90');
 el('adminEmail').value='pilot@example.test';
 a.sb.functions={invoke:async()=>({data:{status:'accepted_by_smtp'}})};
 el('adminInvite').click();await flush();
 const args=a.calls.find(c=>c[0]==='turnia_issue_trial')[1];
 assert.equal(JSON.stringify(args),'{"invitee_email":"pilot@example.test"}');
 assert(!a.calls.some(c=>c[0]==='propina_issue_membership_invitation'));
 assert.match(el('inviteResult').textContent,/Prueba gratuita/);
 summary=async()=>({error:{message:'private-detail'}});
 el('refreshMemberships').click();await flush();
 assert.match(el('membershipSummary').textContent,/No se pudieron/);
 assert.doesNotMatch(el('membershipsPanel').textContent,/private-detail/);
 assert.equal(el('membershipMetrics').textContent,'');
 summary=()=>new Promise(r=>{resume=r;});
 el('refreshMemberships').click();await flush();a.authChange('SIGNED_OUT');resume({data});await flush();
 assert(el('membershipsPanel').classList.contains('hide'));
 assert.equal(el('membershipMetrics').textContent,'');assert.equal(el('membershipSearch').value,'');
 assert.equal(el('inviteResult').textContent,'');assert.equal(a.errors.length,0);
 a.w.close();
 const restricted=await app({rpcOverrides:{turnia_notifications_access:async()=>({data:false})}});
 restricted.d.getElementById('ownerNav').click();await flush();
 assert(restricted.d.getElementById('trial90Option').disabled);
 assert(restricted.d.getElementById('membershipsPanel').classList.contains('hide'));
 assert(!restricted.calls.some(c=>['turnia_owner_memberships','turnia_owner_operations'].includes(c[0])));
 assert(restricted.d.getElementById('operationsPanel').classList.contains('hide'));
 restricted.w.close();
 console.log('PASS simulated dashboard, filters, history, private trial offer and stale responses.');
};
