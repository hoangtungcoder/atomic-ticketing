#!/usr/bin/env bash
# Week 3 - Update ticketing-ticket-worker with TC04 transient-error hook & ensure SQS trigger is Enabled.
set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
WORKER_FN="ticketing-ticket-worker"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
[[ "$account_id" == "$EXPECTED_ACCOUNT" ]] || { echo "Wrong account: $account_id" >&2; exit 1; }

echo "UTC time: $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
mkdir -p /tmp/ticketing_w3
(cd src/ticket_worker && zip -qr /tmp/ticketing_w3/ticket_worker.zip lambda_function.py)

echo "[Lambda] Updating $WORKER_FN code..."
aws lambda update-function-code \
  --function-name "$WORKER_FN" \
  --zip-file fileb:///tmp/ticketing_w3/ticket_worker.zip \
  --region "$REGION" >/dev/null
aws lambda wait function-updated-v2 --function-name "$WORKER_FN" --region "$REGION"

# Ensure SQS FIFO trigger is Enabled
UUID="$(aws lambda list-event-source-mappings --function-name "$WORKER_FN" --region "$REGION" --query 'EventSourceMappings[0].UUID' --output text)"
STATE="$(aws lambda list-event-source-mappings --function-name "$WORKER_FN" --region "$REGION" --query 'EventSourceMappings[0].State' --output text)"
if [[ "$STATE" != "Enabled" ]]; then
  echo "[Lambda] Re-enabling SQS FIFO trigger ($UUID)..."
  aws lambda update-event-source-mapping --uuid "$UUID" --enabled --region "$REGION" >/dev/null
  sleep 5
fi
aws lambda list-event-source-mappings --function-name "$WORKER_FN" --region "$REGION" \
  --query 'EventSourceMappings[*].[UUID,State,BatchSize]' --output table

echo "=== DONE: Worker updated & SQS trigger Enabled ==="
