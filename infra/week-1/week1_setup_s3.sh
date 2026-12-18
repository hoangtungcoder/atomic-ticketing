#!/usr/bin/env bash
# Week 1 - S3 foundation, SV2's assigned work. Run in the shared AWS Learner Lab account of SV1.
# OWNER follows the shared Learner Lab account holder (SV1); SV2 performed the S3 work.
# Usage: bash infra/week-1/week1_setup_s3.sh [globally-unique-bucket-name]

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
PROJECT="HighLoadTicketing"
OWNER="24110178"
BUCKET_NAME="${1:-atomic-ticketing-${EXPECTED_ACCOUNT}-${REGION}}"
created=false

if (( $# > 1 )); then
  echo "Usage: bash $0 [globally-unique-bucket-name]" >&2
  exit 2
fi

# Restrict the optional name to simple S3-compatible characters.
if [[ ! "$BUCKET_NAME" =~ ^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$ ]]; then
  echo "Invalid bucket name: $BUCKET_NAME" >&2
  exit 2
fi

command -v aws >/dev/null || { echo "AWS CLI is required." >&2; exit 1; }

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
if [[ "$account_id" != "$EXPECTED_ACCOUNT" ]]; then
  echo "Wrong AWS account: $account_id (expected $EXPECTED_ACCOUNT). No bucket created." >&2
  exit 1
fi

echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "Account: $account_id | Region: $REGION | Bucket: $BUCKET_NAME"

on_error() {
  if [[ "$created" == true ]]; then
    echo "Bucket $BUCKET_NAME was created but setup/verification did not finish. Inspect it before rerunning." >&2
  fi
}
trap on_error ERR

# ListBuckets returns only buckets owned by the current account.
owned_bucket="$(aws s3api list-buckets --query "Buckets[?Name=='${BUCKET_NAME}'].Name | [0]" --output text --region "$REGION")"
if [[ "$owned_bucket" == "$BUCKET_NAME" ]]; then
  echo "Bucket already belongs to this account; checking its configuration without changing it."
else
  # us-east-1 must not receive a LocationConstraint.
  aws s3api create-bucket --bucket "$BUCKET_NAME" --region "$REGION" >/dev/null
  created=true

  aws s3api put-bucket-tagging --bucket "$BUCKET_NAME" --region "$REGION" \
    --expected-bucket-owner "$EXPECTED_ACCOUNT" \
    --tagging "TagSet=[{Key=Project,Value=$PROJECT},{Key=Owner,Value=$OWNER}]"

  aws s3api put-public-access-block --bucket "$BUCKET_NAME" --region "$REGION" \
    --expected-bucket-owner "$EXPECTED_ACCOUNT" \
    --public-access-block-configuration \
    'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true'

  aws s3api put-bucket-encryption --bucket "$BUCKET_NAME" --region "$REGION" \
    --expected-bucket-owner "$EXPECTED_ACCOUNT" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
fi

location="$(aws s3api get-bucket-location --bucket "$BUCKET_NAME" --region "$REGION" \
  --expected-bucket-owner "$EXPECTED_ACCOUNT" --query LocationConstraint --output text)"
if [[ "$location" != "None" && "$location" != "$REGION" ]]; then
  echo "Bucket is in $location, not $REGION." >&2
  exit 1
fi

project_tag="$(aws s3api get-bucket-tagging --bucket "$BUCKET_NAME" --region "$REGION" \
  --expected-bucket-owner "$EXPECTED_ACCOUNT" --query 'TagSet[?Key==`Project`].Value | [0]' --output text)"
owner_tag="$(aws s3api get-bucket-tagging --bucket "$BUCKET_NAME" --region "$REGION" \
  --expected-bucket-owner "$EXPECTED_ACCOUNT" --query 'TagSet[?Key==`Owner`].Value | [0]' --output text)"
if [[ "$project_tag" != "$PROJECT" || "$owner_tag" != "$OWNER" ]]; then
  echo "Unexpected tags: Project=$project_tag, Owner=$owner_tag." >&2
  exit 1
fi

block_values="$(aws s3api get-public-access-block --bucket "$BUCKET_NAME" --region "$REGION" \
  --expected-bucket-owner "$EXPECTED_ACCOUNT" \
  --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,IgnorePublicAcls,BlockPublicPolicy,RestrictPublicBuckets]' \
  --output text)"
read -r block_acls ignore_acls block_policy restrict_buckets <<< "$block_values"
if [[ "${block_acls,,}" != true || "${ignore_acls,,}" != true || \
      "${block_policy,,}" != true || "${restrict_buckets,,}" != true ]]; then
  echo "Block Public Access is not fully enabled: $block_values" >&2
  exit 1
fi

encryption="$(aws s3api get-bucket-encryption --bucket "$BUCKET_NAME" --region "$REGION" \
  --expected-bucket-owner "$EXPECTED_ACCOUNT" \
  --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' \
  --output text)"
if [[ "$encryption" != "AES256" ]]; then
  echo "Unexpected default encryption: $encryption" >&2
  exit 1
fi

echo "Verified: us-east-1, Project=$project_tag, Owner=$owner_tag, Block Public Access=all true, SSE-S3=$encryption"
echo "Capture the console/CLI with Account ID, Region, and time for the Week 1 report."
