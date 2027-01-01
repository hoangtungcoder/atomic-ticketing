#!/usr/bin/env bash
# Week 4 - Safe TC09 Window Controller (Dynamic Account ID & API ID, Hard Concurrency Guardrail <= 10)
# Usage:
#   bash infra/week-4/week4_tc09_window.sh --open  [event-id] [--stage week4] [--burst 100] [--rate 50]
#   bash infra/week-4/week4_tc09_window.sh --close <event-id> [--stage week4]

set -euo pipefail
export AWS_PAGER=""

MODE=""
EVENT_ID=""
REGION="us-east-1"
STAGE_NAME="week4"
API_NAME="ticketing-sv2-week2"
BURST=100
RATE=50

while [[ $# -gt 0 ]]; do
  case "$1" in
    --open)  MODE="open"; shift; if [[ $# -gt 0 && "$1" != --* ]]; then EVENT_ID="$1"; shift; fi ;;
    --close) MODE="close"; shift; if [[ $# -gt 0 && "$1" != --* ]]; then EVENT_ID="$1"; shift; fi ;;
    --region) REGION="$2"; shift 2 ;;
    --stage)  STAGE_NAME="$2"; shift 2 ;;
    --burst)  BURST="$2"; shift 2 ;;
    --rate)   RATE="$2"; shift 2 ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

[[ "$MODE" == "open" || "$MODE" == "close" ]] || { echo "Usage: $0 --open [event-id] | --close <event-id>" >&2; exit 2; }

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
API_ID="$(aws apigatewayv2 get-apis --region "$REGION" \
  --query "Items[?Name=='$API_NAME' && ProtocolType=='HTTP'].ApiId | [0]" --output text)"
[[ -n "$API_ID" && "$API_ID" != "None" ]] || { echo "ERROR: HTTP API '$API_NAME' not found in $ACCOUNT_ID/$REGION." >&2; exit 1; }
ENDPOINT="$(aws apigatewayv2 get-api --api-id "$API_ID" --region "$REGION" --query ApiEndpoint --output text)"

check_concurrency_guardrail() {
  local sum=0 fn rc
  for fn in ticketing-sv2-purchase ticketing-ticket-worker ticketing-sv2-order-query ticketing-availability; do
    rc="$(aws lambda get-function-concurrency --function-name "$fn" --region "$REGION" \
      --query 'ReservedConcurrentExecutions' --output text 2>/dev/null || echo 0)"
    [[ "$rc" == "None" || -z "$rc" ]] && rc=0
    echo "  $fn ReservedConcurrentExecutions=$rc"
    sum=$((sum + rc))
  done
  echo "  Total Reserved Concurrency = ${sum}/10"
  if (( sum > 10 )); then
    echo "ERROR: Total Lambda Reserved Concurrency ($sum) > 10! Refusing to open TC09 window to protect Learner Lab." >&2
    exit 1
  fi
}

if [[ "$MODE" == "open" ]]; then
  EVENT_ID="${EVENT_ID:-show-tc09-$(date -u '+%Y%m%d-%H%M')}"
  echo "=== Week 4 TC09 OPEN WINDOW | UTC: $(date -u '+%Y-%m-%dT%H:%M:%SZ') ==="
  echo "Account: $ACCOUNT_ID | Region: $REGION | ApiId: $API_ID | Stage: $STAGE_NAME | EventId: $EVENT_ID"

  echo "--- 1. Verify Learner Lab Concurrency Guardrail (<= 10) ---"
  check_concurrency_guardrail

  echo "--- 2. Ensure SQS FIFO Trigger Enabled ---"
  UUID="$(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" --query 'EventSourceMappings[0].UUID' --output text)"
  STATE="$(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" --query 'EventSourceMappings[0].State' --output text)"
  if [[ "$STATE" != "Enabled" ]]; then
    aws lambda update-event-source-mapping --uuid "$UUID" --enabled --region "$REGION" >/dev/null
    sleep 8
  fi
  aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" \
    --query 'EventSourceMappings[0].[UUID,State,BatchSize]' --output text

  echo "--- 3. Temporarily Suppress SNS_TOPIC_ARN on Worker (JSON syntax) ---"
  aws lambda update-function-configuration --function-name ticketing-ticket-worker \
    --environment '{"Variables":{"EVENTS_TABLE":"ticketing-events","TICKETS_TABLE":"ticketing-tickets","ORDERS_TABLE":"ticketing-orders","SNS_TOPIC_ARN":""}}' \
    --region "$REGION" --query 'Environment.Variables' --output json

  echo "--- 4. Seed Fresh 100-Ticket Event ($EVENT_ID) & Preflight ---"
  python3 - "$EVENT_ID" "$REGION" <<'PY'
import sys
from datetime import datetime, timezone
import boto3
from boto3.dynamodb.conditions import Key, Attr

event_id, region = sys.argv[1], sys.argv[2]
ddb = boto3.resource("dynamodb", region_name=region)
now = datetime.now(timezone.utc).isoformat()
ev_tbl, tk_tbl, od_tbl = ddb.Table("ticketing-events"), ddb.Table("ticketing-tickets"), ddb.Table("ticketing-orders")

if od_tbl.scan(FilterExpression=Attr("eventId").eq(event_id)).get("Items"):
    raise SystemExit(f"ERROR: Event {event_id} already has orders! Pick a fresh event ID.")

ev_tbl.put_item(Item={
    "eventId": event_id, "name": f"Week4 TC09 {event_id}",
    "initial": 100, "remaining": 100, "status": "OPEN", "updatedAt": now
})
with tk_tbl.batch_writer() as batch:
    for i in range(1, 101):
        batch.put_item(Item={
            "eventId": event_id, "ticketId": f"T-{i:03d}",
            "status": "AVAILABLE", "orderId": "", "updatedAt": now
        })

ev = ev_tbl.get_item(Key={"eventId": event_id})["Item"]
tks = tk_tbl.query(KeyConditionExpression=Key("eventId").eq(event_id))["Items"]
avail = sum(1 for t in tks if t.get("status") == "AVAILABLE")
ords = od_tbl.scan(FilterExpression=Attr("eventId").eq(event_id))["Items"]
fresh = (ev.get("status") == "OPEN" and int(ev.get("initial", 0)) == 100 and int(ev.get("remaining", 0)) == 100 and len(tks) == 100 and avail == 100 and len(ords) == 0)
print(f"PREFLIGHT eventId={event_id} status={ev.get('status')} initial={ev.get('initial')} remaining={ev.get('remaining')} tickets={len(tks)} avail={avail} orders={len(ords)} freshFixture={fresh}")
PY

  echo "--- 5. Pre-run SQS / DLQ Depth ---"
  for q in ticketing-purchase.fifo ticketing-purchase-dlq.fifo; do
    qurl="$(aws sqs get-queue-url --queue-name "$q" --region "$REGION" --query QueueUrl --output text)"
    echo "  $q -> $(aws sqs get-queue-attributes --queue-url "$qurl" --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible --region "$REGION" --query 'Attributes' --output json)"
  done

  echo "--- 6. Open ONLY POST /purchases (NONE), Keep GET Routes AWS_IAM ---"
  PURCHASE_RID="$(aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query "Items[?RouteKey=='POST /purchases'].RouteId | [0]" --output text)"
  aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$PURCHASE_RID" --authorization-type NONE --region "$REGION" >/dev/null
  aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" \
    --default-route-settings "ThrottlingBurstLimit=${BURST},ThrottlingRateLimit=${RATE}" --region "$REGION" \
    --query 'DefaultRouteSettings' --output json
  aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[].[RouteKey,AuthorizationType]' --output table

  echo ""
  echo "=== TC09 WINDOW OPEN ==="
  echo "baseUrl=${ENDPOINT}/${STAGE_NAME}"
  echo "eventId=${EVENT_ID}"
  echo "IMPORTANT: Run --close immediately after TC09 completes!"
  exit 0
fi

# MODE == close
echo "=== Week 4 TC09 CLOSE WINDOW, RECONCILE & LOCK | UTC: $(date -u '+%Y-%m-%dT%H:%M:%SZ') ==="
echo "Account: $ACCOUNT_ID | Region: $REGION | ApiId: $API_ID | Stage: $STAGE_NAME"

if [[ -n "$EVENT_ID" ]]; then
  echo "--- 1. DynamoDB 3-Table Reconciliation ($EVENT_ID) ---"
  python3 "$REPO_ROOT/tests/week-3/week3_reconcile.py" --event-id "$EVENT_ID"
fi

echo "--- 2. Restore SNS_TOPIC_ARN on ticketing-ticket-worker ---"
SNS_TOPIC_ARN="$(aws sns list-topics --region "$REGION" \
  --query "Topics[?ends_with(TopicArn, ':ticketing-confirmations')].TopicArn | [0]" --output text)"
if [[ -n "$SNS_TOPIC_ARN" && "$SNS_TOPIC_ARN" != "None" ]]; then
  aws lambda update-function-configuration --function-name ticketing-ticket-worker \
    --environment "$(printf '{"Variables":{"EVENTS_TABLE":"ticketing-events","TICKETS_TABLE":"ticketing-tickets","ORDERS_TABLE":"ticketing-orders","SNS_TOPIC_ARN":"%s"}}' "$SNS_TOPIC_ARN")" \
    --region "$REGION" --query 'Environment.Variables' --output json
fi

echo "--- 3. Lock ALL API Gateway Routes Back to AWS_IAM & Restore 5/5 Throttle ---"
for rid in $(aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[*].RouteId' --output text); do
  aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$rid" --authorization-type AWS_IAM --region "$REGION" >/dev/null
done
aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" \
  --default-route-settings "ThrottlingBurstLimit=5,ThrottlingRateLimit=5" --region "$REGION" >/dev/null
aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[].[RouteKey,AuthorizationType]' --output table

echo "=== TC09 WINDOW CLOSED & LOCKED TO AWS_IAM ==="
