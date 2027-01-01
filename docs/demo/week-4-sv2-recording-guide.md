# Hướng dẫn quay Phần 2 và chốt hồ sơ Tuần 4

**Tống Hoàng Tùng (SV2) · 5 phút · Learner Lab `504699785828` · `us-east-1` · stage `week4`**

Quay **ba người tranh một vé → TC09 có điều tiết chạy mới → CloudWatch, audit và Cost Explorer trực tiếp**. Mọi kết quả xuất hiện trong video lấy từ phiên đang quay. TC09 gửi 500 yêu cầu với tốc độ tối đa 1 yêu cầu/giây, nên riêng thời gian phát tải đã khoảng **8 phút 20 giây**. Quay lần lượt từng cảnh, cắt phần chờ của chính lượt tải đang quay và giữ các mốc bắt đầu, tiến độ, kết quả và đối soát. Mục tiêu clip Phần 2 sau cắt là **5 phút**, ghép với Phần 1 thành khoảng **8 phút 30 giây**.

Hướng dẫn đối chiếu với các đầu nhánh GitHub `main` (`30fd422`), SV1 Tuần 4 (`5ef9e1a`) và SV2 Tuần 4 (`23e1af5`). Tại thời điểm kiểm tra, báo cáo Tuần 4 của SV1 và minh chứng Tuần 4 của SV2 còn ở hai nhánh riêng. Tình trạng AWS trong file phản ánh log và ảnh đã lưu. Các bước quay và dọn dẹp cần kiểm tra lại trên Lab. [Báo cáo nhóm Tuần 4](https://github.com/hoangtungcoder/atomic-ticketing/blob/5ef9e1a/docs/reports/week-4/group-report.md) · [Minh chứng SV2](../evidence/week-4/sv2/README.md)

## Nhóm đã làm gì qua bốn tuần

| Tuần | Việc đã làm và kết quả có bằng chứng |
| --- | --- |
| **1 · Thiết kế và hạ tầng nền** | Duy dựng VPC với 2 public subnet, 2 private subnet, DynamoDB Gateway Endpoint và security group. Tùng nghiên cứu dịch vụ, thiết kế API, dữ liệu, sơ đồ và kế hoạch test, đồng thời chuẩn bị bucket S3 có `SSE-S3` và Block Public Access. [Báo cáo](../reports/week-1/group-report.md) · [Ảnh](../evidence/week-1/README.md) |
| **2 · Triển khai và kiểm thử** | Duy triển khai DynamoDB, SQS FIFO/DLQ, SNS, Redis tạm, Worker và Availability Lambda. Tùng viết Purchase và Order Query Lambda, chuẩn bị API Gateway và dữ liệu thử, kiểm tra 19 request trong Postman Desktop. Tổng 67 assertion đạt sau khi sửa mã đơn của ca SNS và chạy lại ca đó. TC10 kiểm tra hai giao dịch tranh một vé. TC07 có ảnh cache hit và DynamoDB fallback sau khi xóa Redis. [Báo cáo](../reports/week-2/group-report.md) · [Ảnh và Postman](../evidence/week-2/README.md) |
| **3 · Giám sát, retry và kiểm thử tải** | Duy dựng Dashboard và ba alarm, kiểm tra mẫu CloudFormation bằng `validate-template`, chạy TC04 và TC05. TC04 lỗi lần đầu rồi `CONFIRMED` ở lần nhận thứ hai. TC05 lỗi ba lần, message sang FIFO DLQ, vé và tồn kho giữ nguyên. Tùng chuẩn bị công cụ tải và đối soát. Run A nhận 112/500, đối soát đủ 112 đơn và không thấy bán trùng. Run B nhận 435/500. Lab bị vô hiệu hóa sau lượt tải, nên Run B chưa đối soát được. [Báo cáo](../reports/week-3/group-report.md) · [Ảnh và log](../evidence/week-3/README.md) |
| **4 · Dựng lại và chốt kiểm thử** | Duy làm bộ script bootstrap, kiểm toán và teardown. Tùng dựng trên Lab SV2, giữ reserved concurrency `4/3/1/1`, chạy ca tranh vé, hai lượt tải đồng thời và lượt tải có điều tiết. Nhánh SV2 có 17 ảnh và log gốc. Worklog SV1 ghi đã quay Phần 1 và có 8,5 giờ. Worklog SV2 ghi 8 giờ thực tế qua ba ngày. [Worklog SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/5ef9e1a/docs/worklogs/week-4-sv1.md) · [Worklog SV2](../worklogs/week-4-sv2.md) · [Báo cáo SV2](../reports/week-4/sv2-test-results.md) |

Luồng mua dùng `API Gateway → Purchase Lambda → SQS FIFO → Worker → DynamoDB`, rồi gửi email SNS nếu cấu hình thông báo được bật. Purchase ghi đơn `PENDING` và trả `202` sau khi SQS nhận message. Worker dùng một giao dịch có điều kiện để cập nhật **vé, đơn và tồn**. Mã nguồn nhóm message theo `eventId` và dùng `orderId` làm `MessageDeduplicationId`. Luồng đọc tồn đi qua Availability Lambda, dùng Redis khi có cache và dùng DynamoDB qua gateway endpoint khi cần fallback. [Mã Purchase Lambda](../../src/purchase_lambda/lambda_function.py) · [Sơ đồ logic](../architecture/logical.svg) · [Sơ đồ mạng](../architecture/network.svg)

## Kết quả chạy thử ngày 01/01/2027

| Cảnh | Kết quả chạy thử |
| --- | --- |
| **Ba người tranh một vé** | Event `show-w4-race-dde0995539f4` có **3 HTTP `202`**, nhưng cả 3 đơn còn `PENDING` sau khoảng **44 giây**. Vé còn `AVAILABLE`, tồn 1 và script in `PASS False`. Kiểm tra sau lượt chạy thấy trigger SQS → `ticketing-ticket-worker` ở `Disabled` (`USER_INITIATED`); hàng đợi có 3 message chờ, 0 đang xử lý, 0 trì hoãn. |
| **TC09 và CloudWatch** | Dashboard mở được trên account SV2. Trong video chính thức, chọn khung chứa lượt chạy mới và mở JSON được tạo trong phiên đó. |
| **Audit và chi phí** | Audit chạy khoảng **18 giây**, ghi `EC2_RUNNING=0`, `NAT_GW=0`, `REDIS=0`, `RDS=0`, `EIP=0`, `TOTAL_RESERVED=9` và ba route `AWS_IAM`. Bảng chi phí audit tự chọn **01/01–02/01 UTC**, nên chuyển sang Cost Explorer đã lọc **01/12–31/12/2026**. Console hiển thị `-$0.00` do làm tròn. Truy vấn CLI cho kỳ từ 01/12 đến trước 01/01 trả `-0.000000472 USD` (`Estimated=True`). Khi quay có thể nói “chi phí ước tính xấp xỉ 0 USD cho tháng 12”. |

Sau lượt thử, đã xóa riêng event `show-w4-race-dde0995539f4`, vé, ba đơn, ba message khớp event và JSON của lượt này. Đã xác minh năm bản ghi DynamoDB không còn và cả Purchase FIFO lẫn DLQ có số message chờ, đang xử lý và trì hoãn bằng 0. Trigger vẫn `Disabled`.

**Lượt chạy thử toàn bộ sau khi bật Worker.** Ca tranh vé mới đạt `3×202`, `1 CONFIRMED`, `2 TICKET_TAKEN`, vé `SOLD`, tồn 0, mất khoảng 8 giây. TC09 mới có `500×202`, `429=0`, `5xx=0`, lỗi kết nối 0, mất **8 phút 32 giây** tính cả ngừng/khôi phục SNS. Đối soát trực tiếp đủ **500 mã đơn**, `100 CONFIRMED`, `400 TICKET_TAKEN`, không bán trùng và tồn 0. SNS khôi phục thành công, ba route vẫn `AWS_IAM` và hai queue rỗng. Khi quay, chạy lại bằng event mới và dùng số liệu của chính phiên quay.

**Trạng thái sau khi trả Lab cho lượt quay.** Hai event của lượt chạy thử toàn bộ đã được dọn riêng. Worker ở `Enabled`, hai queue trống, SNS sẵn sàng và mức concurrency dự án vẫn `4/3/1/1`. CloudWatch ghi nhận mức đồng thời đỉnh là **2** trên các điểm đo có sẵn trong khung TC09. Khi bắt đầu quay, vẫn chạy lại khối kiểm tra vì trạng thái và thời gian còn lại của phiên Lab có thể thay đổi.

Hai worktree đã được tạo trên CloudShell. Lỗi `not a git repository` trong lần chuẩn bị xuất phát từ việc đang ở dấu nhắc `~ $`. Checkout gốc `~/atomic-ticketing` có sẵn. Các lệnh dưới đây dùng đường dẫn tuyệt đối đến hai worktree để chạy được từ bất kỳ thư mục nào.

## Chuẩn bị màn hình trước khi quay

1. Chuẩn bị ba tab để quay theo thứ tự **CloudShell → `HighLoadTicketing-Dashboard` → Cost Explorer**. Phóng terminal để thấy ba dòng `REQUEST` và dòng `AFTER`. Dùng cùng cửa sổ CloudShell trong cả hai cảnh chạy để các biến phiên còn hiệu lực. Kiểm tra đồng hồ Learner Lab còn ít nhất **15 phút** trước khi bắt đầu vì riêng lượt TC09 mất hơn 8 phút. Canh thời lượng clip khi cắt và giữ nguyên tốc độ phát tải.
2. Tại thư mục gốc checkout SV2 trong CloudShell, xác nhận tài khoản, ba route và stage. Kết quả cần là `504699785828`, stage `week4`, ba route `AWS_IAM`. Ca live còn tự kiểm tra API ID, bốn mức concurrency và cấu hình SNS trước khi tạo dữ liệu. Nếu ID API đã đổi hoặc một kiểm tra báo lỗi, xác minh lại môi trường trước khi chạy.

   ```bash
   aws sts get-caller-identity --query Account --output text
   aws apigatewayv2 get-stage --api-id asu82zpmu1 --stage-name week4 --region us-east-1 --query StageName --output text
   aws apigatewayv2 get-routes --api-id asu82zpmu1 --region us-east-1 \
     --query 'Items[].[RouteKey,AuthorizationType]' --output table
   ```

3. **Kiểm tra Worker trước khi gửi yêu cầu.** Lượt chuẩn bị trước đã xác định trigger bị tắt chủ động. Bật đúng mapping của `ticketing-purchase.fifo` trên account SV2 trước khi quay. Dán nguyên khối sau. Nó chỉ bật khi tìm thấy đúng một mapping thuộc queue của dự án và trạng thái đang là `Disabled`. Khi thấy `READY`, kiểm tra hai queue đều trống trước khi chuyển bước.

   ```bash
   export AWS_DEFAULT_REGION=us-east-1 AWS_PAGER=""
   prepare_worker() {
     local account source mapping uuid state function limit limits i
     account=$(aws sts get-caller-identity --query Account --output text) || return 1
     [[ "$account" == 504699785828 ]] || { echo "DUNG: sai AWS account"; return 1; }
     local functions=(ticketing-sv2-purchase ticketing-ticket-worker ticketing-sv2-order-query ticketing-availability)
     local expected=(4 3 1 1)
     for i in "${!functions[@]}"; do
       function=${functions[$i]}
       limit=$(aws lambda get-function-concurrency --function-name "$function" \
         --query ReservedConcurrentExecutions --output text) || return 1
       [[ "$limit" == "${expected[$i]}" ]] || { echo "DUNG: $function concurrency=$limit"; return 1; }
     done
     source="arn:aws:sqs:us-east-1:$account:ticketing-purchase.fifo"
     mapping=$(aws lambda list-event-source-mappings --function-name ticketing-ticket-worker \
       --event-source-arn "$source" --output json) || return 1
     uuid=$(jq -er '.EventSourceMappings | select(length == 1) | .[0].UUID' <<< "$mapping") || return 1
     limits=$(jq -er '.EventSourceMappings[0] | [.BatchSize, .ScalingConfig.MaximumConcurrency, (.ProvisionedPollerConfig != null)] | @tsv' <<< "$mapping") || return 1
     [[ "$limits" == $'1\t3\tfalse' ]] || { echo "DUNG: Worker mapping sai batch/maximum concurrency"; return 1; }
     state=$(jq -er '.EventSourceMappings[0].State' <<< "$mapping") || return 1
     case "$state" in
       Disabled) aws lambda update-event-source-mapping --uuid "$uuid" --enabled \
         --query State --output text || return 1 ;;
       Enabled|Enabling) ;;
       *) echo "DUNG: mapping dang $state"; return 1 ;;
     esac
     for attempt in {1..15}; do
       state=$(aws lambda get-event-source-mapping --uuid "$uuid" --query State --output text) || return 1
       [[ "$state" == Enabled ]] && { echo 'READY: Worker trigger Enabled'; return 0; }
       sleep 2
     done
     echo "DUNG: mapping dang $state sau khi cho"
     return 1
   }
   demo_queues_empty() {
     local queue url counts all_empty=0
     for queue in ticketing-purchase.fifo ticketing-purchase-dlq.fifo; do
       url=$(aws sqs get-queue-url --queue-name "$queue" --query QueueUrl --output text) || return 1
       counts=$(aws sqs get-queue-attributes --queue-url "$url" \
         --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible ApproximateNumberOfMessagesDelayed \
         --query 'Attributes.[ApproximateNumberOfMessages,ApproximateNumberOfMessagesNotVisible,ApproximateNumberOfMessagesDelayed]' \
         --output text) || return 1
       printf '%s\t%s\n' "$queue" "$counts"
       [[ "$counts" == $'0\t0\t0' ]] || all_empty=1
     done
     return "$all_empty"
   }
   prepare_worker && demo_queues_empty && echo 'READY: purchase FIFO va DLQ deu trong'
   ```

4. Dùng hai worktree đã tạo. Nếu mở phiên CloudShell mới và hai thư mục không còn, chuẩn bị lại từ checkout gốc trước khi bấm quay.

   ```bash
   cd "$HOME/atomic-ticketing"
   git fetch origin week4/sv2-tc09 week4/sv1-iac-cost-cleanup
   git worktree add --detach "$HOME/atomic-ticketing-sv2-week4" 23e1af5
   git worktree add --detach "$HOME/atomic-ticketing-sv1-week4" 5ef9e1a
   bash -n "$HOME/atomic-ticketing-sv1-week4/infra/week-4/week4_cleanup_and_cost.sh"
   ```

5. Trước khi bấm quay, mở Dashboard ở `us-east-1`, timezone UTC, khung `1h`. Sau lượt tải, dùng khung này nếu còn bao phủ mốc `DEMO_START_UTC` hoặc chọn `Custom` từ mốc đó đến sau khi đối soát. Mở Cost Explorer trên account SV2 và chọn kỳ đang báo cáo. Kết quả Billing cập nhật theo chu kỳ; chỉ đọc phạm vi và số AWS hiển thị tại thời điểm quay.

**Mốc dừng để bảo vệ Learner Lab.** Run B Tuần 3 nâng riêng Purchase lên 50, đưa tổng mức đặt trước của dự án lên 57, cùng lúc tăng tải dồn và đổi throttling của stage. Tài khoản bị vô hiệu hóa khoảng 6 phút sau. Phép thử lần này giữ mức `4/3/1/1`, Worker mapping tối đa 3, lô 1, không bật provisioned polling, ba route `AWS_IAM`, một sự kiện riêng, 1 yêu cầu/giây và tối đa 2 yêu cầu đang chờ. Chỉ bắt đầu khi cả hai queue trống và Lab còn đủ thời gian. Nếu phát hiện quota hoặc cấu hình khác, `AccessDenied` trên tài nguyên dự án, throttle hay tình trạng Lab chuyển bất thường, dừng phát thêm để kiểm tra. Các mức điện toán của AWS và ngân sách hiển thị không thay cho guardrail riêng của AWS Academy. [Bàn giao sự cố Tuần 3](../evidence/week-3/sv2/tc09/ban-giao-sv2-week3-tc09.md) · [AWS Lambda reserved concurrency](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html) · [Giới hạn SQS event source mapping](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-scaling.html)

## Cảnh 1 · 0:00–1:30 · Ba người cùng tranh một vé

Trong CloudShell, chạy một lần sau khi xác nhận Worker đã `Enabled`:

```bash
cd "$HOME/atomic-ticketing-sv2-week4" && demo_queues_empty && \
  printf 'DEMO_START_UTC=%s\n' "$(date -u +%FT%TZ)" && \
  python3 -u tests/week-4/cloudshell/one-ticket-race.py
```

> Tiếp theo em sẽ chạy ca ba người cùng mua một vé trên Learner Lab của em. Script tạo một sự kiện mới với đúng một vé, rồi gửi ba yêu cầu gần như cùng lúc. Mỗi người mua có một khóa idempotency riêng. Các yêu cầu được ký bằng AWS IAM.

Chỉ vào `BEFORE`, ba dòng `REQUEST 202`, rồi dừng ở `AFTER`. Kết quả cần thấy **3 phản hồi `202`, 1 `CONFIRMED`, 2 `TICKET_TAKEN`, vé `SOLD`, tồn 0**. Kiểm tra số phản hồi vì điều kiện `PASS` nội bộ của script cũng có thể đạt với hai yêu cầu được tiếp nhận. Chờ ở CloudShell cho đến khi có `AFTER`. Nếu sai khác, giữ nguyên event và làm theo mục dò lỗi, rồi quay phần kiểm tra lại trực tiếp.

> Ba yêu cầu đều nhận HTTP 202, nghĩa là hàng đợi đã tiếp nhận cả ba. Khi đối soát, một đơn được xác nhận, hai đơn trả về `TICKET_TAKEN`. Vé đã chuyển sang `SOLD`, tồn kho về 0. Trong ca này, cả ba người tranh cùng một vé và chỉ có một người mua thành công.

[Script ca tranh vé](../../tests/week-4/cloudshell/one-ticket-race.py)

## Cảnh 2 · 1:30–3:30 sau khi cắt · TC09 chạy mới và CloudWatch

**Bước 1. Tạo dữ liệu mới ngay trên video.** Từ CloudShell ở cùng phiên với Cảnh 1, dán cả khối. Preflight kiểm tra đúng tài khoản, đúng IAM, tổng concurrency `9/10`, Worker đã bật, hai queue trống, 100 vé `AVAILABLE` và 0 đơn. Khi thành công, `TC09_RUN_DIR` trỏ đến thư mục mới mà preflight vừa in. Nếu dòng `FIXTURE READY` vắng mặt, dừng tại đây và đọc lỗi preflight.

```bash
prepare_live_tc09() {
  local output
  unset TC09_RUN_DIR TC09_EVENT_ID
  cd "$HOME/atomic-ticketing-sv2-week4" || return 1
  demo_queues_empty || return 1
  output=$(python3 -u tests/week-4/cloudshell/paced-preflight.py) || return 1
  printf '%s\n' "$output"
  TC09_RUN_DIR=$(sed -n 's|^Evidence: \(.*\)/preflight\.json$|\1|p' <<< "$output")
  [[ -n "$TC09_RUN_DIR" && -f "$TC09_RUN_DIR/preflight.json" ]] || return 1
  TC09_EVENT_ID=$(jq -er '.eventId' "$TC09_RUN_DIR/preflight.json") || return 1
  export TC09_RUN_DIR TC09_EVENT_ID TC09_ACCOUNT_ID=504699785828
  printf 'FIXTURE READY: %s\n' "$TC09_EVENT_ID"
}
prepare_live_tc09
```

**Bước 2. Phát tải trên đúng event vừa tạo.** Dán cả khối tiếp theo. Đoạn Python tạo bản loader riêng trong thư mục mới, thay đường dẫn cố định bằng `TC09_RUN_DIR`, kiểm tra lại trigger và làm mới credentials khi ký từng request. Loader giữ cả ba route IAM, tạm ngừng SNS khi tải, khôi phục cấu hình trong `finally` và ngừng phát yêu cầu mới ngay khi ghi nhận phản hồi khác `202` hoặc `202` thiếu mã đơn. Giữ phiên CloudShell mở cho đến khi có `PACED TC09 LOAD COMPLETE` và `SNS restored: True`.

```bash
run_live_tc09() {
  [[ -n "${TC09_RUN_DIR:-}" && -f "$TC09_RUN_DIR/preflight.json" ]] || return 1
  [[ ! -e "$TC09_RUN_DIR/load-requests.jsonl" && ! -e "$TC09_RUN_DIR/load.json" ]] || {
    echo 'DUNG: event nay da co log tai'; return 1;
  }
  python3 - <<'PY' || return 1
import os
from pathlib import Path

run_dir = Path(os.environ['TC09_RUN_DIR'])
loader = Path('tests/week-4/cloudshell/paced-load-iam.py').read_text(encoding='utf-8')
changes = {
    "p=Path.home()/'atomic-ticketing/work/tc09/w4-paced-20261230-095450-0892a3'":
        "p=Path(__import__('os').environ['TC09_RUN_DIR'])",
    "creds=s.get_credentials().get_frozen_credentials()": (
        "mappings=lambda_api.list_event_source_mappings(FunctionName='ticketing-ticket-worker', "
        "EventSourceArn=f'arn:aws:sqs:{region}:{account}:ticketing-purchase.fifo')['EventSourceMappings']\n"
        "assert len(mappings)==1 and mappings[0]['State']=='Enabled' and "
        "mappings[0].get('ScalingConfig',{}).get('MaximumConcurrency')==3 and "
        "not mappings[0].get('ProvisionedPollerConfig'), 'Unexpected Worker mapping'"
    ),
    "SigV4Auth(creds,'execute-api',region).add_auth(signed)":
        "SigV4Auth(s.get_credentials().get_frozen_credentials(),'execute-api',region).add_auth(signed)",
    "        if status in (401,403,404): stop='API authentication or route error'":
        "        if status != 202 or not r.get('orderId'): "
        "stop=f'Unexpected request outcome HTTP {status}; stopped at safety gate'",
}
for old, new in changes.items():
    if loader.count(old) != 1:
        raise SystemExit('DUNG: loader khong khop ban da doi chieu')
    loader = loader.replace(old, new, 1)
compile(loader, 'load-live.py', 'exec')
(run_dir / 'load-live.py').write_text(loader, encoding='utf-8')
PY
  python3 -u "$TC09_RUN_DIR/load-live.py"
}
run_live_tc09
```

> Bây giờ em tạo mới 100 vé và chạy 500 yêu cầu mua. Mỗi vé có năm người mua, mỗi người có khóa riêng. Client gửi tối đa một yêu cầu mỗi giây và giữ tối đa hai yêu cầu đang chờ phản hồi. Cả ba route vẫn dùng AWS IAM.

**Bước 3. Chờ queue xả rồi đối soát chính lượt vừa chạy.** Dán khối dưới khi loader đã kết thúc. Nếu queue vẫn có message, đợi và kiểm tra lại trước khi đối soát. Tệp kết quả thêm timestamp để có thể đối soát lại cùng event nếu Worker vừa xử lý xong.

```bash
reconcile_live_tc09() {
  [[ -n "${TC09_RUN_DIR:-}" && -n "${TC09_EVENT_ID:-}" ]] || return 1
  [[ -s "$TC09_RUN_DIR/load.json" ]] || { echo 'DUNG: kiem tra load-requests.jsonl'; return 1; }
  jq -e '.snsRestored == true' "$TC09_RUN_DIR/load.json" >/dev/null || {
    echo 'DUNG: chua xac nhan khôi phuc SNS'; return 1;
  }
  demo_queues_empty || return 1
  python3 tests/week-4/tc09-reconcile.py --event-id "$TC09_EVENT_ID" \
    --load-log "$TC09_RUN_DIR/load.json" \
    --out "$TC09_RUN_DIR/reconcile-$(date -u +%Y%m%dT%H%M%SZ).json"
}
reconcile_live_tc09
```

Quay dòng **`allRequestsReconciled: true`**, **500 mã đơn từ HTTP `202`**, **`CONFIRMED: 100`**, **`TICKET_TAKEN: 400`**, **`remaining: 0`** và **`duplicateConfirmedTicketIds: []`**. `fullTc09Pass: false` là trường riêng cho tiêu chí 500 yêu cầu đồng thời và được giữ `false` ở chế độ điều tiết. Nếu đối soát báo lỗi, đọc kết quả thực tế và chuyển sang mục dò lỗi.

> Đây là đối soát của event vừa chạy. Em kiểm tra số mã đơn nhận được, số vé đã bán, số vé còn lại và danh sách vé bị xác nhận trùng. [Đọc các giá trị đang hiện trên màn hình.] Hai hàng đợi hiện [đọc kết quả kiểm tra].

**Bước 4. Mở CloudWatch ngay sau khi có kết quả.** Bấm **Refresh**, chọn khung chứa `DEMO_START_UTC` và mốc kết thúc tải. Chỉ vào `Invocations`, `Errors`, `Throttles` và widget SQS/DLQ. Nếu chưa có điểm mới, đợi 1–2 phút rồi Refresh, giữ nguyên khung giờ. CloudWatch thể hiện metric theo hàm hoặc queue trong khung đã chọn. Số lượng của riêng event lấy từ kết quả đối soát.

## Cảnh 3 · 3:30–5:00 · Audit, chi phí và chào kết

Chạy trong thư mục có script SV1. Dòng `cd` dưới đây dùng worktree đã tạo ở bước chuẩn bị.

```bash
cd "$HOME/atomic-ticketing-sv1-week4"
bash infra/week-4/week4_cleanup_and_cost.sh --audit
```

> Cuối cùng, em chạy audit trên tài khoản SV2 để kiểm tra tài nguyên, xác thực API và chi phí.

Chỉ lần lượt vào **account và region**, **dòng số lượng EC2/NAT/Redis/RDS/EIP**, **`TOTAL_RESERVED=9`** và **bảng ba route `AWS_IAM`**. Sau đó dừng màn hình ở Cost Explorer cho thấy kỳ báo cáo, đơn vị USD và số tiền đọc được. Chỉ đọc các giá trị khớp output. Nếu audit báo lỗi Cost Explorer, mở tab Cost Explorer đã chuẩn bị hoặc ghi nhận lỗi quyền nếu console cũng không truy cập được. `AUDIT COMPLETE` vẫn có thể hiện khi truy vấn chi phí lỗi.

> Kết quả audit cho thấy cả ba route đều giữ AWS IAM và tổng mức Lambda đặt trước là 9. Tại thời điểm kiểm tra ở `us-east-1`, các bộ đếm EC2 đang chạy, NAT Gateway, Redis, RDS và Elastic IP đều bằng 0. Đây là chi phí tài khoản SV2 cho kỳ đang hiển thị trên Cost Explorer. Em xin kết thúc phần demo tại đây. Cảm ơn thầy đã theo dõi.

Phần 2 dùng trực tiếp Cost Explorer của account `504699785828`. Giữ màn hình thấy số tiền và khoảng ngày của báo cáo đang xem.

## Dò lỗi ngay trong phiên quay

Giữ terminal ở cùng phiên. Nếu một bước báo lỗi, lưu event ID và dòng lỗi, dừng phát yêu cầu mới, thực hiện bước kiểm tra bên dưới rồi quay lại từ bước phù hợp. Nếu đã mất tab giữa lượt TC09, tìm thư mục của event theo đường dẫn `Evidence:` đã in, xem `load-requests.jsonl` và kiểm tra cấu hình SNS trước khi quyết định chạy tiếp.

| Quan sát | Cách kiểm tra và quay tiếp |
| --- | --- |
| `not a git repository`, `No such file` hoặc dấu nhắc `~ $` | Chạy `cd "$HOME/atomic-ticketing" && git worktree list`. Đối chiếu thư mục SV2 với `23e1af5` và SV1 với `5ef9e1a`. Nếu thiếu một worktree, chạy riêng lệnh tạo thư mục đó ở bước chuẩn bị. Quay lại từ lệnh chưa được thực thi. |
| Ba HTTP `202` nhưng còn `PENDING` hoặc `PASS False` | Chạy khối **Kiểm tra Worker và hàng đợi** bên dưới. `Disabled` cùng message chờ là tình trạng đã gặp. Chạy lại `prepare_worker`, đợi queue xả, rồi tra **ba mã đơn cũ** bằng đoạn bên dưới. Khi status cuối khớp, giữ đoạn tra lại và lời giải thích trong clip. |
| `403`, `ExpiredToken`, `Wrong Lab account` hoặc route thiếu `AWS_IAM` | Chạy lại ba lệnh kiểm tra account/stage/route ở phần chuẩn bị. Nếu phiên hết hạn, mở lại Learner Lab qua AWS Academy. Ghi HTTP status và API request ID trong `load-requests.jsonl` nếu có. Nếu stage có access log, dò đúng request ID ở CloudWatch. Nếu thiếu access log, ghi nhận giới hạn đó. Giữ `AWS_IAM` và sửa quyền/phiên qua quy trình Lab. |
| `429`, `5xx`, timeout hoặc load dừng trước 500 | Dùng `jq '{attemptsSent, stopReason, summary, snsRestored}' "$TC09_RUN_DIR/load.json"` nếu file đã được tạo. Kiểm tra queue và log Purchase/Worker theo mốc UTC. Chạy `reconcile_live_tc09` khi queue trống để xem các đơn đã nhận thực sự ra sao. Sau khi xử lý nguyên nhân và cả hai queue trống, nếu cần một clip đạt 500/500, chạy lại `prepare_live_tc09` để tạo **event mới**, rồi quay lại từ đầu Cảnh 2. Giữ log lỗi riêng và giữ cấu hình `1 req/s`, `9/10`. |
| Có message trong DLQ hoặc DynamoDB khác với HTTP | Dừng phát tải và lưu log. Chạy lại đối soát sau khi Worker xử lý hết message đang chờ, xem `unsettledOrderIds`, `ordersWithoutHttp202` và `problems`. Nếu DLQ vẫn có dữ liệu, tra lỗi Worker bằng `orderId` và chỉ xử lý các message đã định danh theo quy trình nhóm. |
| Thiếu `SNS restored: True`, bị đóng shell giữa lượt hoặc bị ngắt khi loader đang chạy | Trước lượt mới, kiểm tra cấu hình `SNS_TOPIC_ARN` của `ticketing-ticket-worker` và `LastUpdateStatus` trong Lambda. Nếu ARN rỗng, đối chiếu SNS topic `ticketing-confirmations` của đúng account và cấu hình đã bàn giao trước khi khôi phục. Đợi `LastUpdateStatus=Successful`, rồi kiểm tra lại trigger và queue. |
| Cost Explorer hoặc widget CloudWatch chưa có số | Với CloudWatch, kiểm tra `us-east-1`, khung UTC bao phủ lượt mới và Refresh. Với chi phí, kiểm tra kỳ truy vấn; nếu audit phần Cost Explorer trống, mở console để đọc số đang có. Nếu AWS chưa cập nhật chi phí lượt demo, nói rõ kỳ đang hiển thị và thời điểm truy vấn. |

**Kiểm tra Worker và hàng đợi, chỉ đọc:**

```bash
aws lambda list-event-source-mappings --function-name ticketing-ticket-worker \
  --region us-east-1 --query 'EventSourceMappings[].[State,StateTransitionReason,LastProcessingResult,EventSourceArn]' \
  --output table
demo_queues_empty
aws logs tail /aws/lambda/ticketing-ticket-worker --since 15m --region us-east-1
```

**Tra lại ba đơn của ca tranh vé sau khi đã xử lý nguyên nhân:** Dán đoạn sau, thay `EVENT_ID_IN_TREN_MAN_HINH` bằng event in ở dòng `AWS` của chính lượt đang quay. Đoạn này chỉ đọc DynamoDB, giữ nguyên ba yêu cầu đã gửi.

```bash
RACE_EVENT='EVENT_ID_IN_TREN_MAN_HINH'
RACE_LOG="$HOME/atomic-ticketing/work/week4-race/$RACE_EVENT.json"
if [[ -s "$RACE_LOG" ]]; then
  jq -r '.requests[] | select(.http == 202) | .body.orderId' "$RACE_LOG" | \
    while IFS= read -r order_id; do
      aws dynamodb get-item --table-name ticketing-orders --consistent-read \
        --key "$(jq -nc --arg id "$order_id" '{orderId:{S:$id}}')" \
        --query 'Item.[orderId.S,ticketId.S,status.S]' --output text
    done
  aws dynamodb get-item --table-name ticketing-tickets --consistent-read \
    --key "$(jq -nc --arg id "$RACE_EVENT" '{eventId:{S:$id},ticketId:{S:"T-001"}}')" \
    --query 'Item.[ticketId.S,status.S,orderId.S]' --output text
  aws dynamodb get-item --table-name ticketing-events --consistent-read \
    --key "$(jq -nc --arg id "$RACE_EVENT" '{eventId:{S:$id}}')" \
    --query 'Item.[eventId.S,initial.N,remaining.N]' --output text
fi
```

## Cắt video mà vẫn giữ được diễn biến live

| Mốc trong clip Phần 2 | Hình và lời cần giữ |
| --- | --- |
| `0:00–1:30` | Cùng màn hình terminal, giữ lệnh chạy, `BEFORE`, ba dòng `REQUEST`, dòng `AFTER`. Nếu có bước sửa, giữ kết quả kiểm tra lỗi và đối soát lại cùng mã đơn. |
| `1:30–3:30` | Giữ `FIXTURE READY`, `PACED TC09 START`, một mốc `Progress`, phần `LOAD COMPLETE` và đối soát mới. Cắt khoảng chờ giữa tiến độ và hoàn tất, thêm chữ “Đã rút gọn thời gian chờ · cùng event”. Giữ đoạn Refresh Dashboard và khung UTC của phiên. |
| `3:30–5:00` | Giữ lệnh audit, dòng bộ đếm tài nguyên, `TOTAL_RESERVED`, ba route IAM, kỳ và số USD trên Cost Explorer, rồi chào kết. |

## Việc còn lại trước khi nộp

### Tùng · Quay, dọn Lab và bàn giao

- [ ] Quay Phần 2, lưu clip và xem lại các đoạn `3×202`, đối soát 500 đơn, ba route IAM và màn hình chi phí. Đối chiếu event ID và timestamp ở đoạn bắt đầu và kết thúc của từng ca. Gửi clip cho Duy hoặc nhận clip Phần 1 để ghép.
- [ ] Sau khi đã lưu clip và các ảnh trước dọn, chạy lại `aws sts get-caller-identity --query Account --output text` để xác nhận `504699785828`. Khi đã sẵn sàng xóa dữ liệu thử, chạy từ thư mục có script SV1:

  ```bash
  bash infra/week-4/week4_cleanup_and_cost.sh --teardown --confirm-teardown
  ```

- [ ] Chụp **log xóa tài nguyên và kết quả audit sau dọn**, thấy đúng account và thời điểm UTC, bộ đếm tài nguyên tính giờ bằng 0, Lambda/API/bucket đã vắng mặt theo audit. Kiểm tra riêng VPC dự án vì audit cuối không đếm VPC. Kết quả `[]` xác nhận không còn VPC mang hai tag dưới đây. Nếu script báo còn ENI hoặc VPC, chờ AWS giải phóng rồi xử lý và kiểm tra lại trước khi chốt ảnh. Script không xóa CloudWatch log groups, vì vậy ghi rõ log nào được giữ nếu còn thấy chúng trong console.

  ```bash
  aws ec2 describe-vpcs --region us-east-1 \
    --filters Name=tag:Name,Values=ticketing-vpc Name=tag:Project,Values=HighLoadTicketing \
    --query 'Vpcs[].VpcId' --output json
  ```

- [ ] Chụp **ảnh Cost Explorer cuối đợt**, thấy kỳ có ngày thử, tổng USD và account SV2. Lưu ảnh dọn dẹp và chi phí trong thư mục minh chứng SV2, thêm link vào danh mục ảnh. Bàn giao cho Duy **hai ảnh, khoảng ngày, tổng USD và thời điểm chụp**. Kết thúc phiên Lab sau khi đã lưu đủ minh chứng.
- [x] Cập nhật worklog SV2 và bản tóm tắt nộp thành **8 giờ thực tế**. Khi hợp nhất hồ sơ Tuần 4, đồng bộ số này vào báo cáo nhóm. [Bản tóm tắt nộp](../reports/week-4/submission-summary.md)

### Duy và Tùng · Ghép video, chốt báo cáo và hợp nhất nhánh

- [ ] Ghép hai phần, xuất MP4 dài tối đa **10 phút**, đăng **YouTube Unlisted** hoặc **Drive cho phép ai có đường liên kết xem**. Mở thử link bằng cửa sổ riêng tư, rồi gắn link vào README, báo cáo nhóm, bản tóm tắt và nội dung nộp.
- [ ] Điền số đo và minh chứng vào báo cáo chi phí, thay các mục `[CHỜ ...]` liên quan đến video, teardown, Cost Explorer và giờ SV2. Trong bản tóm tắt, thay `[COMMIT_3_SV1]` bằng `5ef9e1a` cho bản báo cáo nhóm hiện tại và `[COMMIT_FINAL_SV2]` bằng commit thực tế khi có. Đồng bộ đoạn mở đầu và khai báo AI theo các việc đã thực hiện.
- [ ] Sửa báo cáo nhóm Tuần 4 để khớp mã triển khai: `MessageGroupId=eventId`, `MessageDeduplicationId=orderId`. Bootstrap tạo queue với `ContentBasedDeduplication=false`. Gắn số `274` throttle riêng cho lượt chạy lại ngày 30/12; ghi `4/500` cho từng lượt đồng thời và `500/500` cho ca có điều tiết. Bản tổng hợp hiện cũng liệt kê TC10 ở phần tổng quan nhưng thiếu một hàng riêng trong bảng kết quả; có thể lấy hàng đó từ báo cáo Tuần 2.
- [ ] Rà tài liệu `infra/week-4/README.md` và báo cáo chi phí: đoạn mô tả khóa route ghi `5/5`, trong khi output kiểm tra cho stage của nhóm cần ghi **3/3 route `AWS_IAM`**. Kiểm tra lại các link GitHub trỏ vào `main` sau khi hợp nhất hai nhánh Tuần 4. Link hạ tầng cũ `a45fc2d` trong báo cáo SV2 đã được thay ở bản làm việc bằng [commit `9aca7f7`](https://github.com/hoangtungcoder/atomic-ticketing/blob/9aca7f7/infra/week-4/README.md).
- [ ] Hợp nhất hai nhánh Tuần 4 theo quy trình nhóm, bổ sung Tuần 4 vào bảng hồ sơ ở README và mở thử các link báo cáo, ảnh, JSON, video trên GitHub. Nộp Markdown theo quy định nhóm đã ghi. Worklog SV1 ghi hạn Tuần 4 là **15:00 ngày 01/01/2027, giờ Việt Nam**.
