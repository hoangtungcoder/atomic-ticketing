#!/usr/bin/env bash
# Week 1 - Session 3: Foundation Infrastructure Setup (SV1 - 24110178)
# Region: us-east-1 | Tags: Project=HighLoadTicketing, Owner=24110178
set -euo pipefail

export AWS_PAGER=""
REGION="us-east-1"

# 1. Create VPC (10.20.0.0/16) with DNS support & hostnames
VPC_ID=$(aws ec2 create-vpc --cidr-block 10.20.0.0/16 --region "$REGION" \
  --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=ticketing-vpc},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "Vpc.VpcId" --output text)
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-support --region "$REGION"
aws ec2 modify-vpc-attribute --vpc-id "$VPC_ID" --enable-dns-hostnames --region "$REGION"

# 2. Create & attach Internet Gateway
IGW_ID=$(aws ec2 create-internet-gateway --region "$REGION" \
  --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=ticketing-igw},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "InternetGateway.InternetGatewayId" --output text)
aws ec2 attach-internet-gateway --vpc-id "$VPC_ID" --internet-gateway-id "$IGW_ID" --region "$REGION"

# 3. Create 2 Public Subnets & 2 Private Subnets across us-east-1a / us-east-1b
PUB_A=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.1.0/24 --availability-zone us-east-1a --region "$REGION" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=ticketing-public-a},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "Subnet.SubnetId" --output text)
PUB_B=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.2.0/24 --availability-zone us-east-1b --region "$REGION" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=ticketing-public-b},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "Subnet.SubnetId" --output text)
PRI_A=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.11.0/24 --availability-zone us-east-1a --region "$REGION" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=ticketing-private-a},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "Subnet.SubnetId" --output text)
PRI_B=$(aws ec2 create-subnet --vpc-id "$VPC_ID" --cidr-block 10.20.12.0/24 --availability-zone us-east-1b --region "$REGION" \
  --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=ticketing-private-b},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "Subnet.SubnetId" --output text)

# 4. Create Route Tables (Public -> IGW, Private -> Local + DynamoDB Endpoint)
RT_PUB=$(aws ec2 create-route-table --vpc-id "$VPC_ID" --region "$REGION" \
  --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=ticketing-public-rt},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "RouteTable.RouteTableId" --output text)
aws ec2 create-route --route-table-id "$RT_PUB" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW_ID" --region "$REGION"
aws ec2 associate-route-table --subnet-id "$PUB_A" --route-table-id "$RT_PUB" --region "$REGION"
aws ec2 associate-route-table --subnet-id "$PUB_B" --route-table-id "$RT_PUB" --region "$REGION"

RT_PRI=$(aws ec2 create-route-table --vpc-id "$VPC_ID" --region "$REGION" \
  --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=ticketing-private-rt},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "RouteTable.RouteTableId" --output text)
aws ec2 associate-route-table --subnet-id "$PRI_A" --route-table-id "$RT_PRI" --region "$REGION"
aws ec2 associate-route-table --subnet-id "$PRI_B" --route-table-id "$RT_PRI" --region "$REGION"

# 5. Create DynamoDB VPC Gateway Endpoint ($0/hour)
aws ec2 create-vpc-endpoint --vpc-id "$VPC_ID" --service-name com.amazonaws.us-east-1.dynamodb \
  --route-table-ids "$RT_PRI" "$RT_PUB" --region "$REGION" \
  --tag-specifications "ResourceType=vpc-endpoint,Tags=[{Key=Name,Value=ticketing-ddb-endpoint},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]"

# 6. Create Security Groups (Lambda SG & ElastiCache SG allowing TCP 6379 only from Lambda SG)
SG_LAMBDA=$(aws ec2 create-security-group --group-name ticketing-lambda-sg --description "SG for Ticketing Lambdas" \
  --vpc-id "$VPC_ID" --region "$REGION" \
  --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=ticketing-lambda-sg},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "GroupId" --output text)
SG_CACHE=$(aws ec2 create-security-group --group-name ticketing-cache-sg --description "SG for Ticketing ElastiCache" \
  --vpc-id "$VPC_ID" --region "$REGION" \
  --tag-specifications "ResourceType=security-group,Tags=[{Key=Name,Value=ticketing-cache-sg},{Key=Project,Value=HighLoadTicketing},{Key=Owner,Value=24110178}]" \
  --query "GroupId" --output text)
aws ec2 authorize-security-group-ingress --group-id "$SG_CACHE" --protocol tcp --port 6379 --source-group "$SG_LAMBDA" --region "$REGION"

echo "VPC=$VPC_ID | IGW=$IGW_ID | SG_LAMBDA=$SG_LAMBDA | SG_CACHE=$SG_CACHE"
