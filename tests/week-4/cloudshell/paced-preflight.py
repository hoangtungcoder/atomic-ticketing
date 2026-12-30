import json, uuid, boto3
from datetime import datetime, timezone
from pathlib import Path
from boto3.dynamodb.conditions import Key, Attr
region, account, api_id, stage = 'us-east-1', '504699785828', 'asu82zpmu1', 'week4'
s = boto3.Session(region_name=region)
assert s.client('sts').get_caller_identity()['Account'] == account, 'Wrong Lab account'
api = s.client('apigatewayv2')
endpoint = api.get_api(ApiId=api_id)['ApiEndpoint'] + '/' + stage
assert endpoint == 'https://asu82zpmu1.execute-api.us-east-1.amazonaws.com/week4', endpoint
route_keys = {'POST /purchases','GET /purchases/{orderId}','GET /events/{eventId}/availability'}
routes = {r['RouteKey']:r['AuthorizationType'] for r in api.get_routes(ApiId=api_id)['Items'] if r['RouteKey'] in route_keys}
assert routes == dict.fromkeys(route_keys, 'AWS_IAM'), routes
limits_cli = s.client('lambda')
functions = ['ticketing-sv2-purchase','ticketing-ticket-worker','ticketing-sv2-order-query','ticketing-availability']
limits = {f:limits_cli.get_function_concurrency(FunctionName=f)['ReservedConcurrentExecutions'] for f in functions}
assert list(limits.values()) == [4,3,1,1], limits
mappings = limits_cli.list_event_source_mappings(FunctionName=functions[1])['EventSourceMappings']
assert any(x['State']=='Enabled' and x['EventSourceArn'].endswith(':ticketing-purchase.fifo') for x in mappings), 'Worker trigger is not enabled'
sqs = s.client('sqs')
attrs = ['ApproximateNumberOfMessages','ApproximateNumberOfMessagesNotVisible','ApproximateNumberOfMessagesDelayed']
queues = {}
for name in ('ticketing-purchase.fifo','ticketing-purchase-dlq.fifo'):
    url = sqs.get_queue_url(QueueName=name)['QueueUrl']
    queues[name] = sqs.get_queue_attributes(QueueUrl=url,AttributeNames=attrs)['Attributes']
assert all(q.get(a)=='0' for q in queues.values() for a in attrs), queues
created = datetime.now(timezone.utc)
run_id = 'w4-paced-' + created.strftime('%Y%m%d-%H%M%S') + '-' + uuid.uuid4().hex[:6]
event_id = 'show-tc09-' + run_id
p = Path.home()/'atomic-ticketing'/'work'/'tc09'/run_id
p.mkdir(parents=True,exist_ok=False)
ddb = s.resource('dynamodb')
events, tickets, orders = [ddb.Table('ticketing-'+t) for t in ('events','tickets','orders')]
events.put_item(Item={'eventId':event_id,'name':'Week 4 paced TC09','initial':100,'remaining':100,'status':'OPEN','updatedAt':created.isoformat()},ConditionExpression='attribute_not_exists(eventId)')
with tickets.batch_writer() as batch:
    for i in range(1,101):
        batch.put_item(Item={'eventId':event_id,'ticketId':f'T-{i:03d}','status':'AVAILABLE','updatedAt':created.isoformat()})
event = events.get_item(Key={'eventId':event_id},ConsistentRead=True)['Item']
stock = tickets.query(KeyConditionExpression=Key('eventId').eq(event_id),ConsistentRead=True)
count = sum(t['status']=='AVAILABLE' for t in stock['Items'])
checks = {'FilterExpression':Attr('eventId').eq(event_id),'ConsistentRead':True,'Select':'COUNT'}
order_count = 0
while True:
    page = orders.scan(**checks)
    order_count += page['Count']
    if 'LastEvaluatedKey' not in page: break
    checks['ExclusiveStartKey'] = page['LastEvaluatedKey']
assert event['status']=='OPEN' and event['initial']==event['remaining']==100 and count==stock['Count']==100 and order_count==0
summary = {'capturedAt':datetime.now(timezone.utc).isoformat(),'accountId':account,'region':region,'apiId':api_id,'endpoint':endpoint,'runId':run_id,'eventId':event_id,'lambdaReserved':limits,'routes':routes,'queues':queues,'initial':100,'remaining':100,'availableTickets':100,'orders':0,'freshFixture':True,'loadProfile':'paced','plannedRequests':500,'paceRps':1,'maxInFlight':2,'requestsSent':0}
(p/'preflight.json').write_text(json.dumps(summary,indent=2)+'\n')
print('WEEK 4 | PACED TC09 PREFLIGHT |',summary['capturedAt'])
print('AWS account:',account,'| Region:',region,'| Stage:',stage)
print('Event:',event_id)
print('Reserved concurrency: Purchase=4 Worker=3 Query=1 Availability=1 | Total=9/10')
print('Routes: all 3 AWS_IAM | SQS trigger: Enabled | Purchase queue and DLQ: 0')
print('DynamoDB: initial=100 remaining=100 AVAILABLE=100 orders=0 | freshFixture=True')
print('Plan: 500 requests, 1 request/s, max 2 in-flight | HTTP load requests sent: 0')
print('Evidence:',p/'preflight.json')
