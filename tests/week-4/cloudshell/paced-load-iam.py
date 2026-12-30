import boto3, json, math, time
from concurrent.futures import ThreadPoolExecutor, wait, FIRST_COMPLETED
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError
from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest

p=Path.home()/'atomic-ticketing/work/tc09/w4-paced-20261230-095450-0892a3'
manifest=json.loads((p/'preflight.json').read_text())
account, region, api_id, event_id, run_id, base = (manifest[k] for k in ('accountId','region','apiId','eventId','runId','endpoint'))
s=boto3.Session(region_name=region)
assert s.client('sts').get_caller_identity()['Account']==account
api=s.client('apigatewayv2')
def routes(): return {r['RouteKey']:r['AuthorizationType'] for r in api.get_routes(ApiId=api_id)['Items']}
assert routes()==manifest['routes'], 'AWS IAM routes changed'
lambda_api=s.client('lambda')
assert all(lambda_api.get_function_concurrency(FunctionName=k).get('ReservedConcurrentExecutions')==v for k,v in manifest['lambdaReserved'].items())
e=s.resource('dynamodb').Table('ticketing-events').get_item(Key={'eventId':event_id},ConsistentRead=True)['Item']
assert e['initial']==e['remaining']==100 and e['status']=='OPEN', 'Fixture is no longer fresh'
sqs=s.client('sqs')
attrs=['ApproximateNumberOfMessages','ApproximateNumberOfMessagesNotVisible','ApproximateNumberOfMessagesDelayed']
queue_urls={name:sqs.get_queue_url(QueueName=name)['QueueUrl'] for name in manifest['queues']}
def depths(): return {name:sqs.get_queue_attributes(QueueUrl=url,AttributeNames=attrs)['Attributes'] for name,url in queue_urls.items()}
def empty(a): return all(a.get(k)=='0' for k in attrs)
assert all(empty(d) for d in depths().values()), 'Queue is not empty'
creds=s.get_credentials().get_frozen_credentials()
def utc(): return datetime.now(timezone.utc).isoformat()
def percentiles(vals):
    vals=sorted(vals)
    return {f'p{n}':round(vals[math.ceil(len(vals)*n/100)-1],2) if vals else None for n in (50,95,99)}
def request_one(i):
    t=f'T-{i%100+1:03d}'; buyer=f'tc09-{run_id}-{t}-{i//100+1}'; key=f'tc09:{event_id}:{run_id}:{t}:{i//100+1}'
    row={'eventId':event_id,'ticketId':t,'buyerId':buyer,'idempotencyKey':key}
    data=json.dumps({'eventId':event_id,'ticketId':t,'buyerId':buyer}).encode()
    addr=base+'/purchases'
    signed=AWSRequest(method='POST',url=addr,data=data,headers={'Content-Type':'application/json','Idempotency-Key':key})
    SigV4Auth(creds,'execute-api',region).add_auth(signed)
    req=Request(addr,data=data,headers=dict(signed.headers),method='POST')
    start=time.monotonic(); stamp=utc()
    try:
        try: response=urlopen(req,timeout=12)
        except HTTPError as exc: response=exc
        with response:
            try: body=json.loads(response.read(64000))
            except (ValueError,UnicodeError): body={}
            if not isinstance(body,dict): body={}
            row.update(status=response.code,orderId=body.get('orderId'),orderStatus=body.get('status'),apiError=body.get('error'),apiRequestId=response.headers.get('apigw-requestid'))
    except (OSError,URLError) as exc:
        row.update(status=None,transportError=str(exc))
    return {**row,'startedAt':stamp,'latencyMs':round((time.monotonic()-start)*1000,2)}
worker='ticketing-ticket-worker'
original=lambda_api.get_function_configuration(FunctionName=worker)
original_env=original.get('Environment',{}).get('Variables',{})
muted={**original_env,'SNS_TOPIC_ARN':''}
waiter=lambda_api.get_waiter('function_updated_v2')
results={}; pending={}; failures=0; stop=None; restored=False; after_queues={}
def collect(done, journal):
    global failures, stop
    for future in sorted(done,key=lambda f:pending[f]):
        idx=pending.pop(future); r=future.result(); results[idx]=r
        journal.write(json.dumps(r)+'\n'); journal.flush()
        status=r['status']; failures=failures+1 if status is None or status==429 or status>=500 else 0
        if failures>=5: stop='Five consecutive overload or transport failures'
        if status in (401,403,404): stop='API authentication or route error'
        if len(results)%25==0: print('Progress',len(results),'/ 500 | HTTP 202:',sum(x['status']==202 for x in results.values()),flush=True)
started=utc()
print('PACED TC09 START |',started,'|',account,region,'| 1 req/s | max in-flight 2 | AWS_IAM',flush=True)
muted_config=False
try:
    with (p/'load-requests.jsonl').open('x') as journal:
        if original_env.get('SNS_TOPIC_ARN'):
            lambda_api.update_function_configuration(FunctionName=worker,RevisionId=original['RevisionId'],Environment={'Variables':muted})
            muted_config=True
            waiter.wait(FunctionName=worker,WaiterConfig={'Delay':2,'MaxAttempts':30})
            assert lambda_api.get_function_configuration(FunctionName=worker)['Environment']['Variables']==muted
        print('Worker SNS notifications muted for load test',flush=True)
        deadline=time.monotonic()
        with ThreadPoolExecutor(max_workers=2) as pool:
            for i in range(500):
                while pending:
                    done={f for f in pending if f.done()}
                    if done: collect(done,journal)
                    if stop or len(pending)<2: break
                    done,_=wait(pending,return_when=FIRST_COMPLETED)
                    collect(done,journal)
                if stop: break
                if deadline>time.monotonic(): time.sleep(deadline-time.monotonic())
                done={f for f in pending if f.done()}
                if done: collect(done,journal)
                if stop: break
                pending[pool.submit(request_one,i)]=i
                deadline=time.monotonic()+1
            if pending:
                done,_=wait(pending)
                collect(done,journal)
        for _ in range(24):
            after_queues=depths()
            if empty(after_queues['ticketing-purchase.fifo']):
                time.sleep(3); after_queues=depths()
                if empty(after_queues['ticketing-purchase.fifo']): break
            time.sleep(3)
finally:
    if muted_config:
        current=lambda_api.get_function_configuration(FunctionName=worker)
        if current['Environment']['Variables']==muted:
            lambda_api.update_function_configuration(FunctionName=worker,RevisionId=current['RevisionId'],Environment={'Variables':original_env})
            waiter.wait(FunctionName=worker,WaiterConfig={'Delay':2,'MaxAttempts':30})
            restored=lambda_api.get_function_configuration(FunctionName=worker)['Environment']['Variables']==original_env
    else:
        restored=True
rows=[results[i] for i in sorted(results)]
summary={'http202':sum(r['status']==202 for r in rows),'http429':sum(r['status']==429 for r in rows),'http5xx':sum(isinstance(r['status'],int) and r['status']>=500 for r in rows),'transportErrors':sum(r['status'] is None for r in rows),'otherHttp':sum(isinstance(r['status'],int) and r['status'] not in (202,429) and r['status']<500 for r in rows),'acceptedWithOrderId':sum(r['status']==202 and bool(r.get('orderId')) for r in rows),'latencyMs':percentiles([r['latencyMs'] for r in rows])}
finished={'accountId':account,'region':region,'apiId':api_id,'runId':run_id,'eventId':event_id,'endpoint':base+'/purchases','requestCount':500,'attemptsSent':len(rows),'loadProfile':'paced','rateLimitPerSecond':1,'clientConcurrency':2,'mode':'executed' if len(rows)==500 else 'partial','stopReason':stop,'startedAt':started,'endedAt':utc(),'snsRestored':restored,'routes':routes(),'postLoadQueues':after_queues,'summary':summary,'results':rows}
(p/'load.json').write_text(json.dumps(finished,indent=2)+'\n')
print('PACED TC09 LOAD COMPLETE |',finished['endedAt'],'|',account,region,flush=True)
print('Event:',event_id,'| Sent:',len(rows),'/ 500 | 1 req/s | Max in-flight 2',flush=True)
print('HTTP 202:',summary['http202'],'| 429:',summary['http429'],'| 5xx:',summary['http5xx'],'| Transport errors:',summary['transportErrors'],'| Other HTTP:',summary['otherHttp'],flush=True)
print('Latency (ms):',summary['latencyMs'],flush=True)
print('SNS restored:',restored,'| All 3 routes AWS_IAM:',finished['routes']==manifest['routes'],'| Purchase FIFO empty:',empty(after_queues.get('ticketing-purchase.fifo',{})),flush=True)
print('Raw log:',p/'load.json',flush=True)
