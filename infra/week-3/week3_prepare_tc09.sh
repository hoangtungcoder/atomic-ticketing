#!/usr/bin/env bash
# Week 3 (Day 2 - 24/12) - Prepare AWS environment for TC09 (500 concurrent requests / 100 tickets)
# Account: 764619658840 | Region: us-east-1
# Usage: bash infra/week3_prepare_tc09.sh [event-id]

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
EVENT_ID="${1:-show-tc09-$(date -u '+%Y%m%d%H%M')}"
API_ID="l76kmii5u3"
STAGE_NAME="week2"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
[[ "$account_id" == "$EXPECTED_ACCOUNT" ]] || { echo "Wrong account: $account_id" >&2; exit 1; }

echo "=== Week 3: Prepare TC09 (500 requests / 100 tickets) ==="
echo "UTC time : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "EventId  : $EVENT_ID"

# 1. Ensure SQS FIFO trigger on ticketing-ticket-worker is Enabled
UUID="$(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" --query 'EventSourceMappings[0].UUID' --output text)"
STATE="$(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" --query 'EventSourceMappings[0].State' --output text)"
if [[ "$STATE" != "Enabled" ]]; then
  echo "[Lambda] Re-enabling SQS FIFO trigger ($UUID)..."
  aws lambda update-event-source-mapping --uuid "$UUID" --enabled --region "$REGION" >/dev/null
  sleep 5
fi
aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" \
  --query 'EventSourceMappings[*].[State,BatchSize]' --output table

# 2. Seed fresh 100-ticket event for TC09
python3 - "$EVENT_ID" <<'PY'
import sys
from datetime import datetime, timezone
import boto3

event_id = sys.argv[1]
ddb = boto3.resource("dynamodb", region_name="us-east-1")
now = datetime.now(timezone.utc).isoformat()
ddb.Table("ticketing-events").put_item(
    Item={"eventId": event_id, "name": f"TC09 Load Test {event_id}", "initial": 100, "remaining": 100, "status": "OPEN", "updatedAt": now}
)
with ddb.Table("ticketing-tickets").batch_writer() as batch:
    for i in range(1, 101):
        batch.put_item(Item={"eventId": event_id, "ticketId": f"T-{i:03d}", "status": "AVAILABLE", "orderId": "", "updatedAt": now})
print(f"[SEED OK] eventId={event_id}, initial=100, remaining=100, tickets=T-001..T-100")
PY

# 3. Temporarily suppress SNS email notifications on worker during TC09 (avoid 100 spam emails)
# Use JSON syntax because AWS CLI shorthand rejects empty trailing values (SNS_TOPIC_ARN=})
aws lambda update-function-configuration \
  --function-name ticketing-ticket-worker \
  --environment '{"Variables":{"EVENTS_TABLE":"ticketing-events","TICKETS_TABLE":"ticketing-tickets","ORDERS_TABLE":"ticketing-orders","SNS_TOPIC_ARN":""}}' \
  --region "$REGION" >/dev/null
echo "[Lambda] Temporarily cleared SNS_TOPIC_ARN on ticketing-ticket-worker for TC09 (restored by post-TC09 script)."

# 4. Temporarily open ONLY POST /purchases (NONE), keep GET routes locked to AWS_IAM, and raise throttling
PURCHASE_RID="$(aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query "Items[?RouteKey=='POST /purchases'].RouteId | [0]" --output text)"
aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$PURCHASE_RID" --authorization-type NONE --region "$REGION" >/dev/null
aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" \
  --default-route-settings "ThrottlingBurstLimit=500,ThrottlingRateLimit=200" \
  --region "$REGION" >/dev/null

ENDPOINT="$(aws apigatewayv2 get-api --api-id "$API_ID" --region "$REGION" --query ApiEndpoint --output text)"
echo ""
echo "=== TC09 READY FOR SV2 LOAD TEST ==="
echo "baseUrl=${ENDPOINT}/${STAGE_NAME}"
echo "eventId=${EVENT_ID}"
echo "tickets=T-001..T-100 (100 tickets, 500 requests = 5 buyers/ticket)"
echo "POST /purchases Authorization=NONE (GET routes remain AWS_IAM — run infra/week3_post_tc09_lock_and_cost.sh right after TC09!)"
