"""
Availability Lambda (Inside VPC Private Subnets: ticketing-private-a & ticketing-private-b).
SG: ticketing-lambda-sg -> connects to ElastiCache Redis OSS on TCP 6379 (SG: ticketing-cache-sg)
and reads DynamoDB Events via free VPC Gateway Endpoint ($0, no NAT Gateway).
Uses pure Python TCP socket (RESP protocol) so zero external Lambda Layer is required.
"""
import json
import os
import socket
from datetime import datetime, timezone
import boto3

REGION = os.environ.get("AWS_REGION", "us-east-1")
EVENTS_TABLE = os.environ.get("EVENTS_TABLE", "ticketing-events")
REDIS_HOST = os.environ.get("REDIS_HOST", "").strip()
REDIS_PORT = int(os.environ.get("REDIS_PORT", "6379"))
CACHE_TTL_SECONDS = int(os.environ.get("CACHE_TTL_SECONDS", "15"))

ddb = boto3.resource("dynamodb", region_name=REGION)
events_tbl = ddb.Table(EVENTS_TABLE)


def _resp_encode(*args: str) -> bytes:
    parts = [f"*{len(args)}\r\n".encode("utf-8")]
    for arg in args:
        raw = str(arg).encode("utf-8")
        parts.append(f"${len(raw)}\r\n".encode("utf-8"))
        parts.append(raw + b"\r\n")
    return b"".join(parts)


def _redis_cmd(*args: str, timeout: float = 1.5):
    if not REDIS_HOST:
        raise ConnectionError("REDIS_HOST not configured")
    with socket.create_connection((REDIS_HOST, REDIS_PORT), timeout=timeout) as sock:
        sock.sendall(_resp_encode(*args))
        reader = sock.makefile("rb")
        first = reader.readline()
        if not first:
            raise ConnectionError("Empty response from Redis")
        prefix = first[:1]
        if prefix == b"+":
            return first[1:].decode("utf-8").strip()
        if prefix == b"-":
            raise RuntimeError(f"Redis error: {first[1:].decode('utf-8').strip()}")
        if prefix == b"$":
            length = int(first[1:].decode("utf-8").strip())
            if length == -1:
                return None
            data = reader.read(length + 2)
            return data[:-2].decode("utf-8")
        return first.decode("utf-8").strip()


def _response(status_code: int, body: dict) -> dict:
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def lambda_handler(event, context):
    path_params = event.get("pathParameters") or {}
    event_id = path_params.get("eventId") or event.get("eventId") or "show-01"
    cache_key = f"remaining:{event_id}"

    # 1. Try Cache Hit from ElastiCache Redis
    redis_error = None
    if REDIS_HOST:
        try:
            cached = _redis_cmd("GET", cache_key)
            if cached:
                payload = json.loads(cached)
                payload["source"] = "cache_hit"
                print(f"[CACHE HIT] key={cache_key} remaining={payload.get('remaining')}")
                return _response(200, payload)
        except Exception as exc:
            redis_error = str(exc)
            print(f"[CACHE FALLBACK] Redis unavailable ({redis_error}), reading DynamoDB via Gateway Endpoint.")

    # 2. Cache Miss or Fallback -> read DynamoDB via VPC Gateway Endpoint ($0)
    item = events_tbl.get_item(Key={"eventId": event_id}).get("Item")
    if not item:
        return _response(404, {"error": "EVENT_NOT_FOUND", "eventId": event_id})

    now_iso = datetime.now(timezone.utc).isoformat()
    result = {
        "eventId": event_id,
        "initial": int(item.get("initial", 0)),
        "remaining": int(item.get("remaining", 0)),
        "status": item.get("status", "OPEN"),
        "asOf": now_iso,
        "ttlSeconds": CACHE_TTL_SECONDS,
        "source": "dynamodb_fallback" if redis_error else "dynamodb_miss",
    }

    # 3. Populate Redis cache with short TTL when Redis is reachable
    if REDIS_HOST and not redis_error:
        try:
            _redis_cmd("SETEX", cache_key, str(CACHE_TTL_SECONDS), json.dumps(result))
            print(f"[CACHE SET] key={cache_key} ttl={CACHE_TTL_SECONDS}s remaining={result['remaining']}")
        except Exception as exc:
            print(f"[CACHE SET WARN] Could not write cache: {exc}")

    return _response(200, result)
