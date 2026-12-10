#!/usr/bin/env bash
# Week 1 - Verification & Cleanup Check (SV1 - 24110178)
export AWS_PAGER=""
REGION="us-east-1"

date
aws sts get-caller-identity --region "$REGION"
aws iam get-role --role-name LabRole --query "Role.[RoleName,Arn]" --output table
aws iam list-attached-role-policies --role-name LabRole --output table
aws iam get-instance-profile --instance-profile-name LabInstanceProfile --query "InstanceProfile.[InstanceProfileName,Arn]" --output table
aws lambda get-account-settings --region "$REGION"

# Verify tagged resources & zero paid compute running
aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=HighLoadTicketing --query "ResourceTagMappingList[*].[ResourceARN]" --output table --region "$REGION"
# Kiểm tra đồng thời Project và Owner. Lưu ảnh kết quả lần chạy này trước khi báo cáo đã xác minh cả hai tag.
aws resourcegroupstaggingapi get-resources --tag-filters Key=Project,Values=HighLoadTicketing Key=Owner,Values=24110178 --query "ResourceTagMappingList[*].[ResourceARN]" --output table --region "$REGION"
aws ec2 describe-instances --filters "Name=instance-state-name,Values=running" --query "Reservations[*].Instances[*].[InstanceId,State.Name]" --output table --region "$REGION"
aws ec2 describe-nat-gateways --filter "Name=state,Values=available,pending" --query "NatGateways[*].[NatGatewayId,State]" --output table --region "$REGION"
aws elasticache describe-cache-clusters --query "CacheClusters[*].[CacheClusterId,CacheClusterStatus]" --output table --region "$REGION"
