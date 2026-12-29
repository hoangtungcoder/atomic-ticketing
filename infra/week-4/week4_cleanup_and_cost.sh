#!/usr/bin/env bash
# Week 4 - Resource Cleanup, Security Audit & Final AWS Cost Explorer Report
# Usage:
#   bash infra/week-4/week4_cleanup_and_cost.sh --audit
#   bash infra/week-4/week4_cleanup_and_cost.sh --teardown --confirm-teardown

set -euo pipefail
export AWS_PAGER=""

MODE="audit"
CONFIRM=false
REGION="us-east-1"
PROJECT="HighLoadTicketing"
API_NAME="ticketing-sv2-week2"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --audit) MODE="audit"; shift ;;
    --teardown) MODE="teardown"; shift ;;
    --confirm-teardown) CONFIRM=true; shift ;;
    --region) REGION="$2"; shift 2 ;;
    -h|--help) sed -n '2,5p' "$0"; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
START_DATE="$(date -u '+%Y-%m-01')"
END_DATE="$(date -u -d '+1 day' '+%Y-%m-%d' 2>/dev/null || python3 -c 'from datetime import datetime, timedelta, timezone; print((datetime.now(timezone.utc)+timedelta(days=1)).strftime("%Y-%m-%d"))')"

run_audit() {
  echo "================================================================="
  echo "=== Week 4 Security, Paid-Resource & Cost Audit ==="
  echo "UTC time   : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  echo "Account ID : $ACCOUNT_ID | Region: $REGION"
  echo "================================================================="

  echo "--- 1. Hourly-Billed Resources (Expected: ALL 0) ---"
  EC2_CNT="$(aws ec2 describe-instances --filters Name=instance-state-name,Values=running,pending --region "$REGION" --query 'length(Reservations[].Instances[])' --output text)"
  NAT_CNT="$(aws ec2 describe-nat-gateways --filter Name=state,Values=available,pending --region "$REGION" --query 'length(NatGateways)' --output text)"
  REDIS_CNT="$(aws elasticache describe-cache-clusters --region "$REGION" --query 'length(CacheClusters)' --output text)"
  RDS_CNT="$(aws rds describe-db-instances --region "$REGION" --query 'length(DBInstances)' --output text)"
  EIP_CNT="$(aws ec2 describe-addresses --region "$REGION" --query 'length(Addresses)' --output text)"
  echo "EC2_RUNNING=$EC2_CNT | NAT_GW=$NAT_CNT | REDIS=$REDIS_CNT | RDS=$RDS_CNT | EIP=$EIP_CNT"

  echo "--- 2. Lambda Concurrency Audit (Expected: Total <= 10) ---"
  local sum=0 fn rc
  for fn in ticketing-sv2-purchase ticketing-ticket-worker ticketing-sv2-order-query ticketing-availability; do
    if aws lambda get-function --function-name "$fn" --region "$REGION" >/dev/null 2>&1; then
      rc="$(aws lambda get-function-concurrency --function-name "$fn" --region "$REGION" --query 'ReservedConcurrentExecutions' --output text 2>/dev/null || echo 0)"
      [[ "$rc" == "None" || -z "$rc" ]] && rc=0
      echo "  $fn -> ReservedConcurrentExecutions=$rc"
      sum=$((sum + rc))
    else
      echo "  $fn -> <deleted / not present>"
    fi
  done
  echo "  TOTAL_RESERVED=$sum"

  echo "--- 3. API Gateway Authorization Audit ---"
  API_ID="$(aws apigatewayv2 get-apis --region "$REGION" --query "Items[?Name=='$API_NAME' && ProtocolType=='HTTP'].ApiId | [0]" --output text)"
  if [[ -n "$API_ID" && "$API_ID" != "None" ]]; then
    aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" --query 'Items[].[RouteKey,AuthorizationType]' --output table
  else
    echo "  HTTP API '$API_NAME' not present (deleted)."
  fi

  echo "--- 4. S3 Block Public Access Audit ---"
  BUCKET="atomic-ticketing-${ACCOUNT_ID}-${REGION}"
  if aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null 2>&1; then
    aws s3api get-public-access-block --bucket "$BUCKET" --region "$REGION" --output table
  else
    echo "  Bucket '$BUCKET' not present (deleted)."
  fi

  echo "--- 5. AWS Cost Explorer (${START_DATE} -> ${END_DATE}) ---"
  aws ce get-cost-and-usage --time-period "Start=${START_DATE},End=${END_DATE}" \
    --granularity MONTHLY --metrics UnblendedCost --group-by Type=DIMENSION,Key=SERVICE \
    --query 'ResultsByTime[0].Groups[].[Keys[0],Metrics.UnblendedCost.Amount]' --output table 2>&1 || true

  echo "=== AUDIT COMPLETE ==="
}

if [[ "$MODE" == "audit" ]]; then
  run_audit
  exit 0
fi

if [[ "$CONFIRM" != true ]]; then
  echo "Refusing teardown without --confirm-teardown. Run after Demo Video & all screenshots are saved!" >&2
  exit 1
fi

echo "=== Week 4 FULL RESOURCE TEARDOWN | Account=$ACCOUNT_ID | Region=$REGION ==="
echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

# 1. Delete ElastiCache cluster (if any) & subnet group
if aws elasticache describe-cache-clusters --cache-cluster-id ticketing-redis --region "$REGION" >/dev/null 2>&1; then
  aws elasticache delete-cache-cluster --cache-cluster-id ticketing-redis --region "$REGION" >/dev/null || true
  echo "[Cleanup] Initiated deletion of ElastiCache ticketing-redis (waiting up to 180s)..."
  aws elasticache wait cache-cluster-deleted --cache-cluster-id ticketing-redis --region "$REGION" 2>/dev/null || true
fi

# 2. Delete HTTP API Gateway
API_ID="$(aws apigatewayv2 get-apis --region "$REGION" --query "Items[?Name=='$API_NAME' && ProtocolType=='HTTP'].ApiId | [0]" --output text)"
if [[ -n "$API_ID" && "$API_ID" != "None" ]]; then
  aws apigatewayv2 delete-api --api-id "$API_ID" --region "$REGION"
  echo "[Cleanup] Deleted HTTP API $API_ID"
fi

# 3. Delete Event Source Mappings & 4 Lambdas
for uuid in $(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker --region "$REGION" --query 'EventSourceMappings[*].UUID' --output text 2>/dev/null || true); do
  [[ -n "$uuid" && "$uuid" != "None" ]] && aws lambda delete-event-source-mapping --uuid "$uuid" --region "$REGION" >/dev/null || true
done
for fn in ticketing-sv2-purchase ticketing-ticket-worker ticketing-sv2-order-query ticketing-availability; do
  if aws lambda get-function --function-name "$fn" --region "$REGION" >/dev/null 2>&1; then
    aws lambda delete-function --function-name "$fn" --region "$REGION"
    echo "[Cleanup] Deleted Lambda $fn"
  fi
done

# 4. Delete CloudWatch Dashboard & 3 Alarms
aws cloudwatch delete-dashboards --dashboard-names "HighLoadTicketing-Dashboard" --region "$REGION" >/dev/null 2>&1 || true
aws cloudwatch delete-alarms --alarm-names "HighLoadTicketing-DLQ-NotEmpty" "HighLoadTicketing-Worker-Errors" "HighLoadTicketing-Worker-Throttles" --region "$REGION" >/dev/null 2>&1 || true
echo "[Cleanup] Deleted CloudWatch Dashboard & Alarms"

# 5. Delete SQS Queues & SNS Topic
for q in ticketing-purchase.fifo ticketing-purchase-dlq.fifo; do
  qurl="$(aws sqs get-queue-url --queue-name "$q" --region "$REGION" --query QueueUrl --output text 2>/dev/null || true)"
  if [[ -n "$qurl" && "$qurl" != "None" ]]; then
    aws sqs delete-queue --queue-url "$qurl" --region "$REGION"
    echo "[Cleanup] Deleted SQS $q"
  fi
done
SNS_ARN="$(aws sns list-topics --region "$REGION" --query "Topics[?ends_with(TopicArn, ':ticketing-confirmations')].TopicArn | [0]" --output text)"
if [[ -n "$SNS_ARN" && "$SNS_ARN" != "None" ]]; then
  aws sns delete-topic --topic-arn "$SNS_ARN" --region "$REGION"
  echo "[Cleanup] Deleted SNS $SNS_ARN"
fi

# 6. Delete DynamoDB Tables
for tbl in ticketing-events ticketing-tickets ticketing-orders; do
  if aws dynamodb describe-table --table-name "$tbl" --region "$REGION" >/dev/null 2>&1; then
    aws dynamodb delete-table --table-name "$tbl" --region "$REGION" >/dev/null
    echo "[Cleanup] Deleted DynamoDB table $tbl"
  fi
done

# 7. Delete ElastiCache Subnet Group & S3 Bucket
aws elasticache delete-cache-subnet-group --cache-subnet-group-name ticketing-cache-subnets --region "$REGION" >/dev/null 2>&1 || true
BUCKET="atomic-ticketing-${ACCOUNT_ID}-${REGION}"
if aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null 2>&1; then
  aws s3 rm "s3://${BUCKET}" --recursive --region "$REGION" >/dev/null 2>&1 || true
  aws s3api delete-bucket --bucket "$BUCKET" --region "$REGION"
  echo "[Cleanup] Emptied & deleted S3 bucket $BUCKET"
fi

# 8. Delete VPC Endpoint, Custom SGs, Subnets, Custom Route Tables, IGW & VPC
VPC_ID="$(aws ec2 describe-vpcs --region "$REGION" --filters "Name=tag:Name,Values=ticketing-vpc" "Name=tag:Project,Values=$PROJECT" --query 'Vpcs[0].VpcId' --output text)"
if [[ -n "$VPC_ID" && "$VPC_ID" != "None" ]]; then
  for vpce in $(aws ec2 describe-vpc-endpoints --region "$REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query 'VpcEndpoints[*].VpcEndpointId' --output text); do
    aws ec2 delete-vpc-endpoints --vpc-endpoint-ids "$vpce" --region "$REGION" >/dev/null || true
  done
  # Note: VPC Lambda ENIs may take ~1-2 min to detach after deleting ticketing-availability
  echo "[Cleanup] Waiting 15s for VPC ENIs to release..."
  sleep 15
  for sg in $(aws ec2 describe-security-groups --region "$REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query "SecurityGroups[?GroupName!='default'].GroupId" --output text); do
    aws ec2 delete-security-group --group-id "$sg" --region "$REGION" >/dev/null 2>&1 || true
  done
  for rtb in $(aws ec2 describe-route-tables --region "$REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query 'RouteTables[?length(Associations[?Main==`true`])==`0`].RouteTableId' --output text); do
    for assoc in $(aws ec2 describe-route-tables --route-table-ids "$rtb" --region "$REGION" --query 'RouteTables[0].Associations[*].RouteTableAssociationId' --output text); do
      [[ -n "$assoc" && "$assoc" != "None" ]] && aws ec2 disassociate-route-table --association-id "$assoc" --region "$REGION" >/dev/null 2>&1 || true
    done
    aws ec2 delete-route-table --route-table-id "$rtb" --region "$REGION" >/dev/null 2>&1 || true
  done
  for sn in $(aws ec2 describe-subnets --region "$REGION" --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[*].SubnetId' --output text); do
    aws ec2 delete-subnet --subnet-id "$sn" --region "$REGION" >/dev/null 2>&1 || true
  done
  for igw in $(aws ec2 describe-internet-gateways --region "$REGION" --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query 'InternetGateways[*].InternetGatewayId' --output text); do
    aws ec2 detach-internet-gateway --internet-gateway-id "$igw" --vpc-id "$VPC_ID" --region "$REGION" >/dev/null 2>&1 || true
    aws ec2 delete-internet-gateway --internet-gateway-id "$igw" --region "$REGION" >/dev/null 2>&1 || true
  done
  aws ec2 delete-vpc --vpc-id "$VPC_ID" --region "$REGION" >/dev/null 2>&1 && echo "[Cleanup] Deleted VPC $VPC_ID" || echo "[Cleanup] VPC $VPC_ID still releasing Lambda ENI — re-run --teardown in 2 minutes if needed."
fi

run_audit
