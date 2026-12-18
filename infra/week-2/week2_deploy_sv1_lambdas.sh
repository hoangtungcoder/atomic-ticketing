#!/usr/bin/env bash
# Week 2 - Deploy SV1 Lambdas (ticketing-ticket-worker & ticketing-availability) using LabRole.
# Usage: bash infra/week-2/week2_deploy_sv1_lambdas.sh [REDIS_HOST]
# If REDIS_HOST is omitted, script auto-detects ticketing-redis endpoint (or leaves empty for DynamoDB fallback).

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
PROJECT="HighLoadTicketing"
OWNER="24110178"
LAB_ROLE_ARN="arn:aws:iam::${EXPECTED_ACCOUNT}:role/LabRole"

PRIVATE_SUBNETS="subnet-0adc34d5410e28953,subnet-0256c3be559190118"
LAMBDA_SG="sg-073451f232d9d795f"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
if [[ "$account_id" != "$EXPECTED_ACCOUNT" ]]; then
  echo "ERROR: Wrong AWS account: $account_id (expected $EXPECTED_ACCOUNT)." >&2
  exit 1
fi

echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

# Auto-detect SNS Topic ARN, SQS FIFO ARN, and optional Redis endpoint
SNS_TOPIC_ARN="$(aws sns list-topics --region "$REGION" \
  --query "Topics[?ends_with(TopicArn, ':ticketing-confirmations')].TopicArn | [0]" --output text)"
QUEUE_URL="$(aws sqs get-queue-url --queue-name "ticketing-purchase.fifo" --region "$REGION" --query QueueUrl --output text)"
QUEUE_ARN="$(aws sqs get-queue-attributes --queue-url "$QUEUE_URL" --attribute-names QueueArn --region "$REGION" --query Attributes.QueueArn --output text)"

REDIS_HOST="${1:-}"
if [[ -z "$REDIS_HOST" ]]; then
  REDIS_HOST="$(aws elasticache describe-cache-clusters \
    --cache-cluster-id "ticketing-redis" --show-cache-node-info --region "$REGION" \
    --query 'CacheClusters[0].CacheNodes[0].Endpoint.Address' --output text 2>/dev/null || true)"
  [[ "$REDIS_HOST" == "None" ]] && REDIS_HOST=""
fi

echo "SNS_TOPIC_ARN : $SNS_TOPIC_ARN"
echo "QUEUE_ARN     : $QUEUE_ARN"
echo "REDIS_HOST    : ${REDIS_HOST:-<not running - fallback mode>}"

mkdir -p /tmp/ticketing_zips
(cd src/ticket_worker && zip -qr /tmp/ticketing_zips/ticket_worker.zip lambda_function.py)
(cd src/availability && zip -qr /tmp/ticketing_zips/availability.zip lambda_function.py)

# ------------------------------------------------------------------
# 1. Deploy ticketing-ticket-worker (Outside VPC, Reserved Concurrency = 3)
# ------------------------------------------------------------------
WORKER_FN="ticketing-ticket-worker"
WORKER_ENV="Variables={EVENTS_TABLE=ticketing-events,TICKETS_TABLE=ticketing-tickets,ORDERS_TABLE=ticketing-orders,SNS_TOPIC_ARN=${SNS_TOPIC_ARN}}"

if aws lambda get-function --function-name "$WORKER_FN" --region "$REGION" >/dev/null 2>&1; then
  echo "[Lambda] Updating $WORKER_FN..."
  aws lambda update-function-code --function-name "$WORKER_FN" \
    --zip-file fileb:///tmp/ticketing_zips/ticket_worker.zip --region "$REGION" >/dev/null
  aws lambda wait function-updated --function-name "$WORKER_FN" --region "$REGION"
  aws lambda update-function-configuration --function-name "$WORKER_FN" \
    --environment "$WORKER_ENV" --timeout 30 --memory-size 256 --region "$REGION" >/dev/null
else
  echo "[Lambda] Creating $WORKER_FN (outside VPC, LabRole)..."
  aws lambda create-function \
    --function-name "$WORKER_FN" \
    --runtime python3.11 \
    --role "$LAB_ROLE_ARN" \
    --handler lambda_function.lambda_handler \
    --zip-file fileb:///tmp/ticketing_zips/ticket_worker.zip \
    --timeout 30 --memory-size 256 \
    --environment "$WORKER_ENV" \
    --tags Project="$PROJECT",Owner="$OWNER" \
    --region "$REGION" >/dev/null
fi
aws lambda wait function-active-v2 --function-name "$WORKER_FN" --region "$REGION"

# Set Reserved Concurrency = 3 (stays well within Learner Lab's 10 concurrent limit)
aws lambda put-function-concurrency \
  --function-name "$WORKER_FN" \
  --reserved-concurrent-executions 3 \
  --region "$REGION" >/dev/null
echo "[Lambda] $WORKER_FN Reserved Concurrency set to 3."

# Attach SQS FIFO Event Source Mapping (BatchSize=1, ReportBatchItemFailures)
EXISTING_UUID="$(aws lambda list-event-source-mappings \
  --function-name "$WORKER_FN" --event-source-arn "$QUEUE_ARN" --region "$REGION" \
  --query 'EventSourceMappings[0].UUID' --output text)"

if [[ -z "$EXISTING_UUID" || "$EXISTING_UUID" == "None" ]]; then
  echo "[Lambda] Creating SQS FIFO trigger (BatchSize=1, ReportBatchItemFailures)..."
  aws lambda create-event-source-mapping \
    --function-name "$WORKER_FN" \
    --event-source-arn "$QUEUE_ARN" \
    --batch-size 1 \
    --function-response-types ReportBatchItemFailures \
    --scaling-config MaximumConcurrency=3 \
    --region "$REGION" >/dev/null
else
  echo "[Lambda] SQS FIFO trigger already exists (UUID=$EXISTING_UUID)."
fi

# ------------------------------------------------------------------
# 2. Deploy ticketing-availability (Inside VPC Private Subnets, Reserved Concurrency = 2)
# ------------------------------------------------------------------
AVAIL_FN="ticketing-availability"
AVAIL_ENV="Variables={EVENTS_TABLE=ticketing-events,REDIS_HOST=${REDIS_HOST},REDIS_PORT=6379,CACHE_TTL_SECONDS=15}"

if aws lambda get-function --function-name "$AVAIL_FN" --region "$REGION" >/dev/null 2>&1; then
  echo "[Lambda] Updating $AVAIL_FN..."
  aws lambda update-function-code --function-name "$AVAIL_FN" \
    --zip-file fileb:///tmp/ticketing_zips/availability.zip --region "$REGION" >/dev/null
  aws lambda wait function-updated --function-name "$AVAIL_FN" --region "$REGION"
  aws lambda update-function-configuration --function-name "$AVAIL_FN" \
    --environment "$AVAIL_ENV" --timeout 15 --memory-size 256 \
    --vpc-config "SubnetIds=${PRIVATE_SUBNETS},SecurityGroupIds=${LAMBDA_SG}" \
    --region "$REGION" >/dev/null
else
  echo "[Lambda] Creating $AVAIL_FN (inside VPC private subnets, LabRole)..."
  aws lambda create-function \
    --function-name "$AVAIL_FN" \
    --runtime python3.11 \
    --role "$LAB_ROLE_ARN" \
    --handler lambda_function.lambda_handler \
    --zip-file fileb:///tmp/ticketing_zips/availability.zip \
    --timeout 15 --memory-size 256 \
    --vpc-config "SubnetIds=${PRIVATE_SUBNETS},SecurityGroupIds=${LAMBDA_SG}" \
    --environment "$AVAIL_ENV" \
    --tags Project="$PROJECT",Owner="$OWNER" \
    --region "$REGION" >/dev/null
fi
aws lambda wait function-active-v2 --function-name "$AVAIL_FN" --region "$REGION"

aws lambda put-function-concurrency \
  --function-name "$AVAIL_FN" \
  --reserved-concurrent-executions 2 \
  --region "$REGION" >/dev/null
echo "[Lambda] $AVAIL_FN Reserved Concurrency set to 2 (total SV1 reserved = 5/10)."

echo ""
echo "=== DONE: Both SV1 Lambdas Deployed ==="
echo "Run component tests: python3 tests/week-2/week2_test_sv1_components.py"
