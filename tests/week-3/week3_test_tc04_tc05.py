#!/usr/bin/env python3
"""
Week 3 Controlled Failure Tests:
- TC04: Worker fails on attempt 1 (simulateTransientError=True), SQS FIFO retries,
        attempt 2 succeeds -> CONFIRMED, remaining decremented exactly ONCE.
- TC05: Worker fails persistently (simulateError=True) -> exceeds maxReceiveCount=3
        -> message redriven to ticketing-purchase-dlq.fifo, Order stays PENDING,
        Events.remaining is NOT decremented.
Also fetches recent CloudWatch Error log lines as verification evidence.
"""
import json
import time
import uuid
from datetime import datetime, timezone
import boto3

REGION = "us-east-1"
EVENTS_TABLE = "ticketing-events"
TICKETS_TABLE = "ticketing-tickets"
ORDERS_TABLE = "ticketing-orders"
QUEUE_NAME = "ticketing-purchase.fifo"
DLQ_NAME = "ticketing-purchase-dlq.fifo"
LOG_GROUP = "/aws/lambda/ticketing-ticket-worker"

ddb = boto3.resource("dynamodb", region_name=REGION)
sqs = boto3.client("sqs", region_name=REGION)
logs = boto3.client("logs", region_name=REGION)

events_tbl = ddb.Table(EVENTS_TABLE)
tickets_tbl = ddb.Table(TICKETS_TABLE)
orders_tbl = ddb.Table(ORDERS_TABLE)

queue_url = sqs.get_queue_url(QueueName=QUEUE_NAME)["QueueUrl"]
dlq_url = sqs.get_queue_url(QueueName=DLQ_NAME)["QueueUrl"]


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def set_visibility(seconds: int) -> None:
    sqs.set_queue_attributes(
        QueueUrl=queue_url,
        Attributes={"VisibilityTimeout": str(seconds)},
    )


def run_tc04_transient_retry() -> str:
    print("\n================ TC04: Controlled Transient Failure & SQS Retry ================")
    run_ts = now_iso()
    event_id = f"show-tc04-{uuid.uuid4().hex[:6]}"
    ticket_id = "T-001"
    order_id = f"ord-tc04-{uuid.uuid4().hex[:6]}"

    events_tbl.put_item(Item={"eventId": event_id, "initial": 1, "remaining": 1, "status": "OPEN", "updatedAt": run_ts})
    tickets_tbl.put_item(Item={"eventId": event_id, "ticketId": ticket_id, "status": "AVAILABLE", "orderId": "", "updatedAt": run_ts})
    orders_tbl.put_item(Item={
        "orderId": order_id, "buyerId": "buyer-tc04", "eventId": event_id,
        "ticketId": ticket_id, "status": "PENDING", "notificationStatus": "PENDING",
        "createdAt": run_ts, "updatedAt": run_ts,
    })

    sqs.send_message(
        QueueUrl=queue_url,
        MessageBody=json.dumps({
            "orderId": order_id, "eventId": event_id, "ticketId": ticket_id,
            "buyerId": "buyer-tc04", "simulateTransientError": True, "skipSns": True,
        }),
        MessageGroupId=event_id,
        MessageDeduplicationId=order_id,
    )
    print(f"UTC: {now_iso()} | Sent TC04 orderId={order_id} eventId={event_id} (attempt 1 will fail, attempt 2 will succeed)")

    final_order = None
    for sec in range(0, 65, 5):
        time.sleep(5)
        item = orders_tbl.get_item(Key={"orderId": order_id}).get("Item") or {}
        print(f"  [+{sec+5:2d}s] order.status={item.get('status')} lastReceiveCount={item.get('lastReceiveCount')}")
        if item.get("status") == "CONFIRMED":
            final_order = item
            break

    ev_after = events_tbl.get_item(Key={"eventId": event_id})["Item"]
    tk_after = tickets_tbl.get_item(Key={"eventId": event_id, "ticketId": ticket_id})["Item"]
    print(f"Event after : initial={ev_after['initial']}, remaining={ev_after['remaining']}")
    print(f"Ticket after: status={tk_after['status']}, orderId={tk_after['orderId']}")
    assert final_order is not None, "TC04 FAILED: Order did not reach CONFIRMED after retry!"
    assert int(final_order.get("lastReceiveCount", 0)) >= 2, "TC04 FAILED: Expected retry receiveCount >= 2!"
    assert int(ev_after["remaining"]) == 0, "TC04 FAILED: remaining must be 0 (deducted once)!"
    print(f"[PASS] TC04: Recovered on retry attempt #{final_order.get('lastReceiveCount')}, remaining=0, no double deduction!")
    return event_id


def run_tc05_persistent_dlq() -> str:
    print("\n================ TC05: Controlled Persistent Failure -> SQS FIFO DLQ ================")
    run_ts = now_iso()
    event_id = f"show-tc05-{uuid.uuid4().hex[:6]}"
    ticket_id = "T-001"
    order_id = f"ord-tc05-{uuid.uuid4().hex[:6]}"

    events_tbl.put_item(Item={"eventId": event_id, "initial": 1, "remaining": 1, "status": "OPEN", "updatedAt": run_ts})
    tickets_tbl.put_item(Item={"eventId": event_id, "ticketId": ticket_id, "status": "AVAILABLE", "orderId": "", "updatedAt": run_ts})
    orders_tbl.put_item(Item={
        "orderId": order_id, "buyerId": "buyer-tc05", "eventId": event_id,
        "ticketId": ticket_id, "status": "PENDING", "notificationStatus": "PENDING",
        "createdAt": run_ts, "updatedAt": run_ts,
    })

    sqs.send_message(
        QueueUrl=queue_url,
        MessageBody=json.dumps({
            "orderId": order_id, "eventId": event_id, "ticketId": ticket_id,
            "buyerId": "buyer-tc05", "simulateError": True, "skipSns": True,
        }),
        MessageGroupId=event_id,
        MessageDeduplicationId=order_id,
    )
    print(f"UTC: {now_iso()} | Sent TC05 orderId={order_id} eventId={event_id} (will fail 3x -> redrive to DLQ)")

    dlq_msg = None
    for sec in range(0, 95, 5):
        time.sleep(5)
        attrs = sqs.get_queue_attributes(QueueUrl=dlq_url, AttributeNames=["ApproximateNumberOfMessages"])["Attributes"]
        cnt = int(attrs.get("ApproximateNumberOfMessages", "0"))
        print(f"  [+{sec+5:2d}s] DLQ ApproximateNumberOfMessages={cnt}")
        if cnt > 0:
            resp = sqs.receive_message(
                QueueUrl=dlq_url, MaxNumberOfMessages=5,
                AttributeNames=["All"], VisibilityTimeout=5, WaitTimeSeconds=2,
            )
            for m in resp.get("Messages", []):
                if order_id in m.get("Body", ""):
                    dlq_msg = m
                    break
            if dlq_msg:
                break

    ev_after = events_tbl.get_item(Key={"eventId": event_id})["Item"]
    tk_after = tickets_tbl.get_item(Key={"eventId": event_id, "ticketId": ticket_id})["Item"]
    ord_after = orders_tbl.get_item(Key={"orderId": order_id})["Item"]

    print(f"Event after : initial={ev_after['initial']}, remaining={ev_after['remaining']} (unchanged!)")
    print(f"Ticket after: status={tk_after['status']}, orderId={tk_after['orderId']!r}")
    print(f"Order after : status={ord_after['status']} (not falsely CONFIRMED!)")
    assert dlq_msg is not None, "TC05 FAILED: Message did not arrive in DLQ!"
    print(f"DLQ MessageId={dlq_msg['MessageId']} ReceiveCount={dlq_msg['Attributes'].get('ApproximateReceiveCount')}")
    print(f"DLQ Body     ={dlq_msg['Body']}")
    assert int(ev_after["remaining"]) == 1, "TC05 FAILED: Inventory must remain 1!"
    assert ord_after["status"] == "PENDING", "TC05 FAILED: Order must stay PENDING!"
    print("[PASS] TC05: Message redriven to ticketing-purchase-dlq.fifo after 3 retries; stock & order protected!")
    return event_id


def print_recent_cloudwatch_logs(start_ms: int) -> None:
    print("\n================ CloudWatch Logs (/aws/lambda/ticketing-ticket-worker) ================")
    try:
        resp = logs.filter_log_events(
            logGroupName=LOG_GROUP,
            startTime=start_ms,
            filterPattern="?TC04 ?TC05 ?CONFIRMED ?ERROR",
            limit=25,
        )
        for ev in resp.get("events", []):
            ts = datetime.fromtimestamp(ev["timestamp"] / 1000, tz=timezone.utc).strftime("%H:%M:%S")
            print(f"  [{ts}Z] {ev['message'].strip()}")
    except Exception as exc:
        print(f"  [WARN] Could not fetch logs: {exc}")


if __name__ == "__main__":
    start_ms = int(time.time() * 1000) - 5000
    print(f"Setting temporary SQS VisibilityTimeout=15s for fast TC04/TC05 retry observation...")
    set_visibility(15)
    try:
        ev4 = run_tc04_transient_retry()
        ev5 = run_tc05_persistent_dlq()
    finally:
        set_visibility(60)
        print("\nRestored SQS VisibilityTimeout=60s.")
    time.sleep(5)
    print_recent_cloudwatch_logs(start_ms)
    print(f"\nTip: Run reconciliation on TC04 & TC05:")
    print(f"  python3 tests/week3_reconcile.py --event-id {ev4}")
    print(f"  python3 tests/week3_reconcile.py --event-id {ev5}")
