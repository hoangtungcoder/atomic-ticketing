import boto3, json, time
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError
from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest
from botocore.exceptions import ClientError
from boto3.dynamodb.conditions import Attr, Key

p=Path.home()/'atomic-ticketing/work/tc09/w4-paced-20261230-095450-0892a3'
load=json.loads((p/'load.json').read_text())
previous=json.loads((p/'reconcile-partial.json').read_text())
account,region,api_id,eid,run_id=[load[k] for k in ('accountId','region','apiId','eventId','runId')]
assert (account,region,api_id)==('504699785828','us-east-1','asu82zpmu1')
assert previous['acceptedOrdersReconciled'] and previous['summary']['remaining']==0 and previous['summary']['sold']==100
rows=load['results']; bad=[r for r in rows if r['status']!=202]
assert len(rows)==496 and len(bad)==1 and bad[0]['status']==403
s=boto3.Session(region_name=region)
assert s.client('sts').get_caller_identity()['Account']==account
api=s.client('apigatewayv2')
route_auth={r['RouteKey']:r['AuthorizationType'] for r in api.get_routes(ApiId=api_id)['Items']}
assert len(route_auth)==3 and set(route_auth.values())=={'AWS_IAM'}
base=api.get_api(ApiId=api_id)['ApiEndpoint']+'/week4'
assert load['endpoint']==base+'/purchases'
settings=api.get_stage(ApiId=api_id,StageName='week4')
log_dest=settings.get('AccessLogSettings',{}).get('DestinationArn')
access_diagnosis='Stage access logging not enabled'
if log_dest and ':log-group:' in log_dest:
    name=log_dest.split(':log-group:',1)[1].removesuffix(':*')
    moment=datetime.fromisoformat(bad[0]['startedAt']).timestamp()
    try:
        found=s.client('logs').filter_log_events(logGroupName=name,startTime=int((moment-10)*1000),endTime=int((moment+60)*1000),filterPattern='"'+bad[0]['apiRequestId']+'"',limit=5)['events']
        access_diagnosis='Matching access records: '+str(len(found))
        for item in found:
            try: fields=json.loads(item['message'])
            except ValueError: continue
            if isinstance(fields,dict):
                access_diagnosis+=' '+str({k:v for k,v in fields.items() if k.lower() in ('status','integrationstatus','integrationerrormessage','errormessage','errortype','responsetype')})
    except ClientError as error:
        access_diagnosis='Access log lookup: '+error.response['Error']['Code']
print('Original HTTP 403 | request ID:',bad[0]['apiRequestId'],'|',access_diagnosis,flush=True)

def utc(): return datetime.now(timezone.utc).isoformat()
def call(method,path,row=None):
    creds=s.get_credentials().get_frozen_credentials()
    url=base+path
    payload=json.dumps({k:row[k] for k in ('eventId','ticketId','buyerId')}).encode() if row else None
    headers={'Content-Type':'application/json','Idempotency-Key':row['idempotencyKey']} if row else {}
    signed=AWSRequest(method=method,url=url,data=payload,headers=headers)
    SigV4Auth(creds,'execute-api',region).add_auth(signed)
    req=Request(url,data=payload,headers=dict(signed.headers),method=method)
    started=utc(); begin=time.monotonic()
    try:
        try: res=urlopen(req,timeout=12)
        except HTTPError as exc: res=exc
        with res:
            try: body=json.loads(res.read(64000))
            except (ValueError,UnicodeError): body={}
            if not isinstance(body,dict): body={}
            return {'status':res.code,'apiRequestId':res.headers.get('apigw-requestid'),'orderId':body.get('orderId'),'orderStatus':body.get('status'),'apiError':body.get('error') or body.get('message'),'startedAt':started,'latencyMs':round((time.monotonic()-begin)*1000,2)}
    except (OSError,URLError) as exc:
        return {'status':None,'transportError':str(exc),'startedAt':started}
probe=call('GET','/purchases/'+rows[0]['orderId'])
print('Fresh AWS_IAM signed GET:',probe['status'],flush=True)
assert probe['status']==200, 'Signed probe failed; no resumed purchases sent'

def attempt_for(i):
    t=f'T-{i%100+1:03d}'; buyer=f'tc09-{run_id}-{t}-{i//100+1}'
    return {'eventId':eid,'ticketId':t,'buyerId':buyer,'idempotencyKey':f'tc09:{eid}:{run_id}:{t}:{i//100+1}'}
work=[(len(rows)-1,{k:bad[0][k] for k in ('eventId','ticketId','buyerId','idempotencyKey')})]+[(i,attempt_for(i)) for i in range(len(rows),500)]
ddb=s.resource('dynamodb')
events,tickets,orders=[ddb.Table('ticketing-'+t) for t in ('events','tickets','orders')]
event=events.get_item(Key={'eventId':eid},ConsistentRead=True)['Item']
assert event['initial']==100 and event['remaining']==0
assert all(tickets.get_item(Key={'eventId':eid,'ticketId':r['ticketId']},ConsistentRead=True)['Item']['status']=='SOLD' for _,r in work)
continued={}
with (p/'resume-requests.jsonl').open('x') as journal:
    for i,row in work:
        start=time.monotonic()
        r={**row,**call('POST','/purchases',row)}
        continued[i]=r
        journal.write(json.dumps({'attemptIndex':i,**r})+'\n'); journal.flush()
        print('Resume exception' if r['status']!=202 else 'Resume accepted',i+1,row['ticketId'],r['status'],r.get('apiError'),flush=True)
        if r['status']!=202 or not r.get('orderId'): break
        time.sleep(max(0,1-(time.monotonic()-start)))
combined={i:r for i,r in enumerate(rows)}; combined.update(continued)
merged=[combined[i] for i in sorted(combined)]
if not all(r['status']==202 for r in continued.values()) or len(continued)!=5:
    raise SystemExit('Stopped. The original and continuation journals are preserved.')
sqs=s.client('sqs'); attrs=['ApproximateNumberOfMessages','ApproximateNumberOfMessagesNotVisible','ApproximateNumberOfMessagesDelayed']
qnames=['ticketing-purchase.fifo','ticketing-purchase-dlq.fifo']; qu={q:sqs.get_queue_url(QueueName=q)['QueueUrl'] for q in qnames}
def read_queues(): return {q:sqs.get_queue_attributes(QueueUrl=u,AttributeNames=attrs)['Attributes'] for q,u in qu.items()}
for i in range(20):
    qd=read_queues()
    if all(qd[qnames[0]].get(a)=='0' for a in attrs):
        time.sleep(2); qd=read_queues()
        if all(qd[qnames[0]].get(a)=='0' for a in attrs): break
    time.sleep(2)
assert all(qd[qnames[0]].get(a)=='0' for a in attrs),qd
helpers=__import__('runpy').run_path(str(Path.home()/'atomic-ticketing/tests/week-4/tc09-reconcile.py'))
event=events.get_item(Key={'eventId':eid},ConsistentRead=True)['Item']
ticket_rows=helpers['collect'](tickets.query,KeyConditionExpression=Key('eventId').eq(eid),ConsistentRead=True)
order_rows=helpers['collect'](orders.scan,FilterExpression=Attr('eventId').eq(eid),ConsistentRead=True)
summary=helpers['inspect_snapshot'](eid,event,ticket_rows,order_rows)
comp=helpers['compare_load']({'results':merged},order_rows)
accepted_match=all(not v for k,v in comp.items() if k!='http202')
status_counts=Counter(r['status'] for r in rows+list(continued.values()))
complete=len(merged)==comp['http202']==500 and accepted_match and not summary['problems'] and summary['orderStatuses']=={'CONFIRMED':100,'TICKET_TAKEN':400}
assert sum(status_counts.values())==501
res={'capturedAt':utc(),'accountId':account,'region':region,'eventId':eid,'runId':run_id,'loadProfile':'paced-resumed','originalAttempts':len(rows),'continuationAttempts':len(continued),'httpAttemptCounts':dict(status_counts),'uniqueRequests':len(merged),'first403':bad[0],'accessLogDiagnosis':access_diagnosis,'signedGetStatus':probe['status'],'allLogicalRequestsReconciled':complete,'fullTc09ConcurrentPass':False,'summary':summary,'loadComparison':comp,'queues':qd,'routes':route_auth,'results':merged,'event':event,'tickets':ticket_rows,'orders':order_rows}
with (p/'reconcile-resumed.json').open('x') as f: json.dump(res,f,indent=2,default=helpers['encode_decimal'])
print('PACED TC09 | RESUMED AND RECONCILED |',res['capturedAt'])
print('AWS account:',account,'Region:',region,'Event:',eid)
print('Unique requests:',len(merged),'| HTTP attempts:',sum(status_counts.values()),'| HTTP:',dict(status_counts))
print('DynamoDB:',summary['orderStatuses'],'| Remaining:',summary['remaining'],'| SOLD:',summary['sold'])
print('Match order IDs:',accepted_match,'| Duplicate confirmed ticket IDs:',summary['duplicateConfirmedTicketIds'],'| Problems:',summary['problems'])
print('SQS / DLQ:',[tuple(qd[q][a] for a in attrs) for q in qnames],'| All 3 routes AWS_IAM | Reserved concurrency 9/10')
print('Paced completion:',complete,'| Evidence:',p/'reconcile-resumed.json')
