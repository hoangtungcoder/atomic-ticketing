#!/usr/bin/env python3
"""Read-only reconciliation for the dedicated TC09 Learner Lab event."""

import argparse
import json
import os
import re
from collections import Counter
from datetime import datetime, timezone
from decimal import Decimal
from pathlib import Path

ACCOUNT = os.environ.get("TC09_ACCOUNT_ID", "")
REGION = "us-east-1"
EXPECTED_TICKETS = {f"T-{n:03d}" for n in range(1, 101)}
FINAL_STATUSES = {"CONFIRMED", "TICKET_TAKEN", "SOLD_OUT"}


def collect(operation, **kwargs):
    items = []
    while True:
        page = operation(**kwargs)
        items.extend(page["Items"])
        key = page.get("LastEvaluatedKey")
        if not key:
            return items
        kwargs["ExclusiveStartKey"] = key


def is_inventory_number(value):
    return isinstance(value, (int, Decimal)) and value >= 0 and int(value) == value


def inspect_snapshot(event_id, event, tickets, orders):
    problems = []
    initial = event.get("initial")
    remaining = event.get("remaining")
    ticket_ids = {row.get("ticketId") for row in tickets}
    by_ticket = {row.get("ticketId"): row for row in tickets}
    by_order = {row.get("orderId"): row for row in orders}
    sold = [row for row in tickets if row.get("status") == "SOLD"]
    confirmed = [row for row in orders if row.get("status") == "CONFIRMED"]
    duplicate_sales = sorted(ticket for ticket, n in Counter(
        str(row.get("ticketId")) for row in confirmed
    ).items() if n > 1)

    if len(tickets) != len(EXPECTED_TICKETS) or ticket_ids != EXPECTED_TICKETS:
        problems.append("Tickets do not match the 100 expected IDs.")
    if any(row.get("status") not in {"AVAILABLE", "SOLD"} for row in tickets):
        problems.append("Tickets contain an invalid status.")
    if any(row.get("status") == "AVAILABLE" and row.get("orderId") for row in tickets):
        problems.append("At least one AVAILABLE ticket references an order.")
    if len(by_order) != len(orders) or None in by_order:
        problems.append("Orders contain missing or duplicate keys.")
    if any(row.get("ticketId") not in ticket_ids for row in orders):
        problems.append("At least one order references an unknown ticket.")
    if len(sold) != len(confirmed):
        problems.append("SOLD ticket count differs from CONFIRMED order count.")
    if duplicate_sales:
        problems.append("Multiple CONFIRMED orders reference the same ticket.")
    if len(confirmed) > len(EXPECTED_TICKETS):
        problems.append("More orders were confirmed than tickets were seeded.")
    if not (is_inventory_number(initial) and is_inventory_number(remaining)
            and initial == len(EXPECTED_TICKETS) and initial == remaining + len(sold)):
        problems.append("Event inventory failed initial = remaining + SOLD or remaining >= 0.")

    for ticket in sold:
        order = by_order.get(ticket.get("orderId"), {})
        if (order.get("status"), order.get("eventId"), order.get("ticketId")) != (
            "CONFIRMED", event_id, ticket["ticketId"]
        ):
            problems.append(f"SOLD ticket has no matching CONFIRMED order: {ticket['ticketId']}")
    for order in confirmed:
        ticket = by_ticket.get(order.get("ticketId"), {})
        if (ticket.get("status"), ticket.get("orderId")) != ("SOLD", order["orderId"]):
            problems.append(f"CONFIRMED order has no matching SOLD ticket: {order['orderId']}")

    return {
        "initial": initial,
        "remaining": remaining,
        "sold": len(sold),
        "confirmed": len(confirmed),
        "orderStatuses": dict(Counter(str(row.get("status")) for row in orders)),
        "duplicateConfirmedTicketIds": duplicate_sales,
        "problems": problems,
    }


def compare_load(load, orders):
    expected = {row["buyerId"]: row for row in load["results"]}
    by_buyer = {}
    unexpected_orders = []
    for order in orders:
        observed = expected.get(order.get("buyerId"))
        if not observed or observed["ticketId"] != order.get("ticketId"):
            unexpected_orders.append(order["orderId"])
        else:
            by_buyer.setdefault(order["buyerId"], []).append(order)

    accepted = [row for row in load["results"] if row.get("status") == 202]
    invalid_responses = [row["buyerId"] for row in accepted
                         if not row.get("orderId") or row.get("orderStatus") != "PENDING"]
    mismatches = [
        row["orderId"] for row in accepted if row.get("orderId")
        and not any(order["orderId"] == row["orderId"]
                    for order in by_buyer.get(row["buyerId"], []))
    ]
    return {
        "http202": len(accepted),
        "invalidAcceptedResponses": invalid_responses,
        "unmatchedAcceptedOrderIds": mismatches,
        "unexpectedOrderIds": unexpected_orders,
        "buyersWithMultipleOrders": sorted(buyer for buyer, rows in by_buyer.items() if len(rows) > 1),
        "ordersWithoutHttp202": sorted(row["orderId"] for row in orders
                                      if expected.get(row.get("buyerId"), {}).get("status") != 202),
        "unsettledOrderIds": sorted(row["orderId"] for row in orders if row.get("status") not in FINAL_STATUSES),
    }


def encode_decimal(value):
    if isinstance(value, Decimal):
        return int(value) if value == int(value) else str(value)
    raise TypeError(f"Unsupported value: {type(value).__name__}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--event-id", required=True)
    parser.add_argument("--out", required=True, type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--preflight", action="store_true")
    mode.add_argument("--load-log", type=Path)
    args = parser.parse_args()
    if not re.fullmatch(r"[0-9]{12}", ACCOUNT):
        parser.error("Set TC09_ACCOUNT_ID to the 12-digit SV2 Learner Lab account ID.")
    if not re.fullmatch(r"show-tc09(?:-[a-z0-9-]{1,48})?", args.event_id):
        parser.error("Use the dedicated TC09 event ID.")
    if args.out.exists():
        parser.error("Output exists. Supply a new path.")

    load = None
    if args.load_log:
        load = json.loads(args.load_log.read_text(encoding="utf-8"))
        rows = load.get("results", [])
        load_profile = load.get("loadProfile", "burst")
        ticket_counts = Counter(row.get("ticketId") for row in rows)
        complete = (
            load.get("mode") == "executed"
            and len(rows) == 500
            and ticket_counts == dict.fromkeys(EXPECTED_TICKETS, 5)
        )
        stopped_paced = (
            load_profile == "paced"
            and load.get("mode") == "partial"
            and 0 < len(rows) < 500
            and load.get("attemptsSent") == len(rows)
            and load.get("stopReason")
            and ticket_counts.keys() <= EXPECTED_TICKETS
            and max(ticket_counts.values()) <= 5
        )
        if (load_profile not in {"burst", "paced"} or not (complete or stopped_paced)
                or load.get("eventId") != args.event_id
                or len({row.get("buyerId") for row in rows}) != len(rows)
                or any(row.get("eventId") != args.event_id or not row.get("buyerId") for row in rows)):
            parser.error("Expected a complete load log or a stopped paced run for this exact TC09 event.")

    import boto3
    from boto3.dynamodb.conditions import Attr, Key

    session = boto3.Session(region_name=REGION)
    if session.client("sts").get_caller_identity()["Account"] != ACCOUNT:
        parser.error("The current AWS account does not match the Learner Lab handoff.")
    tables = session.resource("dynamodb")
    event = tables.Table("ticketing-events").get_item(
        Key={"eventId": args.event_id}, ConsistentRead=True
    ).get("Item")
    if not event:
        parser.error("No matching Events item. Confirm the fixture with SV1.")
    tickets = collect(tables.Table("ticketing-tickets").query,
                      KeyConditionExpression=Key("eventId").eq(args.event_id), ConsistentRead=True)
    # Orders is keyed by orderId. Include the full event to catch orders created on failed HTTP calls.
    orders = collect(tables.Table("ticketing-orders").scan,
                     FilterExpression=Attr("eventId").eq(args.event_id), ConsistentRead=True)
    summary = inspect_snapshot(args.event_id, event, tickets, orders)
    if load:
        comparison = compare_load(load, orders)
        match = not any(comparison[key] for key in (
            "invalidAcceptedResponses", "unmatchedAcceptedOrderIds", "unexpectedOrderIds",
            "buyersWithMultipleOrders", "ordersWithoutHttp202", "unsettledOrderIds",
        ))
        expected_outcome = summary["orderStatuses"] == {"CONFIRMED": 100, "TICKET_TAKEN": 400}
        summary["loadComparison"] = comparison
        summary["loadProfile"] = load_profile
        summary["attemptsSent"] = len(rows)
        summary["allRequestsReconciled"] = (
            complete and not summary["problems"] and match
            and comparison["http202"] == 500 and expected_outcome
        )
        summary["fullTc09Pass"] = load_profile == "burst" and summary["allRequestsReconciled"]
        passed = summary["allRequestsReconciled"]
    else:
        summary["freshFixture"] = (not summary["problems"] and not orders and not summary["sold"]
                                   and summary["remaining"] == 100 and event.get("status") == "OPEN")
        passed = summary["freshFixture"]
    scope = {
        "accountId": ACCOUNT, "region": REGION, "eventId": args.event_id,
        "capturedAt": datetime.now(timezone.utc).isoformat(),
        "runId": load.get("runId") if load else None, "mode": "after" if load else "preflight",
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("x", encoding="utf-8") as output:
        json.dump({**scope, "summary": summary, "event": event, "tickets": tickets, "orders": orders},
                  output, indent=2, default=encode_decimal)
    print(json.dumps({**scope, **summary}, indent=2, default=encode_decimal))
    return 0 if passed else 2


if __name__ == "__main__":
    raise SystemExit(main())
