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
 turnia_booking_day:{rooms:[{id:'r',name:'Terraza principal',active:true}],tables:[{id:'t',room_id:'r',name:'Mesa 12',capacity:4,active:true,floor_slot:2,floor_revision:1}],bookings:[{id:'b',revision:2,table_ids:['t'],guest_name:'Persona de prueba',guest_contact:'cliente.de.prueba.con.correo.largo@example.invalid',party_size:3,starts_at:'2026-12-16T00:00:00Z',ends_at:'2026-12-16T01:30:00Z',status:'confirmed',note:''}]},
 turnia_booking_request_list:{requests_enabled:true,code:'11111111-1111-4111-8111-111111111111',requests:[{id:'q',guest_name:'Nombre de prueba',email:'cliente.de.prueba.con.correo.largo@example.invalid',party_size:4,local_start:'2026-12-15T19:00'}]},
 turnia_booking_mail_day:{total:0,messages:[],enabled:false},turnia_booking_schedule:{blocks:[]},turnia_booking_waitlist_list:[]};
localStorage.setItem('turnia_guide_v1_test-user',JSON.stringify({done:true,step:9}));
window.supabase={createClient:()=>({auth:{onAuthStateChange:()=>{},getSession:async()=>({data:{session:{user}}}),getUser:async()=>({data:{user}})},rpc:async(name,args)=>({data:data[name]??[]}),from:()=>({select:()=>({eq:async()=>({data:[]})})})})};"""
def route(req):
 u=urlparse(req.request.url)
 if u.hostname=='cdn.jsdelivr.net':return req.fulfill(body=stub,content_type='text/javascript')
 if u.path.endswith('/turnia_public_menu'):
  return req.fulfill(json={'name':'Restaurante para pruebas','intro':'Carta de diciembre','logo':'','footer':'Precios en CLP','categories':[{'id':'c','name':'Bebidas','subcategories':[{'id':'s','name':'Cafés de especialidad'}],'items':[{'id':'i','name':'Café con leche de almendra','description':'Café de grano','price':3900,'image':'','subcategory_id':'s','available':True},{'id':'f','name':'Agua mineral','description':'','price':2100,'image':'','available':False}]}]})
 if u.hostname!='turnia.test':return req.abort()
 path=(dist/u.path.lstrip('/')).resolve()
 if not path.is_relative_to(dist) or not path.is_file():return req.abort()
 return req.fulfill(path=path)
with sync_playwright() as p:
 browser=p.chromium.launch(executable_path=os.environ.get('TURNIA_CHROMIUM'),headless=True)
 for width in [360,390,768,1280]:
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
  page.locator('[data-floor-table]').click()
  assert page.locator('[data-slot]:enabled').count()==0
  def check(view):
   dims=page.evaluate("""() => [document.documentElement.scrollWidth, ...Array.from(document.querySelectorAll('#reservations *')).filter(e=>e.getBoundingClientRect().right>innerWidth+2&&!e.closest('.floor-scroll')&&e.offsetWidth>0).map(e=>e.id||e.tagName+'.'+e.className).slice(0,10)]""")
   assert dims[0]==width,(view,width,dims)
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
  assert page.locator('.menu-dish').count()==2
  assert page.evaluate('document.documentElement.scrollWidth===innerWidth')
  page.locator('#menuSearch').fill('cafes')
  assert page.locator('.menu-dish').count()==1
  assert 'almendra' in page.locator('.menu-dish').inner_text()
  print(width,'public menu + search PASS',flush=True)
  assert not errors,errors
  page.close()
 browser.close()
