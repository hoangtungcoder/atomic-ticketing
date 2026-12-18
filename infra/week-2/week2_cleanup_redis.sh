#!/usr/bin/env bash
# Week 2 - Delete temporary ElastiCache Redis cluster after testing to preserve $100 Learner Lab budget.

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
CLUSTER_ID="ticketing-redis"

echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"

if aws elasticache describe-cache-clusters --cache-cluster-id "$CLUSTER_ID" --region "$REGION" >/dev/null 2>&1; then
  echo "[Cleanup] Deleting ElastiCache cluster $CLUSTER_ID..."
  aws elasticache delete-cache-cluster --cache-cluster-id "$CLUSTER_ID" --region "$REGION" >/dev/null
  echo "[Cleanup] Delete initiated. Checking running compute/cache resources..."
else
  echo "[Cleanup] Cluster $CLUSTER_ID does not exist (already clean)."
fi

echo "--- Running EC2 instances ---"
aws ec2 describe-instances --filters "Name=instance-state-name,Values=running" \
  --query "Reservations[*].Instances[*].[InstanceId,State.Name]" --output table --region "$REGION"

echo "--- Active NAT Gateways ---"
aws ec2 describe-nat-gateways --filter "Name=state,Values=available,pending" \
  --query "NatGateways[*].[NatGatewayId,State]" --output table --region "$REGION"

echo "--- ElastiCache Clusters ---"
aws elasticache describe-cache-clusters \
  --query "CacheClusters[*].[CacheClusterId,CacheClusterStatus]" --output table --region "$REGION"
