import json
import logging
import os

import boto3
from botocore.exceptions import BotoCoreError, ClientError


logger = logging.getLogger(__name__)
orders = boto3.resource("dynamodb").Table(os.getenv("ORDERS_TABLE", "ticketing-orders"))
public_fields = ("orderId", "eventId", "ticketId", "status", "createdAt", "updatedAt", "notificationStatus")


def response(status_code, body):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def lambda_handler(event, context):
    path = event.get("pathParameters") or {}
    order_id = path.get("orderId")
    if not isinstance(order_id, str) or not order_id.strip():
        return response(400, {"error": "ORDER_ID_REQUIRED"})

    try:
        order = orders.get_item(Key={"orderId": order_id}, ConsistentRead=True).get("Item")
    except (BotoCoreError, ClientError):
        logger.exception("Could not read purchase order")
        return response(503, {"error": "ORDER_QUERY_UNAVAILABLE"})

    if not order:
        return response(404, {"error": "ORDER_NOT_FOUND"})

    return response(200, {field: order[field] for field in public_fields if field in order})
