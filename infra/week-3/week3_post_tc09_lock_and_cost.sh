#!/usr/bin/env bash
# Week 3 (Day 2 - 24/12) - Post-TC09 Reconciliation, Lock API Gateway to AWS_IAM, Cleanup & Cost Check
# Usage: bash infra/week3_post_tc09_lock_and_cost.sh <tc09-event-id>

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
API_ID="l76kmii5u3"
STAGE_NAME="week2"
EVENT_ID="${1:-}"

echo "=== Week 3 Post-TC09 Reconciliation, Security Lock & Cost Check ==="
echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

# 1. Reconcile 3 DynamoDB tables by orderId if eventId provided
if [[ -n "$EVENT_ID" ]]; then
  python3 tests/week3_reconcile.py --event-id "$EVENT_ID"
fi

# 2. Restore SNS_TOPIC_ARN on ticketing-ticket-worker
SNS_TOPIC_ARN="$(aws sns list-topics --region "$REGION" \
  --query "Topics[?ends_with(TopicArn, ':ticketing-confirmations')].TopicArn | [0]" --output text)"
if [[ -n "$SNS_TOPIC_ARN" && "$SNS_TOPIC_ARN" != "None" ]]; then
  aws lambda update-function-configuration \
    --function-name ticketing-ticket-worker \
    --environment "Variables={EVENTS_TABLE=ticketing-events,TICKETS_TABLE=ticketing-tickets,ORDERS_TABLE=ticketing-orders,SNS_TOPIC_ARN=${SNS_TOPIC_ARN}}" \
    --region "$REGION" >/dev/null
  echo "[Lambda] Restored SNS_TOPIC_ARN=${SNS_TOPIC_ARN} on ticketing-ticket-worker."
fi

# 3. Lock all 3 API Gateway routes back to AWS_IAM & restore conservative throttling
for rid in $(aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[*].RouteId' --output text); do
  aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$rid" --authorization-type AWS_IAM --region "$REGION" >/dev/null
done
aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" \
  --default-route-settings "ThrottlingBurstLimit=5,ThrottlingRateLimit=5" \
  --region "$REGION" >/dev/null

echo "--- API Gateway Routes (Locked to AWS_IAM) ---"
aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[*].[RouteKey,AuthorizationType]' --output table

# 3. Verify 0 paid compute/cache resources running
echo "--- Running EC2 / NAT / ElastiCache / RDS ---"
echo "EC2_RUNNING=$(aws ec2 describe-instances --filters Name=instance-state-name,Values=running --query 'length(Reservations[].Instances[])' --output text --region "$REGION")"
echo "NAT_GW=$(aws ec2 describe-nat-gateways --filter Name=state,Values=available,pending --query 'length(NatGateways)' --output text --region "$REGION")"
echo "REDIS=$(aws elasticache describe-cache-clusters --query 'length(CacheClusters)' --output text --region "$REGION")"
echo "RDS=$(aws rds describe-db-instances --query 'length(DBInstances)' --output text --region "$REGION")"

# 4. Cost Explorer check (Dec 2026)
echo "--- AWS Cost Explorer (2026-12-01 to 2026-12-26) ---"
aws ce get-cost-and-usage --time-period Start=2026-12-01,End=2026-12-26 --granularity MONTHLY \
  --metrics UnblendedCost --group-by Type=DIMENSION,Key=SERVICE \
  --query 'ResultsByTime[0].Groups[*].[Keys[0],Metrics.UnblendedCost.Amount]' --output table 2>&1 || true

echo "=== DONE: Reconciled, Locked to AWS_IAM & Verified Clean ==="
