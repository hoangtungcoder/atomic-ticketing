#!/usr/bin/env python3
"""
Week 2 Component Tests for SV1 (TC10, TC08, TC07).
Run in AWS CloudShell: python3 tests/week-2/week2_test_sv1_components.py
"""
import concurrent.futures
import json
import time
import uuid
from datetime import datetime, timezone
import boto3
from botocore.exceptions import ClientError

REGION = "us-east-1"
EVENTS_TABLE = "ticketing-events"
TICKETS_TABLE = "ticketing-tickets"
ORDERS_TABLE = "ticketing-orders"

ddb_client = boto3.client("dynamodb", region_name=REGION)
ddb_res = boto3.resource("dynamodb", region_name=REGION)
lambda_client = boto3.client("lambda", region_name=REGION)
sqs_client = boto3.client("sqs", region_name=REGION)

events_tbl = ddb_res.Table(EVENTS_TABLE)
tickets_tbl = ddb_res.Table(TICKETS_TABLE)
orders_tbl = ddb_res.Table(ORDERS_TABLE)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def run_tc10_concurrent_transact_write():
    """TC10: Two simultaneous DynamoDB TransactWriteItems competing for the exact same ticketId."""
    print("\n================ TC10: Concurrent DynamoDB TransactWriteItems ================")
    event_id = "show-tc10"
    ticket_id = "T-001"
    ts = now_iso()

    # Seed isolated event + 1 ticket + 2 PENDING orders
    events_tbl.put_item(Item={"eventId": event_id, "initial": 1, "remaining": 1, "status": "OPEN", "updatedAt": ts})
    tickets_tbl.put_item(Item={"eventId": event_id, "ticketId": ticket_id, "status": "AVAILABLE", "orderId": "", "updatedAt": ts})

    order_a = f"ord-tc10-a-{uuid.uuid4().hex[:6]}"
    order_b = f"ord-tc10-b-{uuid.uuid4().hex[:6]}"
    for oid, buyer in [(order_a, "buyer-A"), (order_b, "buyer-B")]:
        orders_tbl.put_item(Item={
            "orderId": oid, "buyerId": buyer, "eventId": event_id,
            "ticketId": ticket_id, "status": "PENDING", "createdAt": ts, "updatedAt": ts,
        })

    def attempt_buy(order_id: str):
        t0 = time.time()
        try:
            ddb_client.transact_write_items(
                TransactItems=[
                    {
                        "Update": {
                            "TableName": TICKETS_TABLE,
                            "Key": {"eventId": {"S": event_id}, "ticketId": {"S": ticket_id}},
                            "UpdateExpression": "SET #s = :sold, orderId = :oid, updatedAt = :ts",
                            "ConditionExpression": "#s = :avail",
                            "ExpressionAttributeNames": {"#s": "status"},
                            "ExpressionAttributeValues": {":sold": {"S": "SOLD"}, ":avail": {"S": "AVAILABLE"}, ":oid": {"S": order_id}, ":ts": {"S": now_iso()}},
                        }
                    },
                    {
                        "Update": {
                            "TableName": EVENTS_TABLE,
                            "Key": {"eventId": {"S": event_id}},
                            "UpdateExpression": "SET remaining = remaining - :one, updatedAt = :ts",
                            "ConditionExpression": "remaining >= :one",
                            "ExpressionAttributeValues": {":one": {"N": "1"}, ":ts": {"S": now_iso()}},
                        }
                    },
                    {
                        "Update": {
                            "TableName": ORDERS_TABLE,
                            "Key": {"orderId": {"S": order_id}},
                            "UpdateExpression": "SET #s = :confirmed, updatedAt = :ts",
                            "ConditionExpression": "#s = :pending",
                            "ExpressionAttributeNames": {"#s": "status"},
                            "ExpressionAttributeValues": {":confirmed": {"S": "CONFIRMED"}, ":pending": {"S": "PENDING"}, ":ts": {"S": now_iso()}},
                        }
                    },
                ]
            )
            return order_id, "CONFIRMED", round((time.time() - t0) * 1000, 1)
        except ClientError as exc:
            return order_id, exc.response["Error"]["Code"], round((time.time() - t0) * 1000, 1)

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        f1 = pool.submit(attempt_buy, order_a)
        f2 = pool.submit(attempt_buy, order_b)
        r1, r2 = f1.result(), f2.result()

    ev_after = events_tbl.get_item(Key={"eventId": event_id})["Item"]
    tk_after = tickets_tbl.get_item(Key={"eventId": event_id, "ticketId": ticket_id})["Item"]
    print(f"UTC: {now_iso()}")
    print(f"Result 1: {r1}")
    print(f"Result 2: {r2}")
    print(f"Event after : initial={ev_after['initial']}, remaining={ev_after['remaining']}")
    print(f"Ticket after: status={tk_after['status']}, orderId={tk_after['orderId']}")
    assert sorted([r1[1], r2[1]]) == ["CONFIRMED", "TransactionCanceledException"], "TC10 FAILED!"
    assert int(ev_after["remaining"]) == 0, "Remaining must be 0!"
    print("[PASS] TC10: Exactly 1 CONFIRMED, 1 TransactionCanceledException, remaining=0, zero overselling!")


def run_tc08_sqs_worker_and_sns():
    """TC08: Send 1 PENDING order through SQS FIFO -> Worker Lambda -> DynamoDB CONFIRMED -> SNS email."""
    print("\n================ TC08: SQS FIFO -> Ticket Worker -> SNS Email ================")
    event_id = "show-01"
    ticket_id = "T-001"
    order_id = f"ord-tc08-{uuid.uuid4().hex[:6]}"
    ts = now_iso()

    # Ensure T-001 is AVAILABLE for demo
    tickets_tbl.put_item(Item={"eventId": event_id, "ticketId": ticket_id, "status": "AVAILABLE", "orderId": "", "updatedAt": ts})
    orders_tbl.put_item(Item={
        "orderId": order_id, "buyerId": "buyer-demo-24110178", "eventId": event_id,
        "ticketId": ticket_id, "status": "PENDING", "notificationStatus": "PENDING",
        "createdAt": ts, "updatedAt": ts,
    })

    queue_url = sqs_client.get_queue_url(QueueName="ticketing-purchase.fifo")["QueueUrl"]
    sqs_client.send_message(
        QueueUrl=queue_url,
        MessageBody=json.dumps({"orderId": order_id, "eventId": event_id, "ticketId": ticket_id, "buyerId": "buyer-demo-24110178"}),
        MessageGroupId=event_id,
        MessageDeduplicationId=order_id,
    )
    print(f"Sent SQS FIFO message for orderId={order_id}. Waiting 5s for Worker Lambda...")
    time.sleep(5)

    ord_after = orders_tbl.get_item(Key={"orderId": order_id})["Item"]
    print(f"Order after : status={ord_after.get('status')}, notificationStatus={ord_after.get('notificationStatus')}")
    assert ord_after.get("status") == "CONFIRMED", f"Expected CONFIRMED, got {ord_after.get('status')}"
    print("[PASS] TC08: Order CONFIRMED via SQS FIFO -> Worker Lambda -> SNS! Check demo email inbox.")


def run_tc07_availability_cache():
    """TC07: Invoke ticketing-availability twice to verify Cache Miss -> Cache Hit (or Fallback)."""
    print("\n================ TC07: Availability Lambda (VPC + Redis Cache-Aside) ================")
    payload = json.dumps({"pathParameters": {"eventId": "show-01"}}).encode("utf-8")

    for i in (1, 2):
        t0 = time.time()
        resp = lambda_client.invoke(FunctionName="ticketing-availability", Payload=payload)
        body = json.loads(resp["Payload"].read().decode("utf-8"))
        ms = round((time.time() - t0) * 1000, 1)
        print(f"Call #{i} ({ms} ms): status={body.get('statusCode')} body={body.get('body')}")
        time.sleep(1)

    print("[INFO] If Redis is running: Call #1 = dynamodb_miss, Call #2 = cache_hit.")
    print("[INFO] If Redis is deleted: both calls = dynamodb_fallback (via free DDB Gateway Endpoint).")


if __name__ == "__main__":
    run_tc10_concurrent_transact_write()
    run_tc08_sqs_worker_and_sns()
    run_tc07_availability_cache()
