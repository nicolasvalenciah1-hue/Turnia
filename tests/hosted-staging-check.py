"""Explicitly targeted hosted QA. Credentials stay outside the repository and logs."""
import argparse,base64,concurrent.futures,datetime,json,pathlib,urllib.request,urllib.error,uuid,zoneinfo
p=argparse.ArgumentParser();p.add_argument('--config',required=True);p.add_argument('--credentials',required=True);p.add_argument('--users',required=True);args=p.parse_args()
config=json.load(open(args.config));credentials=json.load(open(args.credentials));users=json.load(open(args.users))['users']
base=config['url'];assert base=='https://nyqbftnnbdqiiipvkixo.supabase.co','Only the explicitly authorized temporary project may be tested'
key=config['key'];tokens={};passed=[]
def call(path,body=None,role=None,method='POST',headers=None,raw=None):
 h={'apikey':key,'Content-Type':'application/json'}
 if role:h['Authorization']='Bearer '+tokens[role]
 if headers:h.update(headers)
 data=raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
 req=urllib.request.Request(base+path,data=data,headers=h,method=method)
 try:
  with urllib.request.urlopen(req,timeout=40) as r:code=r.status;payload=r.read()
 except urllib.error.HTTPError as e:code=e.code;payload=e.read()
 try:result=json.loads(payload)
 except Exception:result=payload.decode(errors='replace')
 return code,result
def rpc(name,body,role=None,expected=200):
 code,data=call('/rest/v1/rpc/'+name,body,role)
 assert code==expected,(name,'unexpected HTTP',code,data if code!=200 else '')
 return data
def mark(name):passed.append(name);print('PASS',name,flush=True)
for user in users:
 status,data=call('/auth/v1/token?grant_type=password',{'email':user['email'],'password':credentials['passwords'][user['role']]})
 assert status==200,('real Auth login',user['role'],status)
 assert data['user']['id']==user['id'];tokens[user['role']]=data['access_token']
mark('Real Supabase password authentication for three synthetic identities (email delivery not tested)')
status,restaurants=call('/rest/v1/propina_restaurants?select=id,name',role='owner_a',method='GET');assert status==200 and len(restaurants)==1
rid=restaurants[0]['id'];status,other=call('/rest/v1/propina_restaurants?select=id,name',role='owner_b',method='GET');assert status==200 and len(other)==1 and other[0]['id']!=rid
status,visible=call('/rest/v1/propina_restaurants?select=id',role='worker',method='GET');assert status==200 and visible==[]
for role in ['owner_b','worker',None]:
 status,_=call('/rest/v1/rpc/turnia_menu_admin',{'p_restaurant':rid},role);assert status in (401,403),(role,status)
mark('RLS: owners see their restaurant; personal worker and other restaurant cannot administer menu')
state=rpc('turnia_menu_admin',{'p_restaurant':rid},'owner_a')
cat,item=str(uuid.uuid4()),str(uuid.uuid4())
menu={'name':'TURNIA QA A','intro':'Solo prueba','footer':'No usar para ventas','accent':'#167566','logo':'','categories':[{'id':cat,'name':'Fondos','visible':True,'items':[{'id':item,'name':'Plato sintético','description':'Prueba de publicación','price':9900,'visible':True,'available':True,'image':''}]}]}
saved=rpc('turnia_menu_save',{'p_restaurant':rid,'p_document':menu,'p_revision':state['revision'],'p_action':'draft'},'owner_a');code=saved['public_code']
# Ensure the draft-only state even on an explicit rerun.
if saved['published']:saved=rpc('turnia_menu_save',{'p_restaurant':rid,'p_document':None,'p_revision':saved['revision'],'p_action':'unpublish'},'owner_a')
assert rpc('turnia_public_menu',{'p_code':code}) is None
image_path=rid+'/'+str(uuid.uuid4())+'.png'
png=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jBnkAAAAASUVORK5CYII=')
status,data=call('/storage/v1/object/turnia-menu-images/'+image_path,role='owner_a',headers={'Content-Type':'image/png'},raw=png);assert status in (200,201),('photo upload',status,data)
for role in ['owner_b','worker']:
 status,data=call('/storage/v1/object/turnia-menu-images/'+rid+'/'+str(uuid.uuid4())+'.png',role=role,headers={'Content-Type':'image/png'},raw=png);assert status in (400,401,403),('photo isolation',role,status)
menu['categories'][0]['items'][0]['image']=base+'/storage/v1/object/public/turnia-menu-images/'+image_path
saved=rpc('turnia_menu_save',{'p_restaurant':rid,'p_document':menu,'p_revision':saved['revision'],'p_action':'publish'},'owner_a')
public=rpc('turnia_public_menu',{'p_code':code});assert public['categories'][0]['items'][0]['price']==9900
assert rid not in json.dumps({k:v for k,v in public.items() if k!='categories'})
status,_=call('/storage/v1/object/public/turnia-menu-images/'+image_path,method='GET');assert status==200
saved=rpc('turnia_menu_save',{'p_restaurant':rid,'p_document':None,'p_revision':saved['revision'],'p_action':'unpublish'},'owner_a');assert saved['public_code']==code and rpc('turnia_public_menu',{'p_code':code}) is None
mark('Real Storage photo upload/read, tenant denial, private draft, public publication and pause with stable QR code')
room=rpc('turnia_booking_room_save',{'p_restaurant':rid,'p_room':None,'p_name':'Sala QA '+uuid.uuid4().hex[:6],'p_active':True},'owner_a')
table=rpc('turnia_booking_table_save',{'p_restaurant':rid,'p_table':None,'p_room':room,'p_name':'Mesa QA','p_capacity':4,'p_active':True},'owner_a')
day=(datetime.datetime.now(zoneinfo.ZoneInfo('America/Santiago')).date()+datetime.timedelta(days=2)).isoformat()
doc={'table_ids':[table],'guest_name':'Persona ficticia','guest_contact':'qa@example.invalid','party_size':2,'local_start':day+'T19:00','duration_minutes':90,'source':'manual','status':'confirmed','note':'Solo QA'}
def booking(req,document):return call('/rest/v1/rpc/turnia_booking_save',{'p_restaurant':rid,'p_id':None,'p_revision':0,'p_request':req,'p_document':document},'owner_a')
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:results=list(pool.map(lambda _:booking(str(uuid.uuid4()),doc),range(2)))
assert sorted(r[0] for r in results)==[200,400],('concurrent exclusion',results)
request=str(uuid.uuid4());later={**doc,'local_start':day+'T21:00'}
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:duplicates=list(pool.map(lambda _:booking(request,later),range(2)))
assert all(r[0]==200 for r in duplicates) and duplicates[0][1]['id']==duplicates[1][1]['id']
for role in ['worker','owner_b']:
 status,_=call('/rest/v1/rpc/turnia_booking_day',{'p_restaurant':rid,'p_date':day},role);assert status==403,(role,status)
mark('Hosted concurrent reservation exclusion and idempotency; cross-tenant/staff denial')
report=rpc('turnia_marketing_admin',{'p_restaurant':rid,'p_search':'','p_status':'all','p_page':0},'owner_a');assert report['counts']['total']==0
for role in ['worker','owner_b']:
 status,_=call('/rest/v1/rpc/turnia_marketing_admin',{'p_restaurant':rid,'p_search':'','p_status':'all','p_page':0},role);assert status==403
status,_=call('/rest/v1/rpc/turnia_confirmation_claim',{},'owner_a');assert status==403
campaign={'title':'Campaña QA','subject':'Prueba sin envío','body':'Mensaje sintético','audience':'all','birthday_month':None,'cta':'none','accent':'#167566','discount':None,'planned_at':'2099-01-01T00:00:00Z'}
cid=rpc('turnia_campaign_save',{'p_restaurant':rid,'p_id':None,'p_revision':0,'p_document':campaign,'p_action':'planned'},'owner_a')
review={'p_restaurant':rid,'p_source':'campaign','p_id':cid,'p_revision':1,'p_approve':True,'p_coupon':None}
assert rpc('turnia_marketing_review_set',review,'owner_a') is True
rpc('turnia_campaign_save',{'p_restaurant':rid,'p_id':cid,'p_revision':1,'p_document':{**campaign,'subject':'Cambio QA'},'p_action':'planned'},'owner_a')
status,_=call('/rest/v1/rpc/turnia_marketing_review_set',review,'owner_a');assert status==400
assert rpc('turnia_marketing_review_set',{**review,'p_revision':2,'p_approve':False},'owner_a') is True
mark('Marketing contact isolation, service-only RPC denial and revision-bound campaign review')
expect={'turnia-marketing-signup':403,'turnia-booking-guest':403,'turnia-marketing-mail-worker':403,'turnia-marketing-promo-worker':403,'turnia-booking-mail-worker':403,'turnia-marketing-preferences':403,'turnia-booking-preferences':403,'turnia-marketing-one-click':400,'turnia-marketing-delivery-webhook':503,'turnia-staging-fixtures':410}
for name,expected in expect.items():
 status,_=call('/functions/v1/'+name,{});assert status==expected,('gateway',name,status,expected)
mark('Real Edge gateway: nine endpoints reject unauthorized/unconfigured requests; fixture endpoint permanently disabled')
print('RESULT:',len(passed),'hosted checks passed; no commercial email, CAPTCHA completion, payments or physical-browser validation claimed.')
