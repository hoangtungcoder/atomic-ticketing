import boto3, json, time, threading, uuid
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest
from boto3.dynamodb.types import TypeSerializer
from boto3.dynamodb.conditions import Attr

region, account, api_id = 'us-east-1', '504699785828', 'asu82zpmu1'
s = boto3.Session(region_name=region)
assert s.client('sts').get_caller_identity()['Account'] == account, 'Wrong Lab account'
api = s.client('apigatewayv2')
routes = {r['RouteKey']: r['AuthorizationType'] for r in api.get_routes(ApiId=api_id)['Items']}
assert all(routes.get(k) == 'AWS_IAM' for k in ('POST /purchases','GET /purchases/{orderId}','GET /events/{eventId}/availability')), routes
base = api.get_api(ApiId=api_id)['ApiEndpoint'] + '/week4'
assert base == 'https://asu82zpmu1.execute-api.us-east-1.amazonaws.com/week4', base
lmb = s.client('lambda')
functions = ['ticketing-sv2-purchase','ticketing-ticket-worker','ticketing-sv2-order-query','ticketing-availability']
limits = {f:lmb.get_function_concurrency(FunctionName=f)['ReservedConcurrentExecutions'] for f in functions}
assert list(limits.values()) == [4,3,1,1], limits
topic = lmb.get_function_configuration(FunctionName=functions[1]).get('Environment',{}).get('Variables',{}).get('SNS_TOPIC_ARN','')
if topic:
    subs = s.client('sns').list_subscriptions_by_topic(TopicArn=topic)
    assert not subs.get('NextToken') and all(x['Protocol']=='email' and x['Endpoint']=='24110374@student.hcmute.edu.vn' for x in subs['Subscriptions']), 'Unexpected SNS destination; no test sent'
creds = s.get_credentials().get_frozen_credentials()
def now(): return datetime.now(timezone.utc).isoformat()
def call(method, path, data=None, key=None, barrier=None):
    headers = {'Content-Type':'application/json'} if data is not None else {}
    if key: headers['Idempotency-Key'] = key
    url = base + path
    body = json.dumps(data).encode() if data is not None else None
    signed = AWSRequest(method=method, url=url, data=body, headers=headers)
    SigV4Auth(creds, 'execute-api', region).add_auth(signed)
    req = Request(url, data=body, headers=dict(signed.headers), method=method)
    if barrier: barrier.wait(timeout=5)
    stamp = now()
    try: res = urlopen(req, timeout=12)
    except HTTPError as error: res = error
    with res:
        result = json.loads(res.read())
        return {'sentAt':stamp,'http':res.code,'requestId':res.headers.get('apigw-requestid'),'body':result}
probe = call('GET','/purchases/ord-week4-race-probe-missing')
assert probe['http'] == 404, ('AWS_IAM probe failed; no fixture seeded', probe)
eid = 'show-w4-race-' + uuid.uuid4().hex[:12]
tid = 'T-001'
ddb = s.resource('dynamodb')
events, tickets, orders = (ddb.Table('ticketing-'+n) for n in ('events','tickets','orders'))
serialize = TypeSerializer().serialize
items = [('ticketing-events',{'eventId':eid,'name':'Week 4 one-ticket race','initial':1,'remaining':1,'status':'OPEN','updatedAt':now()}),('ticketing-tickets',{'eventId':eid,'ticketId':tid,'status':'AVAILABLE','orderId':'','updatedAt':now()})]
s.client('dynamodb').transact_write_items(TransactItems=[{'Put':{'TableName':table,'Item':{k:serialize(v) for k,v in item.items()},'ConditionExpression':'attribute_not_exists(eventId)'}} for table,item in items])
print('AWS',account,region,'event',eid,'reserved',sum(limits.values()),flush=True)
print('BEFORE initial=1 remaining=1 ticket=AVAILABLE buyers=3',flush=True)
barrier = threading.Barrier(3)
def buy(i):
    buyer = f'{eid}-buyer-{i}'
    return {'buyerId':buyer, **call('POST','/purchases',{'eventId':eid,'ticketId':tid,'buyerId':buyer},key=buyer,barrier=barrier)}
with ThreadPoolExecutor(max_workers=3) as pool:
    responses = list(pool.map(buy, range(1,4)))
ids = [r['body'].get('orderId') for r in responses if r['http']==202 and r['body'].get('orderId')]
for r in responses: print('REQUEST',r['http'],r['sentAt'],r['body'],flush=True)
for _ in range(20):
    found = [orders.get_item(Key={'orderId':oid},ConsistentRead=True).get('Item',{}) for oid in ids]
    if all(r.get('status') in {'CONFIRMED','TICKET_TAKEN','SOLD_OUT'} for r in found): break
    time.sleep(2)
all_orders = []
opts = {'FilterExpression':Attr('eventId').eq(eid),'ConsistentRead':True}
while True:
    page = orders.scan(**opts)
    all_orders.extend(page['Items'])
    if 'LastEvaluatedKey' not in page: break
    opts['ExclusiveStartKey'] = page['LastEvaluatedKey']
event = events.get_item(Key={'eventId':eid},ConsistentRead=True)['Item']
ticket = tickets.get_item(Key={'eventId':eid,'ticketId':tid},ConsistentRead=True)['Item']
counts = Counter(o['status'] for o in all_orders)
winners = [o['orderId'] for o in all_orders if o['status']=='CONFIRMED']
passed = (len(ids)>=2 and len(set(ids))==len(ids) and set(ids)=={o['orderId'] for o in all_orders} and counts=={'CONFIRMED':1,'TICKET_TAKEN':len(ids)-1} and winners==[ticket.get('orderId')] and ticket['status']=='SOLD' and event['initial']==1 and event['remaining']==0)
summary = {'accountId':account,'region':region,'apiId':api_id,'eventId':eid,'capturedAt':now(),'concurrency':limits,'before':{'initial':1,'remaining':1,'status':'AVAILABLE'},'requests':responses,'accepted':len(ids),'orders':all_orders,'statusCounts':dict(counts),'ticket':ticket,'remaining':int(event['remaining']),'pass':passed}
out = Path.home()/'atomic-ticketing'/'work'/'week4-race'/f'{eid}.json'
out.parent.mkdir(parents=True,exist_ok=True)
out.write_text(json.dumps(summary,indent=2,default=int))
print('AFTER remaining',event['remaining'],'ticket',ticket['status'],'orders',dict(counts),'PASS',passed,flush=True)
print('EVIDENCE',out,flush=True)
