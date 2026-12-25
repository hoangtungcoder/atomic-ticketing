#!/usr/bin/env python3
"""
Week 3 Data Reconciliation Script (Orders / Tickets / Events by orderId + SQS/DLQ counts).
Verifies all 4 invariants from docs/architecture/test-plan.md:
  1. count(Tickets.status == SOLD) == count(Orders.status == CONFIRMED)
  2. count(distinct ticketId in CONFIRMED Orders) == count(CONFIRMED Orders)
  3. Events.initial == Events.remaining + count(Tickets.status == SOLD)
  4. Bidirectional check: every SOLD Ticket.orderId matches a CONFIRMED Order and vice versa.
Usage: python3 tests/week3_reconcile.py --event-id <eventId>
"""
import argparse
from collections import Counter
from datetime import datetime, timezone
import boto3
from boto3.dynamodb.conditions import Attr, Key

REGION = "us-east-1"


def scan_orders(orders_tbl, event_id: str) -> list:
    items = []
    kwargs = {"FilterExpression": Attr("eventId").eq(event_id)}
    while True:
        resp = orders_tbl.scan(**kwargs)
        items.extend(resp.get("Items", []))
        if "LastEvaluatedKey" not in resp:
            return items
        kwargs["ExclusiveStartKey"] = resp["LastEvaluatedKey"]


def query_tickets(tickets_tbl, event_id: str) -> list:
    items = []
    kwargs = {"KeyConditionExpression": Key("eventId").eq(event_id)}
    while True:
        resp = tickets_tbl.query(**kwargs)
        items.extend(resp.get("Items", []))
        if "LastEvaluatedKey" not in resp:
            return items
        kwargs["ExclusiveStartKey"] = resp["LastEvaluatedKey"]


def reconcile(event_id: str) -> None:
    ddb = boto3.resource("dynamodb", region_name=REGION)
    sqs = boto3.client("sqs", region_name=REGION)

    ev = ddb.Table("ticketing-events").get_item(Key={"eventId": event_id}).get("Item")
    if not ev:
        raise SystemExit(f"Event not found: {event_id}")

    tickets = query_tickets(ddb.Table("ticketing-tickets"), event_id)
    orders = scan_orders(ddb.Table("ticketing-orders"), event_id)

    sold_tickets = [t for t in tickets if t.get("status") == "SOLD"]
    avail_tickets = [t for t in tickets if t.get("status") == "AVAILABLE"]
    status_counts = Counter(o.get("status", "UNKNOWN") for o in orders)
    confirmed_orders = [o for o in orders if o.get("status") == "CONFIRMED"]
    distinct_confirmed_tids = {o["ticketId"] for o in confirmed_orders}

    # Bidirectional orderId <-> ticketId mapping check
    ticket_map = {t["ticketId"]: t.get("orderId") for t in sold_tickets}
    order_map = {o["ticketId"]: o["orderId"] for o in confirmed_orders}
    mismatches = [
        tid for tid in set(ticket_map) | set(order_map)
        if ticket_map.get(tid) != order_map.get(tid)
    ]

    q_url = sqs.get_queue_url(QueueName="ticketing-purchase.fifo")["QueueUrl"]
    dlq_url = sqs.get_queue_url(QueueName="ticketing-purchase-dlq.fifo")["QueueUrl"]
    q_vis = sqs.get_queue_attributes(QueueUrl=q_url, AttributeNames=["ApproximateNumberOfMessages"])["Attributes"]["ApproximateNumberOfMessages"]
    dlq_vis = sqs.get_queue_attributes(QueueUrl=dlq_url, AttributeNames=["ApproximateNumberOfMessages"])["Attributes"]["ApproximateNumberOfMessages"]

    initial = int(ev["initial"])
    remaining = int(ev["remaining"])

    inv1 = len(sold_tickets) == len(confirmed_orders)
    inv2 = len(distinct_confirmed_tids) == len(confirmed_orders)
    inv3 = (initial == remaining + len(sold_tickets)) and (remaining >= 0)
    inv4 = len(mismatches) == 0

    print(f"=== Reconciliation Report | UTC: {datetime.now(timezone.utc).isoformat()} ===")
    print(f"EventId          : {event_id} (status={ev.get('status')})")
    print(f"Inventory        : initial={initial}, remaining={remaining}")
    print(f"Tickets          : total={len(tickets)}, SOLD={len(sold_tickets)}, AVAILABLE={len(avail_tickets)}")
    print(f"Orders by status : {dict(status_counts)} (total={len(orders)})")
    print(f"SQS / DLQ depth  : purchase.fifo={q_vis}, purchase-dlq.fifo={dlq_vis}")
    print(f"Invariant 1 (SOLD == CONFIRMED)              : {'PASS' if inv1 else 'FAIL'}")
    print(f"Invariant 2 (distinct ticketId == CONFIRMED) : {'PASS' if inv2 else 'FAIL'}")
    print(f"Invariant 3 (initial == remaining + SOLD)    : {'PASS' if inv3 else 'FAIL'}")
    print(f"Invariant 4 (Tickets.orderId == Orders)      : {'PASS' if inv4 else 'FAIL'} (mismatches={len(mismatches)})")

    if not all([inv1, inv2, inv3, inv4]):
        raise SystemExit("RECONCILIATION FAILED!")
    print("[PASS] ALL 4 INVARIANTS VERIFIED — ZERO OVERSELLING!")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--event-id", required=True)
    reconcile(p.parse_args().event_id)
