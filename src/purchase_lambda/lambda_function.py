import base64
import hashlib
import json
import logging
import os
import re
from datetime import datetime, timezone

import boto3
from botocore.exceptions import BotoCoreError, ClientError


logger = logging.getLogger(__name__)
orders = boto3.resource("dynamodb").Table(os.getenv("ORDERS_TABLE", "ticketing-orders"))
sqs = boto3.client("sqs")
queue_url = os.getenv("PURCHASE_QUEUE_URL")
purchase_fields = ("eventId", "ticketId", "buyerId")


def response(status_code, body):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def digest(value):
    canonical = json.dumps(value, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def parse_purchase(event):
    headers = event.get("headers") or {}
    key = next((value for name, value in headers.items() if name.lower() == "idempotency-key"), None)
    if not isinstance(key, str) or not key.strip():
        raise ValueError("Idempotency-Key header is required.")

    raw_body = event.get("body")
    if not isinstance(raw_body, str):
        raise ValueError("A JSON object is required in the request body.")
    try:
        if event.get("isBase64Encoded"):
            raw_body = base64.b64decode(raw_body, validate=True)
        body = json.loads(raw_body)
    except ValueError as exc:
        raise ValueError("A valid JSON object is required in the request body.") from exc
    if not isinstance(body, dict):
        raise ValueError("A JSON object is required in the request body.")

    purchase = {}
    for field in purchase_fields:
        value = body.get(field)
        if not isinstance(value, str) or not value.strip():
            raise ValueError(f"{field} must be a non-empty string.")
        purchase[field] = value.strip()

    # The event ID becomes the FIFO message group ID.
    if not re.fullmatch(r"[!-~]{1,128}", purchase["eventId"]):
        raise ValueError("eventId must contain at most 128 printable ASCII characters without spaces.")

    return key.strip(), purchase


def lambda_handler(event, context):
    try:
        key, purchase = parse_purchase(event)
    except ValueError as exc:
        return response(400, {"error": "INVALID_REQUEST", "message": str(exc)})

    if not queue_url:
        logger.error("PURCHASE_QUEUE_URL is not configured")
        return response(503, {"error": "PURCHASE_UNAVAILABLE"})

    order_id = "ord-" + digest([purchase["buyerId"], key])
    request_hash = digest(purchase)
    now = datetime.now(timezone.utc).isoformat()
    order = {
        **purchase,
        "orderId": order_id,
        "requestHash": request_hash,
        "status": "PENDING",
        "notificationStatus": "PENDING",
        "createdAt": now,
        "updatedAt": now,
    }

    try:
        try:
            orders.put_item(Item=order, ConditionExpression="attribute_not_exists(orderId)")
        except ClientError as exc:
            if exc.response["Error"]["Code"] != "ConditionalCheckFailedException":
                raise
            existing = orders.get_item(Key={"orderId": order_id}, ConsistentRead=True).get("Item")
            if not existing:
                return response(503, {"error": "PURCHASE_UNAVAILABLE"})
            if existing.get("requestHash") != request_hash:
                return response(409, {"error": "IDEMPOTENCY_KEY_REUSED"})
            if existing["status"] != "PENDING":
                return response(200, {"orderId": order_id, "status": existing["status"]})
    except (BotoCoreError, ClientError):
        logger.exception("Could not write or read purchase order %s", order_id)
        return response(503, {"error": "PURCHASE_UNAVAILABLE"})

    try:
        sqs.send_message(
            QueueUrl=queue_url,
            MessageBody=json.dumps({**purchase, "orderId": order_id}),
            MessageGroupId=purchase["eventId"],
            MessageDeduplicationId=order_id,
        )
    except (BotoCoreError, ClientError):
        logger.exception("Could not enqueue purchase order %s", order_id)
        return response(503, {"error": "QUEUE_UNAVAILABLE", "orderId": order_id})

    return response(202, {"orderId": order_id, "status": "PENDING"})
