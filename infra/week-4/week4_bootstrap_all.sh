#!/usr/bin/env bash
# Week 4 - Portable 1-Command Infrastructure Rebuild for High-Load Event Ticketing System
# Dynamically detects AWS Account ID (NO hardcoded account IDs) and enforces Learner Lab guardrails:
#   - Region: us-east-1 (or --region us-west-2)
#   - IAM: LabRole only (never creates IAM users/roles)
#   - Lambda Reserved Concurrency: hard-capped at total <= 10 (default 4+3+1+1 = 9/10)
#   - Cost: $0 idle (DynamoDB PAY_PER_REQUEST, DynamoDB VPC Gateway Endpoint, NO NAT Gateway/EC2/RDS/Redis)
#   - Security: API Gateway locked to AWS_IAM by default, S3 Block All Public Access ON + SSE-S3
#
# Usage (from repository root in AWS CloudShell):
#   bash infra/week-4/week4_bootstrap_all.sh [--owner 24110374] [--email user@student.hcmute.edu.vn] [--stage week4]

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
PROJECT="HighLoadTicketing"
OWNER="24110374"
DEMO_EMAIL=""
STAGE_NAME="week4"
API_NAME="ticketing-sv2-week2"

# Hard-capped Lambda concurrency budget (must stay <= 10 for AWS Academy Learner Lab!)
PURCHASE_RC=4
WORKER_RC=3
QUERY_RC=1
AVAIL_RC=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    --region) REGION="$2"; shift 2 ;;
    --owner) OWNER="$2"; shift 2 ;;
    --email) DEMO_EMAIL="$2"; shift 2 ;;
    --stage) STAGE_NAME="$2"; shift 2 ;;
    --purchase-rc) PURCHASE_RC="$2"; shift 2 ;;
    --worker-rc) WORKER_RC="$2"; shift 2 ;;
    --query-rc) QUERY_RC="$2"; shift 2 ;;
    --avail-rc) AVAIL_RC="$2"; shift 2 ;;
    -h|--help)
      sed -n '2,12p' "$0"
      exit 0
      ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

# Validate region & concurrency guardrail BEFORE touching AWS
if [[ "$REGION" != "us-east-1" && "$REGION" != "us-west-2" ]]; then
  echo "ERROR: Region must be us-east-1 or us-west-2 (got: $REGION)." >&2
  exit 1
fi

if (( WORKER_RC < 2 )); then
  echo "ERROR: WORKER_RC ($WORKER_RC) must be >= 2 for SQS Event Source Mapping MaximumConcurrency." >&2
  exit 1
fi
TOTAL_RC=$((PURCHASE_RC + WORKER_RC + QUERY_RC + AVAIL_RC))
if (( TOTAL_RC > 10 )); then
  echo "ERROR: Total Lambda Reserved Concurrency ($TOTAL_RC) exceeds Learner Lab guardrail (max 10)." >&2
  echo "Keep PURCHASE_RC + WORKER_RC + QUERY_RC + AVAIL_RC <= 10." >&2
  exit 1
fi

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
for req_file in \
  "$REPO_ROOT/src/ticket_worker/lambda_function.py" \
  "$REPO_ROOT/src/availability/lambda_function.py" \
  "$REPO_ROOT/src/purchase_lambda/lambda_function.py" \
  "$REPO_ROOT/src/order_query_lambda/lambda_function.py"; do
  [[ -f "$req_file" ]] || { echo "ERROR: Missing source file: $req_file" >&2; exit 1; }
done

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
CALLER_ARN="$(aws sts get-caller-identity --query Arn --output text --region "$REGION")"
LAB_ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/LabRole"

echo "================================================================="
echo "=== Week 4 Full Infrastructure Bootstrap (Learner Lab Safe) ==="
echo "UTC time   : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "Account ID : $ACCOUNT_ID | Region: $REGION"
echo "Caller ARN : $CALLER_ARN"
echo "Tags       : Project=$PROJECT, Owner=$OWNER"
echo "Concurrency: Purchase=$PURCHASE_RC, Worker=$WORKER_RC, Query=$QUERY_RC, Avail=$AVAIL_RC (Total=${TOTAL_RC}/10)"
echo "================================================================="

echo "--- [0/7] Account Lambda Limit Check ---"
aws lambda get-account-settings --region "$REGION" \
  --query 'AccountLimit.[ConcurrentExecutions,UnreservedConcurrentExecutions]' --output text

# ------------------------------------------------------------------
# 1. VPC, IGW, 4 Subnets, Route Tables, DynamoDB Gateway Endpoint ($0), SGs
# ------------------------------------------------------------------
echo "--- [1/7] VPC & Network Foundation (\$0 idle) ---"
VPC_ID="$(aws ec2 describe-vpcs --region "$REGION" \
  --filters "Name=tag:Name,Values=ticketing-vpc" "Name=tag:Project,Values=$PROJECT" \
  --query 'Vpcs[0].VpcId' --output text)"

if [[ -z "$VPC_ID" || "$VPC_ID" == "None" ]]; then
  VPC_ID="$(aws ec2 create-vpc --cidr-block 10.20.0.0/16 --region "$REGION" \
    --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=ticketing-vpc},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
    --query 'Vpc.VpcId' --output text)"
  aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-support --region "$REGION"
  aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-hostnames --region "$REGION"
  echo "[VPC] Created $VPC_ID (10.20.0.0/16)"
else
  echo "[VPC] Reusing existing $VPC_ID"
fi

IGW_ID="$(aws ec2 describe-internet-gateways --region "$REGION" \
  --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
  --query 'InternetGateways[0].InternetGatewayId' --output text)"
if [[ -z "$IGW_ID" || "$IGW_ID" == "None" ]]; then
  IGW_ID="$(aws ec2 create-internet-gateway --region "$REGION" \
    --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=ticketing-igw},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
    --query 'InternetGateway.InternetGatewayId' --output text)"
  aws ec2 attach-internet-gateway --vpc-id "$VPC_ID" --internet-gateway-id "$IGW_ID" --region "$REGION"
  echo "[IGW] Created & attached $IGW_ID"
fi

ensure_subnet() {
  local name="$1" cidr="$2" az="$3" sid
  sid="$(aws ec2 describe-subnets --region "$REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" \
    --query 'Subnets[0].SubnetId' --output text)"
  if [[ -z "$sid" || "$sid" == "None" ]]; then
    sid="$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block "$cidr" --availability-zone "$az" --region "$REGION" \
      --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=$name},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
      --query 'Subnet.SubnetId' --output text)"
  fi
  echo "$sid"
}

PUB_A="$(ensure_subnet ticketing-public-a 10.20.1.0/24 "${REGION}a")"
PUB_B="$(ensure_subnet ticketing-public-b 10.20.2.0/24 "${REGION}b")"
PRI_A="$(ensure_subnet ticketing-private-a 10.20.11.0/24 "${REGION}a")"
PRI_B="$(ensure_subnet ticketing-private-b 10.20.12.0/24 "${REGION}b")"

ensure_rt() {
  local name="$1" rtid
  rtid="$(aws ec2 describe-route-tables --region "$REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Name,Values=$name" \
    --query 'RouteTables[0].RouteTableId' --output text)"
  if [[ -z "$rtid" || "$rtid" == "None" ]]; then
    rtid="$(aws ec2 create-route-table --vpc-id "$VPC_ID" --region "$REGION" \
      --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=$name},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
      --query 'RouteTable.RouteTableId' --output text)"
  fi
  echo "$rtid"
}

RT_PUB="$(ensure_rt ticketing-public-rt)"
RT_PRI="$(ensure_rt ticketing-private-rt)"
aws ec2 create-route --route-table-id "$RT_PUB" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID" --region "$REGION" >/dev/null 2>&1 || true
for s in "$PUB_A" "$PUB_B"; do
  aws ec2 associate-route-table --subnet-id "$s" --route-table-id "$RT_PUB" --region "$REGION" >/dev/null 2>&1 || true
done
for s in "$PRI_A" "$PRI_B"; do
  aws ec2 associate-route-table --subnet-id "$s" --route-table-id "$RT_PRI" --region "$REGION" >/dev/null 2>&1 || true
done

VPCE_ID="$(aws ec2 describe-vpc-endpoints --region "$REGION" \
  --filters "Name=vpc-id,Values=$VPC_ID" "Name=service-name,Values=com.amazonaws.${REGION}.dynamodb" \
  --query 'VpcEndpoints[0].VpcEndpointId' --output text)"
if [[ -z "$VPCE_ID" || "$VPCE_ID" == "None" ]]; then
  VPCE_ID="$(aws ec2 create-vpc-endpoint --vpc-id "$VPC_ID" --service-name "com.amazonaws.${REGION}.dynamodb" \
    --route-table-ids "$RT_PRI" "$RT_PUB" --region "$REGION" \
    --tag-specifications "ResourceType=vpc-endpoint,Tags=[{Key=Name,Value=ticketing-ddb-endpoint},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
    --query 'VpcEndpoint.VpcEndpointId' --output text)"
  echo "[VPCE] Created DynamoDB Gateway Endpoint $VPCE_ID (\$0)"
fi

ensure_sg() {
  local name="$1" desc="$2" sgid
  sgid="$(aws ec2 describe-security-groups --region "$REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=group-name,Values=$name" \
    --query 'SecurityGroups[0].GroupId' --output text)"
  if [[ -z "$sgid" || "$sgid" == "None" ]]; then
    sgid="$(aws ec2 create-security-group --group-name "$name" --description "$desc" --vpc-id "$VPC_ID" --region "$REGION" \
      --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=$name},{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]" \
      --query 'GroupId' --output text)"
  fi
  echo "$sgid"
}

SG_LAMBDA="$(ensure_sg ticketing-lambda-sg 'SG for Ticketing Lambdas')"
SG_CACHE="$(ensure_sg ticketing-cache-sg 'SG for Ticketing ElastiCache')"
aws ec2 authorize-security-group-ingress --group-id "$SG_CACHE" --protocol tcp --port 6379 --source-group "$SG_LAMBDA" --region "$REGION" >/dev/null 2>&1 || true
echo "[VPC OK] VPC=$VPC_ID | PRI=($PRI_A,$PRI_B) | VPCE=$VPCE_ID | SG_LAMBDA=$SG_LAMBDA | SG_CACHE=$SG_CACHE"

# ------------------------------------------------------------------
# 2. S3 Bucket (Block Public Access ON + SSE-S3 + Tags)
# ------------------------------------------------------------------
echo "--- [2/7] S3 Artifact Bucket ---"
BUCKET="atomic-ticketing-${ACCOUNT_ID}-${REGION}"
if ! aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null 2>&1; then
  if [[ "$REGION" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
  else
    aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
      --create-bucket-configuration "LocationConstraint=$REGION" >/dev/null
  fi
fi
aws s3api put-public-access-block --bucket "$BUCKET" --region "$REGION" \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
aws s3api put-bucket-encryption --bucket "$BUCKET" --region "$REGION" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-bucket-tagging --bucket "$BUCKET" --region "$REGION" \
  --tagging "TagSet=[{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]"
echo "[S3 OK] $BUCKET (BlockPublicAccess=ON, SSE-S3)"

# ------------------------------------------------------------------
# 3. DynamoDB (PAY_PER_REQUEST), SQS FIFO + DLQ, SNS Standard, Cache Subnet Group
# ------------------------------------------------------------------
echo "--- [3/7] Core Data, Queue & Notification Services ---"
create_ddb_table() {
  local table_name="$1"; shift
  if ! aws dynamodb describe-table --table-name "$table_name" --region "$REGION" >/dev/null 2>&1; then
    aws dynamodb create-table --table-name "$table_name" "$@" \
      --billing-mode PAY_PER_REQUEST \
      --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" \
      --region "$REGION" >/dev/null
    aws dynamodb wait table-exists --table-name "$table_name" --region "$REGION"
    echo "[DynamoDB] Created $table_name (PAY_PER_REQUEST)"
  else
    echo "[DynamoDB] Reusing $table_name"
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

DLQ_URL="$(aws sqs get-queue-url --queue-name "ticketing-purchase-dlq.fifo" --region "$REGION" --query QueueUrl --output text 2>/dev/null || true)"
if [[ -z "$DLQ_URL" || "$DLQ_URL" == "None" ]]; then
  DLQ_URL="$(aws sqs create-queue --queue-name "ticketing-purchase-dlq.fifo" \
    --attributes '{"FifoQueue":"true","ContentBasedDeduplication":"false","MessageRetentionPeriod":"345600"}' \
    --tags "Project=$PROJECT,Owner=$OWNER" --region "$REGION" --query QueueUrl --output text)"
fi
DLQ_ARN="$(aws sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn \
  --region "$REGION" --query Attributes.QueueArn --output text)"

QUEUE_URL="$(aws sqs get-queue-url --queue-name "ticketing-purchase.fifo" --region "$REGION" --query QueueUrl --output text 2>/dev/null || true)"
if [[ -z "$QUEUE_URL" || "$QUEUE_URL" == "None" ]]; then
  QUEUE_ATTRS="$(printf '{"FifoQueue":"true","ContentBasedDeduplication":"false","VisibilityTimeout":"60","RedrivePolicy":"{\\"deadLetterTargetArn\\":\\"%s\\",\\"maxReceiveCount\\":\\"3\\"}"}' "$DLQ_ARN")"
  QUEUE_URL="$(aws sqs create-queue --queue-name "ticketing-purchase.fifo" \
    --attributes "$QUEUE_ATTRS" --tags "Project=$PROJECT,Owner=$OWNER" \
    --region "$REGION" --query QueueUrl --output text)"
fi
QUEUE_ARN="$(aws sqs get-queue-attributes --queue-url "$QUEUE_URL" --attribute-names QueueArn \
  --region "$REGION" --query Attributes.QueueArn --output text)"
echo "[SQS OK] Queue=$QUEUE_URL | DLQ=$DLQ_URL"

SNS_TOPIC_ARN="$(aws sns create-topic --name "ticketing-confirmations" \
  --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" \
  --region "$REGION" --query TopicArn --output text)"
echo "[SNS OK] Topic=$SNS_TOPIC_ARN"
if [[ -n "$DEMO_EMAIL" ]]; then
  aws sns subscribe --topic-arn "$SNS_TOPIC_ARN" --protocol email \
    --notification-endpoint "$DEMO_EMAIL" --region "$REGION" >/dev/null
  echo "[SNS] Confirmation email sent to $DEMO_EMAIL (check inbox to confirm)."
fi

if ! aws elasticache describe-cache-subnet-groups --cache-subnet-group-name "ticketing-cache-subnets" --region "$REGION" >/dev/null 2>&1; then
  aws elasticache create-cache-subnet-group \
    --cache-subnet-group-name "ticketing-cache-subnets" \
    --cache-subnet-group-description "Private subnets for HighLoadTicketing Redis cache" \
    --subnet-ids "$PRI_A" "$PRI_B" \
    --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" \
    --region "$REGION" >/dev/null
fi
echo "[ElastiCache] Subnet group ticketing-cache-subnets ready (Redis cluster NOT started -> \$0)."

# ------------------------------------------------------------------
# 4. Deploy All 4 Lambdas (LabRole, JSON env vars, Total Concurrency <= 10)
# ------------------------------------------------------------------
echo "--- [4/7] Deploying 4 Lambdas (Total Reserved Concurrency = ${TOTAL_RC}/10) ---"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf -- "$WORK_DIR"' EXIT
(cd "$REPO_ROOT/src/ticket_worker" && zip -qr "$WORK_DIR/worker.zip" lambda_function.py)
(cd "$REPO_ROOT/src/availability" && zip -qr "$WORK_DIR/avail.zip" lambda_function.py)
(cd "$REPO_ROOT/src/purchase_lambda" && zip -qr "$WORK_DIR/purchase.zip" lambda_function.py)
(cd "$REPO_ROOT/src/order_query_lambda" && zip -qr "$WORK_DIR/query.zip" lambda_function.py)

deploy_fn() {
  local name="$1" zip_path="$2" timeout="$3" env_json="$4" rc="$5" vpc_cfg="${6:-}"
  if aws lambda get-function --function-name "$name" --region "$REGION" >/dev/null 2>&1; then
    aws lambda update-function-code --function-name "$name" --zip-file "fileb://$zip_path" --region "$REGION" >/dev/null
    aws lambda wait function-updated-v2 --function-name "$name" --region "$REGION"
    if [[ -n "$vpc_cfg" ]]; then
      aws lambda update-function-configuration --function-name "$name" --role "$LAB_ROLE_ARN" \
        --runtime python3.12 --handler lambda_function.lambda_handler --timeout "$timeout" --memory-size 256 \
        --environment "$env_json" --vpc-config "$vpc_cfg" --region "$REGION" >/dev/null
    else
      aws lambda update-function-configuration --function-name "$name" --role "$LAB_ROLE_ARN" \
        --runtime python3.12 --handler lambda_function.lambda_handler --timeout "$timeout" --memory-size 256 \
        --environment "$env_json" --region "$REGION" >/dev/null
    fi
    aws lambda wait function-updated-v2 --function-name "$name" --region "$REGION"
  else
    if [[ -n "$vpc_cfg" ]]; then
      aws lambda create-function --function-name "$name" --runtime python3.12 --role "$LAB_ROLE_ARN" \
        --handler lambda_function.lambda_handler --zip-file "fileb://$zip_path" \
        --timeout "$timeout" --memory-size 256 --environment "$env_json" --vpc-config "$vpc_cfg" \
        --tags "Project=$PROJECT,Owner=$OWNER" --region "$REGION" >/dev/null
    else
      aws lambda create-function --function-name "$name" --runtime python3.12 --role "$LAB_ROLE_ARN" \
        --handler lambda_function.lambda_handler --zip-file "fileb://$zip_path" \
        --timeout "$timeout" --memory-size 256 --environment "$env_json" \
        --tags "Project=$PROJECT,Owner=$OWNER" --region "$REGION" >/dev/null
    fi
    aws lambda wait function-active-v2 --function-name "$name" --region "$REGION"
  fi
  aws lambda put-function-concurrency --function-name "$name" --reserved-concurrent-executions "$rc" --region "$REGION" >/dev/null
  echo "[Lambda OK] $name (ReservedConcurrency=$rc)"
}

deploy_fn "ticketing-ticket-worker" "$WORK_DIR/worker.zip" 30 \
  "$(printf '{"Variables":{"EVENTS_TABLE":"ticketing-events","TICKETS_TABLE":"ticketing-tickets","ORDERS_TABLE":"ticketing-orders","SNS_TOPIC_ARN":"%s"}}' "$SNS_TOPIC_ARN")" \
  "$WORKER_RC"

deploy_fn "ticketing-availability" "$WORK_DIR/avail.zip" 15 \
  '{"Variables":{"EVENTS_TABLE":"ticketing-events","REDIS_HOST":"","REDIS_PORT":"6379","CACHE_TTL_SECONDS":"15"}}' \
  "$AVAIL_RC" "SubnetIds=${PRI_A},${PRI_B},SecurityGroupIds=${SG_LAMBDA}"

deploy_fn "ticketing-sv2-purchase" "$WORK_DIR/purchase.zip" 15 \
  "$(printf '{"Variables":{"ORDERS_TABLE":"ticketing-orders","PURCHASE_QUEUE_URL":"%s"}}' "$QUEUE_URL")" \
  "$PURCHASE_RC"

deploy_fn "ticketing-sv2-order-query" "$WORK_DIR/query.zip" 15 \
  '{"Variables":{"ORDERS_TABLE":"ticketing-orders"}}' \
  "$QUERY_RC"

# SQS FIFO Event Source Mapping on Worker (ensure Enabled)
ESM_UUID="$(aws lambda list-event-source-mappings --function-name "ticketing-ticket-worker" \
  --event-source-arn "$QUEUE_ARN" --region "$REGION" --query 'EventSourceMappings[0].UUID' --output text)"
if [[ -z "$ESM_UUID" || "$ESM_UUID" == "None" ]]; then
  aws lambda create-event-source-mapping --function-name "ticketing-ticket-worker" \
    --event-source-arn "$QUEUE_ARN" --batch-size 1 \
    --function-response-types ReportBatchItemFailures \
    --scaling-config "MaximumConcurrency=${WORKER_RC}" --region "$REGION" >/dev/null
  echo "[Trigger] Created SQS FIFO trigger (BatchSize=1, MaxConcurrency=$WORKER_RC)"
else
  aws lambda update-event-source-mapping --uuid "$ESM_UUID" --enabled --region "$REGION" >/dev/null
  echo "[Trigger] Re-enabled SQS FIFO trigger ($ESM_UUID)"
fi

# ------------------------------------------------------------------
# 5. HTTP API Gateway (All 3 Routes Locked to AWS_IAM by default)
# ------------------------------------------------------------------
echo "--- [5/7] HTTP API Gateway (Secure Default: AWS_IAM, 5/5 Throttle) ---"
API_ID="$(aws apigatewayv2 get-apis --region "$REGION" \
  --query "Items[?Name=='$API_NAME' && ProtocolType=='HTTP'].ApiId | [0]" --output text)"
if [[ -z "$API_ID" || "$API_ID" == "None" ]]; then
  API_ID="$(aws apigatewayv2 create-api --name "$API_NAME" --protocol-type HTTP \
    --tags "Project=$PROJECT,Owner=$OWNER" --region "$REGION" --query ApiId --output text)"
fi

configure_route() {
  local fn_name="$1" method="$2" path="$3" perm_path="$4" label="$5"
  local fn_arn="arn:aws:lambda:${REGION}:${ACCOUNT_ID}:function:${fn_name}"
  local sid="w4-${API_ID}-${STAGE_NAME}-${label}"
  local src="arn:aws:execute-api:${REGION}:${ACCOUNT_ID}:${API_ID}/${STAGE_NAME}/${method}${perm_path}"
  aws lambda add-permission --function-name "$fn_arn" --statement-id "$sid" \
    --action lambda:InvokeFunction --principal apigateway.amazonaws.com \
    --source-arn "$src" --region "$REGION" >/dev/null 2>&1 || true

  local int_id
  int_id="$(aws apigatewayv2 get-integrations --api-id "$API_ID" --region "$REGION" \
    --query "Items[?IntegrationUri=='$fn_arn' && IntegrationType=='AWS_PROXY' && PayloadFormatVersion=='2.0'].IntegrationId | [0]" --output text)"
  if [[ -z "$int_id" || "$int_id" == "None" ]]; then
    int_id="$(aws apigatewayv2 create-integration --api-id "$API_ID" --integration-type AWS_PROXY \
      --integration-uri "$fn_arn" --payload-format-version 2.0 --region "$REGION" --query IntegrationId --output text)"
  fi

  local rkey="$method $path"
  local rid
  rid="$(aws apigatewayv2 get-routes --api-id "$API_ID" --region "$REGION" \
    --query "Items[?RouteKey=='$rkey'].RouteId | [0]" --output text)"
  if [[ -z "$rid" || "$rid" == "None" ]]; then
    aws apigatewayv2 create-route --api-id "$API_ID" --route-key "$rkey" \
      --target "integrations/$int_id" --authorization-type AWS_IAM --region "$REGION" >/dev/null
  else
    aws apigatewayv2 update-route --api-id "$API_ID" --route-id "$rid" \
      --target "integrations/$int_id" --authorization-type AWS_IAM --region "$REGION" >/dev/null
  fi
}

configure_route "ticketing-sv2-purchase" POST "/purchases" "/purchases" "purchase"
configure_route "ticketing-sv2-order-query" GET "/purchases/{orderId}" "/purchases/*" "order-query"
configure_route "ticketing-availability" GET "/events/{eventId}/availability" "/events/*/availability" "availability"

if [[ "$(aws apigatewayv2 get-stages --api-id "$API_ID" --region "$REGION" --query "Items[?StageName=='$STAGE_NAME'].StageName | [0]" --output text)" == "$STAGE_NAME" ]]; then
  aws apigatewayv2 update-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" --auto-deploy \
    --default-route-settings "ThrottlingBurstLimit=5,ThrottlingRateLimit=5" --region "$REGION" >/dev/null
else
  aws apigatewayv2 create-stage --api-id "$API_ID" --stage-name "$STAGE_NAME" --auto-deploy \
    --default-route-settings "ThrottlingBurstLimit=5,ThrottlingRateLimit=5" --region "$REGION" >/dev/null
fi
ENDPOINT="$(aws apigatewayv2 get-api --api-id "$API_ID" --region "$REGION" --query ApiEndpoint --output text)"
echo "[API GW OK] ApiId=$API_ID | BaseURL=${ENDPOINT}/${STAGE_NAME} | Auth=AWS_IAM (3/3)"

# ------------------------------------------------------------------
# 6. CloudWatch Dashboard & 3 Free-Tier Alarms
# ------------------------------------------------------------------
echo "--- [6/7] CloudWatch Dashboard & 3 Alarms (Free Tier) ---"
cat > "$WORK_DIR/cw_dashboard.json" <<JSON
{
  "widgets": [
    {
      "type": "metric", "x": 0, "y": 0, "width": 12, "height": 6,
      "properties": {
        "title": "Lambda Invocations, Errors & Throttles (4 Functions)",
        "region": "${REGION}", "stat": "Sum", "period": 60,
        "metrics": [
          ["AWS/Lambda", "Invocations", "FunctionName", "ticketing-sv2-purchase"],
          [".", "Errors", ".", "ticketing-sv2-purchase"],
          [".", "Throttles", ".", "ticketing-sv2-purchase"],
          [".", "Invocations", ".", "ticketing-ticket-worker"],
          [".", "Errors", ".", "ticketing-ticket-worker"],
          [".", "Throttles", ".", "ticketing-ticket-worker"],
          [".", "Invocations", ".", "ticketing-sv2-order-query"],
          [".", "Invocations", ".", "ticketing-availability"]
        ]
      }
    },
    {
      "type": "metric", "x": 12, "y": 0, "width": 12, "height": 6,
      "properties": {
        "title": "Lambda Duration (ms) - Average & p95",
        "region": "${REGION}", "period": 60,
        "metrics": [
          ["AWS/Lambda", "Duration", "FunctionName", "ticketing-sv2-purchase", {"stat": "Average"}],
          [".", "Duration", ".", "ticketing-sv2-purchase", {"stat": "p95"}],
          [".", "Duration", ".", "ticketing-ticket-worker", {"stat": "Average"}],
          [".", "Duration", ".", "ticketing-ticket-worker", {"stat": "p95"}]
        ]
      }
    },
    {
      "type": "metric", "x": 0, "y": 6, "width": 12, "height": 6,
      "properties": {
        "title": "SQS FIFO Queue & DLQ Depth",
        "region": "${REGION}", "stat": "Maximum", "period": 60,
        "metrics": [
          ["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", "ticketing-purchase.fifo"],
          [".", "ApproximateNumberOfMessagesNotVisible", ".", "ticketing-purchase.fifo"],
          [".", "ApproximateNumberOfMessagesVisible", ".", "ticketing-purchase-dlq.fifo"]
        ]
      }
    },
    {
      "type": "metric", "x": 12, "y": 6, "width": 12, "height": 6,
      "properties": {
        "title": "DynamoDB Consumed Capacity & Throttles",
        "region": "${REGION}", "stat": "Sum", "period": 60,
        "metrics": [
          ["AWS/DynamoDB", "ConsumedWriteCapacityUnits", "TableName", "ticketing-orders"],
          [".", "ConsumedWriteCapacityUnits", ".", "ticketing-tickets"],
          [".", "ConsumedWriteCapacityUnits", ".", "ticketing-events"],
          [".", "ThrottledRequests", ".", "ticketing-tickets"]
        ]
      }
    }
  ]
}
JSON

aws cloudwatch put-dashboard --dashboard-name "HighLoadTicketing-Dashboard" \
  --dashboard-body "file://$WORK_DIR/cw_dashboard.json" --region "$REGION" >/dev/null

aws cloudwatch put-metric-alarm --alarm-name "HighLoadTicketing-DLQ-NotEmpty" \
  --alarm-description "Alert when any message enters ticketing-purchase-dlq.fifo" \
  --namespace "AWS/SQS" --metric-name "ApproximateNumberOfMessagesVisible" \
  --dimensions Name=QueueName,Value=ticketing-purchase-dlq.fifo \
  --statistic Maximum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold --treat-missing-data notBreaching \
  --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" --region "$REGION"

aws cloudwatch put-metric-alarm --alarm-name "HighLoadTicketing-Worker-Errors" \
  --alarm-description "Alert when ticketing-ticket-worker reports Lambda errors" \
  --namespace "AWS/Lambda" --metric-name "Errors" \
  --dimensions Name=FunctionName,Value=ticketing-ticket-worker \
  --statistic Sum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold --treat-missing-data notBreaching \
  --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" --region "$REGION"

aws cloudwatch put-metric-alarm --alarm-name "HighLoadTicketing-Worker-Throttles" \
  --alarm-description "Alert when ticketing-ticket-worker is throttled" \
  --namespace "AWS/Lambda" --metric-name "Throttles" \
  --dimensions Name=FunctionName,Value=ticketing-ticket-worker \
  --statistic Sum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold --treat-missing-data notBreaching \
  --tags "Key=Project,Value=$PROJECT" "Key=Owner,Value=$OWNER" --region "$REGION"

echo "--- [7/7] Final Summary ---"
echo "Account ID   : $ACCOUNT_ID"
echo "Region       : $REGION"
echo "VPC / VPCE   : $VPC_ID / $VPCE_ID"
echo "S3 Bucket    : $BUCKET"
echo "API Endpoint : ${ENDPOINT}/${STAGE_NAME} (ApiId=${API_ID}, Auth=AWS_IAM)"
echo "Concurrency  : Purchase=${PURCHASE_RC}, Worker=${WORKER_RC}, Query=${QUERY_RC}, Avail=${AVAIL_RC} (Total=${TOTAL_RC}/10)"
echo "=== BOOTSTRAP COMPLETE (\$0 idle cost) ==="
