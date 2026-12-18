#!/usr/bin/env bash
# Week 2 - Create temporary ElastiCache Redis OSS cluster (cache.t4g.micro) for TC07 testing.
# IMPORTANT: Run infra/week-2/week2_cleanup_redis.sh right after capturing TC07 evidence to preserve Learner Lab budget!

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
PROJECT="HighLoadTicketing"
OWNER="24110178"
CLUSTER_ID="ticketing-redis"
SUBNET_GROUP="ticketing-cache-subnets"
CACHE_SG="sg-03ad2af5a001a5fc6"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
if [[ "$account_id" != "$EXPECTED_ACCOUNT" ]]; then
  echo "ERROR: Wrong AWS account: $account_id (expected $EXPECTED_ACCOUNT)." >&2
  exit 1
fi

echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

if aws elasticache describe-cache-clusters --cache-cluster-id "$CLUSTER_ID" --region "$REGION" >/dev/null 2>&1; then
  echo "[ElastiCache] Cluster $CLUSTER_ID already exists."
else
  echo "[ElastiCache] Creating single-node Redis OSS cluster $CLUSTER_ID (cache.t4g.micro)..."
  aws elasticache create-cache-cluster \
    --cache-cluster-id "$CLUSTER_ID" \
    --engine redis \
    --cache-node-type cache.t4g.micro \
    --num-cache-nodes 1 \
    --port 6379 \
    --cache-subnet-group-name "$SUBNET_GROUP" \
    --security-group-ids "$CACHE_SG" \
    --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
    --region "$REGION" >/dev/null
fi

echo "[ElastiCache] Waiting for $CLUSTER_ID to become available (usually 3-5 minutes)..."
aws elasticache wait cache-cluster-available --cache-cluster-id "$CLUSTER_ID" --region "$REGION"

REDIS_HOST="$(aws elasticache describe-cache-clusters \
  --cache-cluster-id "$CLUSTER_ID" \
  --show-cache-node-info \
  --region "$REGION" \
  --query 'CacheClusters[0].CacheNodes[0].Endpoint.Address' --output text)"

echo ""
echo "=== ElastiCache Redis READY ==="
echo "REDIS_HOST=$REDIS_HOST"
echo "REDIS_PORT=6379"
echo "Remember to run: bash infra/week-2/week2_cleanup_redis.sh after TC07 testing!"
