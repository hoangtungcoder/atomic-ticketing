#!/usr/bin/env bash
set -euo pipefail
export AWS_PAGER=""

usage() {
  cat <<'EOF'
Usage: bash infra/week-2/week2_deploy_sv2_cloudshell.sh --iam|--public
  --iam     Require signed AWS requests to call the API.
  --public  Allow Postman calls without AWS credentials. Use only for the agreed test window.
Deploys the SV2 Lambdas and three HTTP API routes, then seeds a fresh two-ticket test event.
EOF
}

case "${1:-}" in
  --iam) authorization=AWS_IAM ;;
  --public) authorization=NONE ;;
  --help|-h) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
[[ "$#" == 1 ]] || { usage >&2; exit 2; }

region=us-east-1
expected_account=764619658840
role="arn:aws:iam::${expected_account}:role/LabRole"
orders_table=ticketing-orders
queue_name=ticketing-purchase.fifo
purchase_fn=ticketing-sv2-purchase
query_fn=ticketing-sv2-order-query
availability_fn=ticketing-availability
api_name=ticketing-sv2-week2
stage_name=week2
repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
purchase_dir="$repo_root/src/purchase_lambda"
query_dir="$repo_root/src/order_query_lambda"

aws_lab() { aws --region "$region" "$@"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }

for command in aws zip python3; do
  command -v "$command" >/dev/null || fail "Required command is missing: $command"
done
[[ -f "$purchase_dir/lambda_function.py" && -f "$query_dir/lambda_function.py" ]] ||
  fail "Keep infra/ and src/ in the same repository checkout. Both SV2 Lambda sources are required."

account="$(aws_lab sts get-caller-identity --query Account --output text)"
[[ "$account" == "$expected_account" ]] || fail "Wrong AWS account. Expected $expected_account."

for table in ticketing-events ticketing-tickets "$orders_table"; do
  aws_lab dynamodb describe-table --table-name "$table" >/dev/null
done
queue_url="$(aws_lab sqs get-queue-url --queue-name "$queue_name" --query QueueUrl --output text)"
availability_arn="$(aws_lab lambda get-function-configuration --function-name "$availability_fn" \
  --query FunctionArn --output text)"
aws_lab lambda get-function-configuration --function-name ticketing-ticket-worker >/dev/null

api_count="$(aws_lab apigatewayv2 get-apis --query \
  "length(Items[?Name=='$api_name' && ProtocolType=='HTTP'])" --output json)"
[[ "$api_count" == 0 || "$api_count" == 1 ]] || fail "Multiple HTTP APIs named $api_name. Resolve before deploying."

work_dir="$(mktemp -d)"
trap 'rm -f -- "$work_dir/purchase.zip" "$work_dir/query.zip" "$work_dir/seed.json"; rmdir -- "$work_dir"' EXIT
(cd "$purchase_dir" && zip -q "$work_dir/purchase.zip" lambda_function.py)
(cd "$query_dir" && zip -q "$work_dir/query.zip" lambda_function.py)

deploy_lambda() {
  local name="$1" package="$2" environment="$3" result
  if result="$(aws_lab lambda get-function-configuration --function-name "$name" 2>&1)"; then
    aws_lab lambda update-function-code --function-name "$name" --zip-file "fileb://$package" >/dev/null
    aws_lab lambda wait function-updated-v2 --function-name "$name"
    aws_lab lambda update-function-configuration --function-name "$name" \
      --role "$role" --runtime python3.12 --handler lambda_function.lambda_handler \
      --timeout 15 --memory-size 256 --environment "$environment" >/dev/null
    aws_lab lambda wait function-updated-v2 --function-name "$name"
  elif [[ "$result" == *ResourceNotFoundException* ]]; then
    aws_lab lambda create-function --function-name "$name" --runtime python3.12 \
      --role "$role" --handler lambda_function.lambda_handler --zip-file "fileb://$package" \
      --timeout 15 --memory-size 256 --environment "$environment" \
      --tags Project=HighLoadTicketing,Owner=24110374 >/dev/null
    aws_lab lambda wait function-active-v2 --function-name "$name"
  else
    fail "$result"
  fi
  aws_lab lambda put-function-concurrency --function-name "$name" --reserved-concurrent-executions 2 >/dev/null
}

printf 'Deploying SV2 Lambdas in %s. Reserved concurrency: 2 per function.\n' "$region"
deploy_lambda "$purchase_fn" "$work_dir/purchase.zip" \
  "Variables={ORDERS_TABLE=$orders_table,PURCHASE_QUEUE_URL=$queue_url}"
deploy_lambda "$query_fn" "$work_dir/query.zip" "Variables={ORDERS_TABLE=$orders_table}"

if [[ "$api_count" == 0 ]]; then
  api_id="$(aws_lab apigatewayv2 create-api --name "$api_name" --protocol-type HTTP \
    --tags Project=HighLoadTicketing,Owner=24110374 --query ApiId --output text)"
else
  api_id="$(aws_lab apigatewayv2 get-apis --query \
    "Items[?Name=='$api_name' && ProtocolType=='HTTP'].ApiId | [0]" --output text)"
fi

configure_route() {
  local function_arn="$1" method="$2" path="$3" permission_path="$4" label="$5"
  local route_key="$method $path" integration_id route_id result statement source
  statement="sv2-${api_id}-${label}"
  source="arn:aws:execute-api:${region}:${account}:${api_id}/${stage_name}/${method}${permission_path}"
  if ! result="$(aws_lab lambda add-permission --function-name "$function_arn" --statement-id "$statement" \
    --action lambda:InvokeFunction --principal apigateway.amazonaws.com --source-arn "$source" 2>&1)"; then
    [[ "$result" == *ResourceConflictException* ]] || fail "$result"
    aws_lab lambda get-policy --function-name "$function_arn" --query Policy --output text |
      python3 -c 'import json, sys
sid, source = sys.argv[1:]
if not any(s.get("Sid") == sid and s.get("Effect") == "Allow"
           and s.get("Action") == "lambda:InvokeFunction"
           and s.get("Principal") == {"Service": "apigateway.amazonaws.com"}
           and s.get("Condition", {}).get("ArnLike", {}).get("AWS:SourceArn") == source
           for s in json.load(sys.stdin).get("Statement", [])):
    sys.exit("Existing Lambda permission does not match the route: " + sid)' "$statement" "$source"
  fi

  integration_id="$(aws_lab apigatewayv2 get-integrations --api-id "$api_id" --query \
    "Items[?IntegrationUri=='$function_arn' && IntegrationType=='AWS_PROXY' && PayloadFormatVersion=='2.0'].IntegrationId | [0]" \
    --output text)"
  if [[ "$integration_id" == None || -z "$integration_id" ]]; then
    integration_id="$(aws_lab apigatewayv2 create-integration --api-id "$api_id" \
      --integration-type AWS_PROXY --integration-uri "$function_arn" --payload-format-version 2.0 \
      --query IntegrationId --output text)"
  fi

  route_id="$(aws_lab apigatewayv2 get-routes --api-id "$api_id" \
    --query "Items[?RouteKey=='$route_key'].RouteId | [0]" --output text)"
  if [[ "$route_id" == None || -z "$route_id" ]]; then
    aws_lab apigatewayv2 create-route --api-id "$api_id" --route-key "$route_key" \
      --target "integrations/$integration_id" --authorization-type "$authorization" >/dev/null
  else
    aws_lab apigatewayv2 update-route --api-id "$api_id" --route-id "$route_id" \
      --target "integrations/$integration_id" --authorization-type "$authorization" >/dev/null
  fi
}

configure_route "arn:aws:lambda:${region}:${account}:function:${purchase_fn}" POST /purchases /purchases purchase
configure_route "arn:aws:lambda:${region}:${account}:function:${query_fn}" GET '/purchases/{orderId}' '/purchases/*' order-query
configure_route "$availability_arn" GET '/events/{eventId}/availability' '/events/*/availability' availability

stage="$(aws_lab apigatewayv2 get-stages --api-id "$api_id" \
  --query "Items[?StageName=='$stage_name'].StageName | [0]" --output text)"
stage_settings='ThrottlingBurstLimit=5,ThrottlingRateLimit=5'
if [[ "$stage" == None || -z "$stage" ]]; then
  aws_lab apigatewayv2 create-stage --api-id "$api_id" --stage-name "$stage_name" \
    --auto-deploy --default-route-settings "$stage_settings" >/dev/null
else
  aws_lab apigatewayv2 update-stage --api-id "$api_id" --stage-name "$stage_name" \
    --auto-deploy --default-route-settings "$stage_settings" >/dev/null
fi

event_id="show-sv2-$(python3 -c 'from uuid import uuid4; print(uuid4().hex[:12])')"
python3 - "$event_id" > "$work_dir/seed.json" <<'PY'
import json
import sys
from datetime import datetime, timezone

event_id = sys.argv[1]
now = datetime.now(timezone.utc).isoformat()
event = {"eventId": {"S": event_id}, "initial": {"N": "2"}, "remaining": {"N": "2"},
         "status": {"S": "OPEN"}, "updatedAt": {"S": now}}
writes = [{"Put": {"TableName": "ticketing-events", "Item": event,
                   "ConditionExpression": "attribute_not_exists(eventId)"}}]
for ticket_id in ("T-001", "T-002"):
    ticket = {"eventId": {"S": event_id}, "ticketId": {"S": ticket_id},
              "status": {"S": "AVAILABLE"}, "updatedAt": {"S": now}}
    writes.append({"Put": {"TableName": "ticketing-tickets", "Item": ticket,
                          "ConditionExpression": "attribute_not_exists(eventId)"}})
json.dump(writes, sys.stdout)
PY
aws_lab dynamodb transact-write-items --transact-items "file://$work_dir/seed.json" >/dev/null

endpoint="$(aws_lab apigatewayv2 get-api --api-id "$api_id" --query ApiEndpoint --output text)"
printf '\nPostman baseUrl=%s/%s\nAuthorization=%s\neventId=%s\nticketId=T-001 (second test ticket: T-002)\n' \
  "$endpoint" "$stage_name" "$authorization" "$event_id"
if [[ "$authorization" == NONE ]]; then
  printf 'After testing, switch access back to IAM or remove the test stage.\n'
fi
