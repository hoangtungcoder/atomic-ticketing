"""
Ticket Worker Lambda (Outside VPC — no NAT Gateway needed).
Week 3 update: supports controlled TC04 (`simulateTransientError`: fails attempt 1,
recovers on SQS retry attempt 2) and TC05 (`simulateError`: fails persistently until DLQ).
"""
import json
import os
from datetime import datetime, timezone
import boto3
from botocore.exceptions import ClientError

REGION = os.environ.get("AWS_REGION", "us-east-1")
EVENTS_TABLE = os.environ.get("EVENTS_TABLE", "ticketing-events")
TICKETS_TABLE = os.environ.get("TICKETS_TABLE", "ticketing-tickets")
ORDERS_TABLE = os.environ.get("ORDERS_TABLE", "ticketing-orders")
SNS_TOPIC_ARN = os.environ.get("SNS_TOPIC_ARN", "")

ddb_client = boto3.client("dynamodb", region_name=REGION)
ddb_res = boto3.resource("dynamodb", region_name=REGION)
sns_client = boto3.client("sns", region_name=REGION)

orders_tbl = ddb_res.Table(ORDERS_TABLE)
tickets_tbl = ddb_res.Table(TICKETS_TABLE)
events_tbl = ddb_res.Table(EVENTS_TABLE)

FINAL_STATUSES = {"CONFIRMED", "TICKET_TAKEN", "SOLD_OUT"}


def _now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _publish_confirmation(order_id: str, event_id: str, ticket_id: str, buyer_id: str) -> None:
    if not SNS_TOPIC_ARN:
        return
    try:
        orders_tbl.update_item(
            Key={"orderId": order_id},
            UpdateExpression="SET notificationStatus = :sending, updatedAt = :ts",
            ConditionExpression="attribute_not_exists(notificationStatus) OR notificationStatus = :pending",
            ExpressionAttributeValues={
                ":sending": "SENDING",
                ":pending": "PENDING",
                ":ts": _now_iso(),
            },
        )
    except ClientError as exc:
        if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
            print(f"[SNS] Already notified orderId={order_id}, skipping duplicate publish.")
            return
        raise

    subject = f"[HighLoadTicketing] Order Confirmed: {order_id}"
    message = (
        f"Your ticket purchase is CONFIRMED.\n"
        f"Order ID : {order_id}\n"
        f"Event ID : {event_id}\n"
        f"Ticket ID: {ticket_id}\n"
        f"Buyer ID : {buyer_id}\n"
        f"Time UTC : {_now_iso()}\n"
    )
    try:
        resp = sns_client.publish(TopicArn=SNS_TOPIC_ARN, Subject=subject[:100], Message=message)
        print(f"[SNS] Published orderId={order_id} messageId={resp.get('MessageId')}")
        orders_tbl.update_item(
            Key={"orderId": order_id},
            UpdateExpression="SET notificationStatus = :sent, updatedAt = :ts",
            ExpressionAttributeValues={":sent": "SENT", ":ts": _now_iso()},
        )
    except Exception as exc:
        print(f"[SNS] Non-fatal publish error for orderId={order_id}: {exc}")
        orders_tbl.update_item(
            Key={"orderId": order_id},
            UpdateExpression="SET notificationStatus = :failed, updatedAt = :ts",
            ExpressionAttributeValues={":failed": "FAILED", ":ts": _now_iso()},
        )


def _mark_rejected(order_id: str, new_status: str) -> None:
    try:
        orders_tbl.update_item(
            Key={"orderId": order_id},
            UpdateExpression="SET #s = :new_status, updatedAt = :ts",
            ConditionExpression="#s = :pending",
            ExpressionAttributeNames={"#s": "status"},
            ExpressionAttributeValues={
                ":new_status": new_status,
                ":pending": "PENDING",
                ":ts": _now_iso(),
            },
        )
        print(f"[ORDER] Marked orderId={order_id} as {new_status}")
    except ClientError as exc:
        if exc.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise


def process_order(payload: dict, receive_count: int = 1) -> dict:
    order_id = payload["orderId"]
    event_id = payload["eventId"]
    ticket_id = payload["ticketId"]
    buyer_id = payload.get("buyerId", "unknown")

    # Controlled TC05 hook: always fail until SQS FIFO redrives to DLQ (maxReceiveCount=3)
    if payload.get("simulateError") is True:
        raise RuntimeError(
            f"[TC05] Simulated persistent failure orderId={order_id} receiveCount={receive_count}"
        )

    # Controlled TC04 hook: fail once on attempt 1, recover cleanly on SQS retry attempt >= 2
    if payload.get("simulateTransientError") is True and receive_count == 1:
        raise RuntimeError(
            f"[TC04] Simulated transient failure on attempt 1 orderId={order_id} (expect SQS retry)"
        )

    existing = orders_tbl.get_item(Key={"orderId": order_id}).get("Item")
    if not existing:
        print(f"[WARN] Order not found: {order_id}")
        return {"orderId": order_id, "result": "NOT_FOUND"}

    if existing.get("status") in FINAL_STATUSES:
        print(f"[IDEMPOTENT] Order {order_id} already finalized: {existing.get('status')}")
        if existing.get("status") == "CONFIRMED" and existing.get("notificationStatus") != "SENT":
            _publish_confirmation(order_id, event_id, ticket_id, buyer_id)
        return {"orderId": order_id, "result": existing.get("status")}

    now = _now_iso()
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
                        "ExpressionAttributeValues": {
                            ":sold": {"S": "SOLD"},
                            ":avail": {"S": "AVAILABLE"},
                            ":oid": {"S": order_id},
                            ":ts": {"S": now},
                        },
                    }
                },
                {
                    "Update": {
                        "TableName": EVENTS_TABLE,
                        "Key": {"eventId": {"S": event_id}},
                        "UpdateExpression": "SET remaining = remaining - :one, updatedAt = :ts",
                        "ConditionExpression": "remaining >= :one",
                        "ExpressionAttributeValues": {
                            ":one": {"N": "1"},
                            ":ts": {"S": now},
                        },
                    }
                },
                {
                    "Update": {
                        "TableName": ORDERS_TABLE,
                        "Key": {"orderId": {"S": order_id}},
                        "UpdateExpression": "SET #s = :confirmed, updatedAt = :ts, lastReceiveCount = :rc",
                        "ConditionExpression": "#s = :pending",
                        "ExpressionAttributeNames": {"#s": "status"},
                        "ExpressionAttributeValues": {
                            ":confirmed": {"S": "CONFIRMED"},
                            ":pending": {"S": "PENDING"},
                            ":ts": {"S": now},
                            ":rc": {"N": str(receive_count)},
                        },
                    }
                },
            ]
        )
        print(f"[CONFIRMED] orderId={order_id} eventId={event_id} ticketId={ticket_id} receiveCount={receive_count}")
        if not payload.get("skipSns"):
            _publish_confirmation(order_id, event_id, ticket_id, buyer_id)
        return {"orderId": order_id, "result": "CONFIRMED", "receiveCount": receive_count}

    except ClientError as exc:
        if exc.response["Error"]["Code"] != "TransactionCanceledException":
            raise

        cur_order = orders_tbl.get_item(Key={"orderId": order_id}).get("Item") or {}
        if cur_order.get("status") == "CONFIRMED":
            return {"orderId": order_id, "result": "CONFIRMED"}

        cur_ticket = tickets_tbl.get_item(Key={"eventId": event_id, "ticketId": ticket_id}).get("Item") or {}
        cur_event = events_tbl.get_item(Key={"eventId": event_id}).get("Item") or {}

        if cur_ticket.get("status") == "SOLD" and cur_ticket.get("orderId") != order_id:
            _mark_rejected(order_id, "TICKET_TAKEN")
            return {"orderId": order_id, "result": "TICKET_TAKEN"}

        if int(cur_event.get("remaining", 0)) <= 0:
            _mark_rejected(order_id, "SOLD_OUT")
            return {"orderId": order_id, "result": "SOLD_OUT"}

        raise


def lambda_handler(event, context):
    """Supports both SQS FIFO event source mapping and direct test invoke."""
    if "Records" not in event:
        return process_order(event)

    failures = []
    for idx, record in enumerate(event["Records"]):
        try:
            body = json.loads(record["body"])
            receive_count = int(record.get("attributes", {}).get("ApproximateReceiveCount", "1"))
            process_order(body, receive_count=receive_count)
        except Exception as exc:
            print(f"[ERROR] Failed record messageId={record['messageId']}: {exc}")
            for rem in event["Records"][idx:]:
                failures.append({"itemIdentifier": rem["messageId"]})
            break

    return {"batchItemFailures": failures}
