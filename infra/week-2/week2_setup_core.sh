#!/usr/bin/env bash
# Week 2 - Core AWS Services Setup (DynamoDB, SQS FIFO + DLQ, SNS Standard, ElastiCache Subnet Group)
# Run in AWS CloudShell of SV1's Learner Lab account (764619658840, us-east-1).
# Usage: bash infra/week-2/week2_setup_core.sh [demo-email-for-sns]

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
PROJECT="HighLoadTicketing"
OWNER="24110178"
DEMO_EMAIL="${1:-}"

PRIVATE_SUBNET_A="subnet-0adc34d5410e28953"
PRIVATE_SUBNET_B="subnet-0256c3be559190118"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
if [[ "$account_id" != "$EXPECTED_ACCOUNT" ]]; then
  echo "ERROR: Wrong AWS account: $account_id (expected $EXPECTED_ACCOUNT)." >&2
  exit 1
fi

echo "=== Week 2 Core Setup ==="
echo "UTC time : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "Account  : $account_id | Region: $REGION"

# ------------------------------------------------------------------
# 1. DynamoDB Tables (PAY_PER_REQUEST -> $0 when idle)
# ------------------------------------------------------------------
create_ddb_table() {
  local table_name="$1"
  shift
  if aws dynamodb describe-table --table-name "$table_name" --region "$REGION" >/dev/null 2>&1; then
    echo "[DynamoDB] Table $table_name already exists."
  else
    echo "[DynamoDB] Creating table $table_name..."
    aws dynamodb create-table \
      --table-name "$table_name" \
      "$@" \
      --billing-mode PAY_PER_REQUEST \
      --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
      --region "$REGION" >/dev/null
    aws dynamodb wait table-exists --table-name "$table_name" --region "$REGION"
    echo "[DynamoDB] Table $table_name is ACTIVE."
  fi
}

create_ddb_table "ticketing-events" \
  --attribute-definitions AttributeName=eventId,AttributeType=S \
  --key-schema AttributeName=eventId,KeyType=HASH

create_ddb_table "ticketing-tickets" \
  --attribute-definitions AttributeName=eventId,AttributeType=S AttributeName=ticketId,AttributeType=S \
  --key-schema AttributeName=eventId,KeyType=HASH AttributeName=ticketId,KeyType=RANGE

create_ddb_table "ticketing-orders" \
  --attribute-definitions AttributeName=orderId,AttributeType=S \
  --key-schema AttributeName=orderId,KeyType=HASH

# ------------------------------------------------------------------
# 2. SQS FIFO DLQ & Main Purchase FIFO Queue
# ------------------------------------------------------------------
DLQ_NAME="ticketing-purchase-dlq.fifo"
QUEUE_NAME="ticketing-purchase.fifo"

DLQ_URL="$(aws sqs create-queue \
  --queue-name "$DLQ_NAME" \
  --attributes FifoQueue=true,ContentBasedDeduplication=false,MessageRetentionPeriod=345600 \
  --tags Project="$PROJECT",Owner="$OWNER" \
  --region "$REGION" --query QueueUrl --output text)"

DLQ_ARN="$(aws sqs get-queue-attributes \
  --queue-url "$DLQ_URL" \
  --attribute-names QueueArn \
  --region "$REGION" --query Attributes.QueueArn --output text)"

QUEUE_ATTRS="$(printf '{"FifoQueue":"true","ContentBasedDeduplication":"false","VisibilityTimeout":"60","RedrivePolicy":"{\\"deadLetterTargetArn\\":\\"%s\\",\\"maxReceiveCount\\":\\"3\\"}"}' "$DLQ_ARN")"

QUEUE_URL="$(aws sqs create-queue \
  --queue-name "$QUEUE_NAME" \
  --attributes "$QUEUE_ATTRS" \
  --tags Project="$PROJECT",Owner="$OWNER" \
  --region "$REGION" --query QueueUrl --output text)"

QUEUE_ARN="$(aws sqs get-queue-attributes \
  --queue-url "$QUEUE_URL" \
  --attribute-names QueueArn \
  --region "$REGION" --query Attributes.QueueArn --output text)"

echo "[SQS] DLQ URL   : $DLQ_URL"
echo "[SQS] Queue URL : $QUEUE_URL"
echo "[SQS] Queue ARN : $QUEUE_ARN"

# ------------------------------------------------------------------
# 3. SNS Standard Topic (+ optional demo email subscription)
# ------------------------------------------------------------------
SNS_TOPIC_ARN="$(aws sns create-topic \
  --name "ticketing-confirmations" \
  --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
  --region "$REGION" --query TopicArn --output text)"

echo "[SNS] Topic ARN : $SNS_TOPIC_ARN"

if [[ -n "$DEMO_EMAIL" ]]; then
  aws sns subscribe \
    --topic-arn "$SNS_TOPIC_ARN" \
    --protocol email \
    --notification-endpoint "$DEMO_EMAIL" \
    --region "$REGION" >/dev/null
  echo "[SNS] Subscription request sent to $DEMO_EMAIL — check your inbox and click Confirm!"
else
  echo "[SNS] Tip: pass an email arg to subscribe, e.g. bash infra/week-2/week2_setup_core.sh your@email.com"
fi

# ------------------------------------------------------------------
# 4. ElastiCache Subnet Group (using Week 1 Private Subnets, $0)
# ------------------------------------------------------------------
SUBNET_GROUP="ticketing-cache-subnets"
if aws elasticache describe-cache-subnet-groups --cache-subnet-group-name "$SUBNET_GROUP" --region "$REGION" >/dev/null 2>&1; then
  echo "[ElastiCache] Subnet group $SUBNET_GROUP already exists."
else
  aws elasticache create-cache-subnet-group \
    --cache-subnet-group-name "$SUBNET_GROUP" \
    --cache-subnet-group-description "Private subnets for HighLoadTicketing Redis cache" \
    --subnet-ids "$PRIVATE_SUBNET_A" "$PRIVATE_SUBNET_B" \
    --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
    --region "$REGION" >/dev/null
  echo "[ElastiCache] Created subnet group $SUBNET_GROUP ($PRIVATE_SUBNET_A, $PRIVATE_SUBNET_B)."
fi

echo ""
echo "=== DONE: Week 2 Core Services Ready ($0 idle cost) ==="
echo "Next steps:"
echo "  1. Seed test data : python3 infra/week-2/week2_seed_data.py"
echo "  2. (When testing TC07) Start Redis: bash infra/week-2/week2_setup_redis.sh"
echo "  3. Deploy SV1 Lambdas: bash infra/week-2/week2_deploy_sv1_lambdas.sh"
