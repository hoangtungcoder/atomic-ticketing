import boto3, json, runpy
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from boto3.dynamodb.conditions import Attr, Key
repo=Path.home()/'atomic-ticketing'
p=repo/'work/tc09/w4-paced-20261230-095450-0892a3'
load=json.loads((p/'load.json').read_text())
account, region, event_id=load['accountId'],load['region'],load['eventId']
assert account=='504699785828' and region=='us-east-1' and event_id=='show-tc09-w4-paced-20261230-095450-0892a3' and load['loadProfile']=='paced'
rows=load['results']
assert len(rows)==load['attemptsSent'] and all(x['eventId']==event_id for x in rows)
assert len({x['buyerId'] for x in rows})==len(rows)
s=boto3.Session(region_name=region)
assert s.client('sts').get_caller_identity()['Account']==account
api=s.client('apigatewayv2')
routes={r['RouteKey']:r['AuthorizationType'] for r in api.get_routes(ApiId=load['apiId'])['Items']}
assert len(routes)==3 and set(routes.values())=={'AWS_IAM'},routes
sqs=s.client('sqs'); attrs=['ApproximateNumberOfMessages','ApproximateNumberOfMessagesNotVisible','ApproximateNumberOfMessagesDelayed']
queues={}
for name in ('ticketing-purchase.fifo','ticketing-purchase-dlq.fifo'):
    q=sqs.get_queue_url(QueueName=name)['QueueUrl']
    queues[name]=sqs.get_queue_attributes(QueueUrl=q,AttributeNames=attrs)['Attributes']
assert all(queues['ticketing-purchase.fifo'].get(x)=='0' for x in attrs),queues
helpers=runpy.run_path(str(repo/'tests/week-4/tc09-reconcile.py'))
ddb=s.resource('dynamodb')
ev=ddb.Table('ticketing-events').get_item(Key={'eventId':event_id},ConsistentRead=True)['Item']
tk=helpers['collect'](ddb.Table('ticketing-tickets').query,KeyConditionExpression=Key('eventId').eq(event_id),ConsistentRead=True)
od=helpers['collect'](ddb.Table('ticketing-orders').scan,FilterExpression=Attr('eventId').eq(event_id),ConsistentRead=True)
summary=helpers['inspect_snapshot'](event_id,ev,tk,od)
comparison=helpers['compare_load'](load,od)
other=[{k:r.get(k) for k in ('startedAt','status','ticketId','buyerId','apiError','apiRequestId')} for r in rows if r['status']!=202]
accepted_match=not summary['problems'] and all(not v for k,v in comparison.items() if k!='http202')
result={'capturedAt':datetime.now(timezone.utc).isoformat(),'accountId':account,'region':region,'eventId':event_id,'runId':load['runId'],'loadProfile':'paced','attemptsSent':len(rows),'plannedRequests':load['requestCount'],'httpStatusCounts':dict(Counter(r['status'] for r in rows)),'otherResponses':other,'stopReason':load['stopReason'],'summary':summary,'loadComparison':comparison,'acceptedOrdersReconciled':accepted_match,'postLoadQueues':queues,'routes':routes,'event':ev,'tickets':tk,'orders':od}
with (p/'reconcile-partial.json').open('x') as f: json.dump(result,f,indent=2,default=helpers['encode_decimal'])
print('PACED TC09 | DYNAMODB RECONCILIATION |',result['capturedAt'])
print('AWS account:',account,'Region:',region,'Event:',event_id)
print('Requests:',len(rows),'/',load['requestCount'],'| HTTP:',result['httpStatusCounts'],'| Stop:',load['stopReason'])
for r in other: print('Non-202:',r['status'],'Ticket:',r['ticketId'],'API request ID:',r['apiRequestId'],'API error:',r['apiError'])
print('Orders:',summary['orderStatuses'],'| 202 order IDs matched:',accepted_match)
print('Inventory initial:',summary['initial'],'remaining:',summary['remaining'],'SOLD:',summary['sold'],'CONFIRMED:',summary['confirmed'])
print('Duplicate confirmed ticket IDs:',summary['duplicateConfirmedTicketIds'],'| problems:',summary['problems'])
print('Purchase FIFO / DLQ:',[tuple(queues[k][a] for a in attrs) for k in queues],'| all routes AWS_IAM')
print('Evidence:',p/'reconcile-partial.json')
