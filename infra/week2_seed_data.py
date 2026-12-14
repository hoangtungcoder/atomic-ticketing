#!/usr/bin/env python3
"""Seed sample event (show-01) and 100 tickets (T-001..T-100) into DynamoDB."""
import argparse
import boto3
from datetime import datetime, timezone

REGION = "us-east-1"
EVENTS_TABLE = "ticketing-events"
TICKETS_TABLE = "ticketing-tickets"


def seed(event_id: str, total_tickets: int) -> None:
    ddb = boto3.resource("dynamodb", region_name=REGION)
    events_tbl = ddb.Table(EVENTS_TABLE)
    tickets_tbl = ddb.Table(TICKETS_TABLE)

    now = datetime.now(timezone.utc).isoformat()
    events_tbl.put_item(
        Item={
            "eventId": event_id,
            "name": f"High-Load Concert {event_id}",
            "initial": total_tickets,
            "remaining": total_tickets,
            "status": "OPEN",
            "updatedAt": now,
        }
    )

    with tickets_tbl.batch_writer() as batch:
        for i in range(1, total_tickets + 1):
            batch.put_item(
                Item={
                    "eventId": event_id,
                    "ticketId": f"T-{i:03d}",
                    "status": "AVAILABLE",
                    "orderId": "",
                    "updatedAt": now,
                }
            )

    print(f"[SEED OK] eventId={event_id}, initial={total_tickets}, remaining={total_tickets}, utc={now}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--event-id", default="show-01")
    parser.add_argument("--count", type=int, default=100)
    args = parser.parse_args()
    seed(args.event_id, args.count)
