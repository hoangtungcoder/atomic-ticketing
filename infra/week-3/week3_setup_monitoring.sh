#!/usr/bin/env bash
# Week 3 - CloudWatch Dashboard & Alarms for High-Load Event Ticketing System
# Account: 764619658840 | Region: us-east-1 | Tags: Project=HighLoadTicketing, Owner=24110178

set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
EXPECTED_ACCOUNT="764619658840"
PROJECT="HighLoadTicketing"
OWNER="24110178"
DASHBOARD_NAME="HighLoadTicketing-Dashboard"

account_id="$(aws sts get-caller-identity --query Account --output text --region "$REGION")"
if [[ "$account_id" != "$EXPECTED_ACCOUNT" ]]; then
  echo "ERROR: Wrong AWS account: $account_id (expected $EXPECTED_ACCOUNT)." >&2
  exit 1
fi

echo "=== Week 3 CloudWatch Monitoring & Alarms Setup ==="
echo "UTC time : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
echo "Account  : $account_id | Region: $REGION"

SNS_TOPIC_ARN="$(aws sns list-topics --region "$REGION" \
  --query "Topics[?ends_with(TopicArn, ':ticketing-confirmations')].TopicArn | [0]" --output text)"
echo "SNS Topic: $SNS_TOPIC_ARN"

# 1. Create / Update CloudWatch Dashboard
cat > /tmp/cw_dashboard.json <<'JSON'
{
  "widgets": [
    {
      "type": "metric",
      "x": 0, "y": 0, "width": 12, "height": 6,
      "properties": {
        "title": "Lambda Invocations & Errors (4 Functions)",
        "region": "us-east-1",
        "stat": "Sum",
        "period": 60,
        "metrics": [
          ["AWS/Lambda", "Invocations", "FunctionName", "ticketing-sv2-purchase"],
          [".", "Invocations", ".", "ticketing-ticket-worker"],
          [".", "Invocations", ".", "ticketing-sv2-order-query"],
          [".", "Invocations", ".", "ticketing-availability"],
          [".", "Errors", ".", "ticketing-ticket-worker"],
          [".", "Throttles", ".", "ticketing-ticket-worker"]
        ]
      }
    },
    {
      "type": "metric",
      "x": 12, "y": 0, "width": 12, "height": 6,
      "properties": {
        "title": "Lambda Duration (ms) - Average & p95",
        "region": "us-east-1",
        "period": 60,
        "metrics": [
          ["AWS/Lambda", "Duration", "FunctionName", "ticketing-sv2-purchase", {"stat": "Average"}],
          [".", "Duration", ".", "ticketing-ticket-worker", {"stat": "Average"}],
          [".", "Duration", ".", "ticketing-availability", {"stat": "Average"}],
          [".", "Duration", ".", "ticketing-ticket-worker", {"stat": "p95"}]
        ]
      }
    },
    {
      "type": "metric",
      "x": 0, "y": 6, "width": 12, "height": 6,
      "properties": {
        "title": "SQS FIFO Queue & DLQ Depth",
        "region": "us-east-1",
        "stat": "Maximum",
        "period": 60,
        "metrics": [
          ["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", "ticketing-purchase.fifo"],
          [".", "ApproximateNumberOfMessagesNotVisible", ".", "ticketing-purchase.fifo"],
          [".", "ApproximateNumberOfMessagesVisible", ".", "ticketing-purchase-dlq.fifo"]
        ]
      }
    },
    {
      "type": "metric",
      "x": 12, "y": 6, "width": 12, "height": 6,
      "properties": {
        "title": "DynamoDB Consumed Capacity & Throttles",
        "region": "us-east-1",
        "stat": "Sum",
        "period": 60,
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

aws cloudwatch put-dashboard \
  --dashboard-name "$DASHBOARD_NAME" \
  --dashboard-body file:///tmp/cw_dashboard.json \
  --region "$REGION" >/dev/null
echo "[CloudWatch] Dashboard created/updated: $DASHBOARD_NAME"

# 2. Create 3 CloudWatch Alarms (DLQ > 0, Worker Errors > 0, Worker Throttles > 0)
aws cloudwatch put-metric-alarm \
  --alarm-name "HighLoadTicketing-DLQ-NotEmpty" \
  --alarm-description "Alert when any message enters ticketing-purchase-dlq.fifo (TC05)" \
  --namespace "AWS/SQS" \
  --metric-name "ApproximateNumberOfMessagesVisible" \
  --dimensions Name=QueueName,Value=ticketing-purchase-dlq.fifo \
  --statistic Maximum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold \
  --treat-missing-data notBreaching \
  --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
  --region "$REGION"

aws cloudwatch put-metric-alarm \
  --alarm-name "HighLoadTicketing-Worker-Errors" \
  --alarm-description "Alert when ticketing-ticket-worker reports Lambda errors (TC04/TC05)" \
  --namespace "AWS/Lambda" \
  --metric-name "Errors" \
  --dimensions Name=FunctionName,Value=ticketing-ticket-worker \
  --statistic Sum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold \
  --treat-missing-data notBreaching \
  --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
  --region "$REGION"

aws cloudwatch put-metric-alarm \
  --alarm-name "HighLoadTicketing-Worker-Throttles" \
  --alarm-description "Alert when ticketing-ticket-worker is throttled" \
  --namespace "AWS/Lambda" \
  --metric-name "Throttles" \
  --dimensions Name=FunctionName,Value=ticketing-ticket-worker \
  --statistic Sum --period 60 --evaluation-periods 1 \
  --threshold 0 --comparison-operator GreaterThanThreshold \
  --treat-missing-data notBreaching \
  --tags Key=Project,Value="$PROJECT" Key=Owner,Value="$OWNER" \
  --region "$REGION"

echo "[CloudWatch] Created 3 Alarms:"
aws cloudwatch describe-alarms \
  --alarm-name-prefix "HighLoadTicketing-" \
  --query "MetricAlarms[*].[AlarmName,StateValue,MetricName,Threshold]" \
  --output table --region "$REGION"

echo "=== DONE: CloudWatch Dashboard & Alarms Ready ==="
