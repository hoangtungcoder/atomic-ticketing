#!/usr/bin/env bash
set -euo pipefail
export AWS_PAGER=""

usage() {
  cat <<'EOF'
Usage:
  bash infra/week-2/week2_reset_seed_postman_cloudshell.sh          # dry run
  bash infra/week-2/week2_reset_seed_postman_cloudshell.sh --apply  # cleanup + seed

Scope: DynamoDB rows whose eventId starts with show-sv2-. The script never
purges SQS/DLQ, changes Lambda/API Gateway/SNS/Redis, or touches other events.
It refuses to delete while a matching order is PENDING.
EOF
}

case "${1:-}" in
  "") apply=false ;;
  --apply) apply=true ;;
  --help|-h) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
[[ "$#" -le 1 ]] || { usage >&2; exit 2; }

region=us-east-1
expected_account=764619658840
prefix=show-sv2-

command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }
# Pass Python source as an argument so stdin stays available for confirmation.
python3 -c "$(cat <<'PY'
import sys
from datetime import datetime, timezone
from uuid import uuid4

import boto3
from boto3.dynamodb.conditions import Attr
from boto3.dynamodb.types import TypeSerializer

region, expected_account, prefix, apply_text = sys.argv[1:]
apply = apply_text.lower() == "true"
session = boto3.Session(region_name=region)
aws = session.client("sts")
actual_account = aws.get_caller_identity()["Account"]
if actual_account != expected_account:
    raise SystemExit(f"Refusing: account {actual_account}; expected {expected_account}.")

ddb = session.resource("dynamodb")
client = session.client("dynamodb")
names = {
    "events": "ticketing-events",
    "tickets": "ticketing-tickets",
    "orders": "ticketing-orders",
}
tables = {key: ddb.Table(name) for key, name in names.items()}
expected_keys = {
    "events": [("eventId", "HASH")],
    "tickets": [("eventId", "HASH"), ("ticketId", "RANGE")],
    "orders": [("orderId", "HASH")],
}
for key, table in tables.items():
    info = client.describe_table(TableName=table.name)["Table"]
    actual = [(entry["AttributeName"], entry["KeyType"])
              for entry in info["KeySchema"]]
    if actual != expected_keys[key]:
        raise SystemExit(f"Refusing: unexpected key schema for {table.name}: {actual}")

def scan_prefix(table, field):
    found = []
    args = {"FilterExpression": Attr(field).begins_with(prefix)}
    while True:
        page = table.scan(**args)
        found.extend(page["Items"])
        if "LastEvaluatedKey" not in page:
            return found
        args["ExclusiveStartKey"] = page["LastEvaluatedKey"]

old_events = scan_prefix(tables["events"], "eventId")
old_tickets = scan_prefix(tables["tickets"], "eventId")
old_orders = scan_prefix(tables["orders"], "eventId")
pending = [item for item in old_orders if item.get("status") == "PENDING"]
if pending:
    ids = ", ".join(item.get("orderId", "<missing orderId>") for item in pending[:10])
    raise SystemExit("Refusing cleanup while matching orders are PENDING; "
                     "let the worker drain and retry. Pending orderIds: " + ids)

suffix = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S") + "-" + uuid4().hex[:6]
fixtures = {
    "eventId": {
        "main": f"{prefix}main-{suffix}",
        "race": f"{prefix}race-{suffix}",
        "soldout": f"{prefix}soldout-{suffix}",
        "cache": f"{prefix}cache-{suffix}",
    },
    "tickets": {
        "main": ["T-001", "T-002"],
        "race": ["RACE-001"],
        "soldout": ["SOLD-001"],
        "cache": ["CACHE-001"],
    },
}

api = session.client("apigatewayv2")
apis = api.get_apis().get("Items", [])
matches = [item for item in apis if item.get("Name") == "ticketing-sv2-week2"
           and item.get("ProtocolType") == "HTTP"]
if len(matches) != 1:
    raise SystemExit("Refusing: expected exactly one ticketing-sv2-week2 HTTP API.")
api_id = matches[0]["ApiId"]
endpoint = matches[0]["ApiEndpoint"]
try:
    stage = api.get_stage(ApiId=api_id, StageName="week2")
except api.exceptions.NotFoundException:
    raise SystemExit("Refusing: API stage week2 does not exist.")
route_keys = {item["RouteKey"]: item.get("AuthorizationType", "NONE")
              for item in api.get_routes(ApiId=api_id).get("Items", [])}
required_routes = {"GET /events/{eventId}/availability", "POST /purchases",
                   "GET /purchases/{orderId}"}
missing_routes = sorted(required_routes - route_keys.keys())
if missing_routes:
    raise SystemExit("Refusing: required API routes are missing: " + ", ".join(missing_routes))

lambda_client = session.client("lambda")
availability_cfg = lambda_client.get_function_configuration(
    FunctionName="ticketing-availability")
worker_cfg = lambda_client.get_function_configuration(
    FunctionName="ticketing-ticket-worker")
availability_env_keys = set((availability_cfg.get("Environment", {}).get("Variables") or {}).keys())
worker_env_keys = set((worker_cfg.get("Environment", {}).get("Variables") or {}).keys())
cache_env_keys = sorted(k for k in availability_env_keys if "REDIS" in k.upper() or "CACHE" in k.upper())
sns_env_keys = sorted(k for k in worker_env_keys if "SNS" in k.upper())

print(f"Account: {actual_account} | Region: {region}")
print(f"API: {endpoint}/week2 | route auth: {route_keys}")
print(f"Matching old rows: events={len(old_events)}, tickets={len(old_tickets)}, "
      f"orders={len(old_orders)} (all with eventId prefix {prefix!r})")
print("Proposed fixtures:")
for kind, event_id in fixtures["eventId"].items():
    print(f"  {kind}: {event_id} tickets={','.join(fixtures['tickets'][kind])}")
if not apply:
    print("API stage week2 and all three required routes were found.")
    print(f"Availability Lambda cache-related env keys: {cache_env_keys or 'none found'}")
    print(f"Worker SNS-related env keys: {sns_env_keys or 'none found'}")
    print("DRY RUN: no AWS data changed. Re-run with --apply to proceed.")
    raise SystemExit(0)

try:
    confirmation = input(f"Type DELETE {prefix} to remove only those matching DynamoDB rows: ")
except EOFError:
    raise SystemExit("No confirmation received; no AWS data changed.")
if confirmation != f"DELETE {prefix}":
    raise SystemExit("Confirmation did not match; no AWS data changed.")

for item in old_orders:
    tables["orders"].delete_item(Key={"orderId": item["orderId"]})
for item in old_tickets:
    tables["tickets"].delete_item(Key={"eventId": item["eventId"],
                                       "ticketId": item["ticketId"]})
for item in old_events:
    tables["events"].delete_item(Key={"eventId": item["eventId"]})

now = datetime.now(timezone.utc).isoformat()
specs = [
    ("main", 2, 2, "OPEN"),
    ("race", 1, 1, "OPEN"),
    # Keep event OPEN with no inventory so the worker returns SOLD_OUT for a
    # still-AVAILABLE test ticket, as expected by collection folder 03.
    ("soldout", 1, 0, "OPEN"),
    ("cache", 2, 2, "OPEN"),
]
serializer = TypeSerializer()
tx = []
for kind, initial, remaining, status in specs:
    event_id = fixtures["eventId"][kind]
    event = {"eventId": event_id, "initial": initial, "remaining": remaining,
             "status": status, "updatedAt": now}
    tx.append({"Put": {"TableName": names["events"],
                        "Item": {k: serializer.serialize(v) for k, v in event.items()},
                        "ConditionExpression": "attribute_not_exists(#pk)",
                        "ExpressionAttributeNames": {"#pk": "eventId"}}})
    for ticket_id in fixtures["tickets"][kind]:
        ticket = {"eventId": event_id, "ticketId": ticket_id,
                  "status": "AVAILABLE", "updatedAt": now}
        tx.append({"Put": {"TableName": names["tickets"],
                            "Item": {k: serializer.serialize(v) for k, v in ticket.items()},
                            "ConditionExpression": "attribute_not_exists(#pk)",
                            "ExpressionAttributeNames": {"#pk": "eventId"}}})

client.transact_write_items(TransactItems=tx, ClientRequestToken=uuid4().hex)

print("\nPostman environment values:")
print(f"baseUrl={endpoint}/week2")
print(f"eventId={fixtures['eventId']['main']}")
print("ticketId=T-001")
print(f"raceEventId={fixtures['eventId']['race']}")
print("raceTicketId=RACE-001")
print(f"soldOutEventId={fixtures['eventId']['soldout']}")
print("soldOutTicketId=SOLD-001")
print(f"cacheEventId={fixtures['eventId']['cache']}")
print("cacheMode=redis")
print("snsOrderId=(after folder 01, copy its real orderId here)")
print(f"Stage autoDeploy={stage.get('AutoDeploy')}; route auth={route_keys}")
print(f"Availability Lambda cache-related env keys: {cache_env_keys or 'none found'}")
print(f"Worker SNS-related env keys: {sns_env_keys or 'none found'}")

print("\nSeeded 4 fresh fixtures. No SQS queue was purged and no SNS email was sent.")
print("Folder 04 requires Redis reachable from ticketing-availability and an uncached event ID.")
print("Folder 05 requires a real order from folder 01 to reach CONFIRMED/SENT; "
      "the script does not forge an Orders row or mark SNS as sent.")
PY
)" "$region" "$expected_account" "$prefix" "$apply"
