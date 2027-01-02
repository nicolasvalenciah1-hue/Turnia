const {JSDOM}=require('jsdom'),fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
 const dom=new JSDOM('<section id="reservations"><nav id="bookingNav"></nav><div id="deskCalendar"></div><div id="root"></div></section>',{runScripts:'outside-only'});
 const w=dom.window,$=q=>w.document.querySelector(q);
 w.eval(fs.readFileSync('dist/booking-desk.js','utf8'));
 let selected,fail;
 const desk=w.TurniaDesk.create({root:$('#root'),today:()=>'2028-02-19',selectDay:d=>{selected=d;return true;},onSessionError:e=>{fail=e;},
 rpc:async(name,args)=>{
  assert.equal(name,'turnia_booking_calendar');
  return Array.from({length:args.p_days},(_,i)=>({date:new Date(Date.parse(args.p_start)+86400000*i).toISOString().slice(0,10),total:5,cancelled:1,no_show:1,guests:7}));
 }});
 desk.mount({manage:true,rid:'a'},'2028-02-19',2);await new Promise(r=>setImmediate(r));
 assert.equal(w.document.querySelectorAll('[data-day]').length,29);
 assert.match($('[aria-current=date]').textContent,/3 reservas7 personas/);
 $('[data-cal=week]').click();await new Promise(r=>setImmediate(r));
 assert.equal(w.document.querySelectorAll('[data-day]').length,7);
 $('[data-day]').click();assert.equal(selected,'2028-02-13');assert.equal($('#reservations').dataset.desk,'day');
 $('[data-view=calendar]').click();desk.reset();desk.mount({manage:false,rid:'b'},'2028-02-19',0);await new Promise(r=>setImmediate(r));
 assert(!$('#deskCalendar').textContent);assert(!$('[data-view=calendar]'));assert(!fail);w.close();
 console.log('PASS booking desk: leap month, active totals, week, day and role isolation');
})().catch(e=>{console.error(e);process.exitCode=1;});
