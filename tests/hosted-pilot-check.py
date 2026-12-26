"""Checks for the 22 December isolated fixture only. No admin key or real addresses."""
import argparse, concurrent.futures as futures, datetime, json, pathlib, urllib.request, urllib.error, uuid
parser=argparse.ArgumentParser()
parser.add_argument('--config',required=True)
parser.add_argument('--credentials',required=True)
parser.add_argument('flow',choices=['day','growth','renew'])
args=parser.parse_args()
cfg=json.loads(pathlib.Path(args.config).read_text())
base=cfg['url']
if not __debug__ or base!='https://srxwrfzdkyibbnjtxezk.supabase.co' or not cfg['key'].startswith('sb_publishable_'):
 raise SystemExit('Isolated QA only. Use the public key and assertions enabled.')
passwords=json.loads(pathlib.Path(args.credentials).read_text())['passwords']
tokens={}
def api(path,body,role=None,expected=(200,)):
 headers={'Content-Type':'application/json','apikey':cfg['key']}
 if role:headers['Authorization']='Bearer '+tokens[role]
 req=urllib.request.Request(base+path,None if body is None else json.dumps(body).encode(),headers)
 try:
  with urllib.request.urlopen(req,timeout=55) as response:
   status=response.status
   raw=response.read()
 except urllib.error.HTTPError as error:status=error.code;raw=error.read()
 assert status in expected,(path,status)
 return json.loads(raw) if raw and status==200 else None
def rpc(fn,body,role,expected=(200,)):return api('/rest/v1/rpc/'+fn,body,role,expected)
def rows(name,fields,role):return api('/rest/v1/'+name+'?select='+fields,None,role)
def login(role):
 data=api('/auth/v1/token?grant_type=password',dict(email='turnia.qa22.'+role+'@example.test',password=passwords[role]))
 tokens[role]=data['access_token']
def parallel(actions):
 with futures.ThreadPoolExecutor(max_workers=4) as pool:return list(pool.map(lambda f:f(),actions))
def tip_close():
 a='owner_a'
 rid=rows('propina_restaurants','id',a)[0]['id']
 people=sorted(rows('propina_workers','id,name',a),key=lambda x:x['name'])
 assert len(people)==4
 ids=sorted(p['id'] for p in people[:2])
 tip=dict(id=str(uuid.uuid4()),reference='qa22-'+uuid.uuid4().hex,amount=20001,method='equal',payment='debito',
  allocations=[dict(worker_id=w,amount=10001-i) for i,w in enumerate(ids)])
 payload=dict(gross=250000,hours=8,tips=[tip],workers=[dict(worker_id=w['id'],hours=8,participation=1) for w in people])
 day=datetime.date.today().isoformat()
 body=dict(p_restaurant=rid,p_date=day,p_scope='DAY',p_payload=payload,p_expected_revision=0,p_request_id=str(uuid.uuid4()),p_confirmed=True,p_reason='')
 def close():return rpc('turnia_close_day',body,a)
 result=close()
 assert result['shared']==229999 and close()==result
 print('PASS day closure and repeat with same request',flush=True)
 def payouts():return rows('propina_day_settlements','calculated_clp,work_date',a)
 def specials():return rows('turnia_special_allocations','worker_id,amount_clp',a)
 def private():return rows('turnia_special_allocations','worker_id,amount_clp','worker')
 def other():return rows('turnia_special_allocations','worker_id,amount_clp','owner_b')
 base_pay,extra,visible,foreign=parallel([payouts,specials,private,other])
 assert len(base_pay)==4 and sum(x['calculated_clp'] for x in base_pay)==229999
 assert sorted(x['amount_clp'] for x in extra)==[10000,10001] and len(visible)==1 and not foreign
 assert not rows('turnia_tip_closures','restaurant_id','worker')
 print('PASS 250000 = 229999 + 20001, personal view and foreign isolation',flush=True)
def membership(plan):
 b='owner_b'
 rid=rows('propina_restaurants','id',b)[0]['id']
 key=str(uuid.uuid4())
 def request(role,verb,expected=(200,)):
  return rpc('turnia_membership_requests',dict(p_restaurant=None if role=='platform' else rid,p_action=verb,p_id=None if verb=='list' else key,p_value=plan if verb=='request' else None),role,expected)
 def terms():return next(t for t in rpc('propina_membership_context',{},b) if t['restaurant_id']==rid)
 def ops():return rpc('turnia_owner_operations',{},'platform')
 before=terms()
 assert before['payment_status']=='trial'
 assert request(b,'request')['status']=='pending'
 assert ops()['plans']==1
 parallel([lambda:request('owner_a','accept',(403,)),lambda:request('worker','list',(403,)),lambda:rpc('turnia_owner_operations',{},b,(403,))])
 assert request('platform','offer')['status']=='review'
 offered=next(v for v in request(b,'list') if v['id']==key)['offer']
 assert offered['price']==0 and offered['plan']=='growth' and offered['renew']==(plan=='renew')
 print('PASS offer, roles and private operational counts',flush=True)
 results=parallel([lambda:request(b,'accept'),lambda:request(b,'accept')])
 assert all(x['applied'] for x in results)
 after=terms()
 assert after['marketing_plan']=='Crecimiento' and after['payment_status']=='trial'
 if plan=='renew':
  assert after['duration_days']==30 and before['membership_id']!=after['membership_id']
 else:assert after['expires_at']==before['expires_at']
 assert ops()['plans']==0
 assert rpc('turnia_plan_status',dict(p_restaurant=rid),b)['rights']['contact_limit']==500
 print('PASS',plan,'concurrent acceptance, unchanged billing and effective limit',flush=True)
roles=['owner_a','owner_b','worker']+([] if args.flow=='day' else ['platform'])
parallel([lambda r=r:login(r) for r in roles])
if args.flow=='day':tip_close()
else:membership(args.flow)
