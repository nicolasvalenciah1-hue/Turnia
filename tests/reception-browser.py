"""Local browser checks with synthetic RPCs. Every request is intercepted."""
from playwright.sync_api import sync_playwright
from pathlib import Path
from urllib.parse import urlparse
import os
dist=Path(__file__).resolve().parents[1] / 'dist'
stub="""const user={id:'test-user',email:'worker@example.test',user_metadata:{}};
const context={display_name:'Persona de prueba',platform_admin:false,can_create:false,restaurants:[{id:'r1',name:'Local sintético',role:'viewer',worker_id:'w1',read_scope:'personal'}]};
const data={
 propina_account_context:context,turnia_is_worker_team:false,turnia_booking_staff_allowed:true,turnia_coupon_staff_allowed:false,
 turnia_booking_day:{rooms:[{id:'r',name:'Terraza principal',active:true}],tables:[{id:'t',room_id:'r',name:'Mesa 12',capacity:4,active:true,floor_slot:72,floor_revision:1}],bookings:[{id:'b',revision:2,table_ids:['t'],guest_name:'Persona de prueba',guest_contact:'cliente.de.prueba.con.correo.largo@example.invalid',party_size:3,starts_at:'2026-12-16T00:00:00Z',ends_at:'2026-12-16T01:30:00Z',status:'confirmed',note:''}]},
 turnia_booking_request_list:{requests_enabled:true,code:'11111111-1111-4111-8111-111111111111',requests:[{id:'q',guest_name:'Nombre de prueba',email:'cliente.de.prueba.con.correo.largo@example.invalid',party_size:4,local_start:'2026-12-15T19:00'}]},
 turnia_booking_mail_day:{total:0,messages:[],enabled:false},turnia_booking_schedule:{blocks:[]},turnia_booking_waitlist_list:[]};
localStorage.setItem('turnia_guide_v1_test-user',JSON.stringify({done:true,step:9}));
window.supabase={createClient:()=>({auth:{onAuthStateChange:()=>{},getSession:async()=>({data:{session:{user}}}),getUser:async()=>({data:{user}})},rpc:async(name,args)=>({data:data[name]??[]}),from:()=>({select:()=>({eq:async()=>({data:[]})})})})};"""
captcha="""const widgets=new Map();
window.turnstile={
 render(target,cfg){
  const el=typeof target==='string'?document.querySelector(target):target;
  const frame=document.createElement('div');
  frame.style.cssText=cfg.size==='compact'?'width:150px;height:140px':'width:300px;height:65px';
  el.append(frame);widgets.set(el.id,cfg);cfg.callback('synthetic');return el.id;
 },
 reset(id){widgets.get(id).callback('synthetic')},remove(id){widgets.delete(id)}
};"""
code='11111111-1111-4111-8111-111111111111'
booking='22222222-2222-4222-8222-222222222222'
guest_calls=[]
def route(req):
 u=urlparse(req.request.url)
 if u.hostname=='cdn.jsdelivr.net':return req.fulfill(body=stub,content_type='text/javascript')
 if u.hostname=='challenges.cloudflare.com':
  if width==320 and '/carta.html' in req.request.frame.url:return req.abort()
  return req.fulfill(body=captcha,content_type='text/javascript')
 if u.path.endswith('/turnia_marketing_config'):
  return req.fulfill(json={'privacy_url':'https://example.test/privacy','captcha_site_key':'testing','consent_version':'v1'})
 if u.path.endswith('/turnia_booking_link_for_menu'):return req.fulfill(json=booking)
 if u.path.endswith('/turnia-marketing-signup'):raise AssertionError('Unexpected commercial signup')
 if u.path.endswith('/turnia-booking-guest'):
  args=req.request.post_data_json
  assert args['code']==booking
  guest_calls.append(args)
  if args['action']=='config':return req.fulfill(json={'name':'Restaurante para pruebas','advance_days':30,'privacy_url':'https://example.test/privacy','menu_code':code,'captcha_site_key':'testing'})
  if args['action']=='slots':return req.fulfill(json={'slots':[] if args['guests']==40 else [args['date']+'T19:00']})
  if args['action']=='request':return req.fulfill(json={'received':True,'confirmed':False})
  raise AssertionError('Unexpected operation')
 if u.path.endswith('/turnia_public_menu'):
  return req.fulfill(json={'name':'Restaurante para pruebas','intro':'Carta de diciembre','logo':'','footer':'Precios en CLP','categories':[{'id':'c','name':'Bebidas','subcategories':[{'id':'s','name':'Cafés de especialidad'}],'items':[{'id':'i','name':'Café con leche de almendra','description':'Café de grano','price':3900,'image':'','subcategory_id':'s','available':True},{'id':'f','name':'Agua mineral','description':'','price':2100,'image':'','available':False}]}]})
 if u.hostname!='turnia.test':return req.abort()
 path=(dist/u.path.lstrip('/')).resolve()
 if not path.is_relative_to(dist) or not path.is_file():return req.abort()
 return req.fulfill(path=path)
with sync_playwright() as p:
 browser=p.chromium.launch(executable_path=os.environ.get('TURNIA_CHROMIUM'),headless=True)
 for width in [320,360,390,768,1280]:
  page=browser.new_page(viewport={'width':width,'height':844},service_workers='block',has_touch=width<1000)
  page.set_default_timeout(4000)
  errors=[]
  page.on('pageerror',lambda err:errors.append(str(err)))
  page.route('**/*',route)
  page.goto('https://turnia.test/index.html')
  if width<801:page.locator('#menuToggle').click()
  page.locator('#reservationsNav').click()
  assert page.locator('[data-booking=new-room]').count()==0
  assert page.locator('#bookingMetricsDays').count()==0
  page.locator('#bookingFloor summary').click()
  assert page.locator('[data-floor-view=list]').get_attribute('aria-pressed')==('true' if width<=700 else 'false')
  page.locator('[data-floor-view=list]').click()
  page.locator('.floor-list [data-floor-table]').click()
  assert 'Confirmada' in page.locator('.floor-info').inner_text()
  assert page.locator('[data-slot]').count()==0
  page.locator('[data-floor-view=map]').click()
  def scroll():
   return page.locator('.floor-scroll').evaluate('(e)=>[e.scrollLeft,e.scrollTop]')
  page.locator('.floor-scroll').evaluate('(e)=>{e.scrollTop=e.scrollHeight;e.scrollLeft=e.scrollWidth}')
  before=scroll()
  assert before[1]>0
  page.locator('[data-floor-table]').click()
  assert scroll()==before,(width,scroll(),before)
  assert page.locator('[data-slot]:enabled').count()==0
  def check(view):
   dims=page.evaluate("""() => [document.documentElement.scrollWidth, ...Array.from(document.querySelectorAll('#reservations *')).filter(e=>e.getBoundingClientRect().right>innerWidth+2&&!e.closest('.floor-scroll')&&e.offsetWidth>0).map(e=>e.id||e.tagName+'.'+e.className).slice(0,10)]""")
   assert dims==[width],(view,width,dims)
   print(width,view,'PASS',flush=True)
  check('agenda')
  assert page.locator('.booking-summary .panel').nth(0).bounding_box()['y']==page.locator('.booking-summary .panel').nth(1).bounding_box()['y']
  page.locator('[data-booking="new"]').click()
  page.locator('#bookingForm input[name="guest_name"]').fill('Nombre de prueba')
  check('form')
  page.locator('[data-booking="clear-booking"]').click()
  page.locator('[data-wait="new"]').click()
  check('wait')
  page.goto('https://turnia.test/carta.html?c=11111111-1111-4111-8111-111111111111')
  page.locator('.menu-subcategory').wait_for()
  page.locator('#marketingSkip').wait_for()
  if width==320:page.get_by_text('No pudimos cargar',exact=False).wait_for()
  else:page.locator('#marketingCaptcha div').wait_for()
  assert page.locator('#marketingSkip').bounding_box()['y'] < page.locator('#marketingName').bounding_box()['y']
  assert not page.locator('#marketingConsent').is_checked()
  assert page.evaluate('document.documentElement.scrollWidth===innerWidth')
  assert page.locator('#marketingCaptcha').evaluate('e=>e.scrollWidth<=e.clientWidth')
  page.locator('#marketingSkip').click()
  assert page.locator('#menuFilters').evaluate('e=>e===document.activeElement')
  assert page.locator('.menu-dish').count()==2
  assert page.evaluate('document.documentElement.scrollWidth===innerWidth')
  page.locator('#menuSearch').fill('cafes')
  assert page.locator('.menu-dish').count()==1
  assert 'almendra' in page.locator('.menu-dish').inner_text()
  print(width,'public menu + search PASS',flush=True)
  guest_calls.clear()
  page.locator('#menuBookingAnchor').click()
  page.locator('#bookingGuestSearch').wait_for()
  assert page.locator('#bookingMenuAnchor').get_attribute('href')=='carta.html?c='+code
  guests=page.locator('input[name=guests]')
  for n in [40,2,3]:
   guests.fill(str(n))
   assert page.locator('#bookingGuestRequest').is_hidden()
   page.locator('#bookingGuestSearch button').click()
   if n==40:
    page.get_by_text('No encontramos horarios',exact=False).wait_for()
    continue
   page.locator('#bookingSelection').wait_for()
   assert str(n)+' personas' in page.locator('#bookingSelection').inner_text()
   assert page.locator('#bookingSelection').evaluate('e=>e===document.activeElement')
  assert page.evaluate('document.documentElement.scrollWidth===innerWidth')
  page.locator('[name=name]').fill('Nombre de prueba')
  page.locator('[name=email]').fill('cliente@example.test')
  page.locator('#bookingGuestRequest button').click()
  assert guest_calls[-1]['action']=='slots'
  page.locator('[name=privacy]').check()
  page.locator('#bookingGuestRequest button').click()
  page.locator('#bookingGuestResend').wait_for()
  assert 'espera la confirmación' in page.locator('#bookingGuestNotice').inner_text()
  assert [a['action'] for a in guest_calls]==['config','slots','slots','slots','request']
  assert guest_calls[-1]['guests']==3 and guest_calls[-1]['privacy_ack'] is True and 'consent' not in guest_calls[-1]
  assert page.evaluate('document.documentElement.scrollWidth===innerWidth')
  print(width,'booking request + separate privacy PASS',flush=True)
  assert not errors,errors
  page.close()
 browser.close()
