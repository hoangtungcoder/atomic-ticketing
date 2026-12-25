# Báo cáo Tuần 3 (Phần SV1) — Bùi Nguyễn Nhật Duy (`24110178`)

**Đề tài**: High-load event ticketing system (Group: Capstone)

**AWS Account ID**: `764619658840` | **Region**: `us-east-1` | **Giai đoạn**: `23/12/2026 – 25/12/2026`

**Thư mục bằng chứng PNG**: [`docs/evidence/week-3/sv1/`](../../evidence/week-3/sv1/README.md)

---

## 1. Giám sát CloudWatch & Automation / IaC

### 1.1. CloudWatch Dashboard & Alarms (Free Tier — $0)
- **Script triển khai**: [`infra/week-3/week3_setup_monitoring.sh`](../../../infra/week-3/week3_setup_monitoring.sh) (chạy thành công lúc `2026-12-24T04:28:23Z`).
- **CloudWatch Dashboard**: `HighLoadTicketing-Dashboard` theo dõi thời gian thực 4 nhóm chỉ số:
  1. **Lambda Invocations & Errors (4 Functions)**: `ticketing-sv2-purchase`, `ticketing-ticket-worker`, `ticketing-sv2-order-query`, `ticketing-availability` (Invocations, Errors, Throttles).
  2. **Lambda Duration (ms) - Average & p95**: ghi nhận `ticketing-ticket-worker` đạt `p95 = 223.6 ms` trong phiên kiểm thử TC04/TC05 lúc `04:30 UTC`.
  3. **SQS FIFO Queue & DLQ Depth**: `ticketing-purchase.fifo` & `ticketing-purchase-dlq.fifo`.
  4. **DynamoDB Consumed Capacity & Throttles**: `ticketing-orders`, `ticketing-tickets`, `ticketing-events` (ghi nhận `3` WCU khi chốt giao dịch TC04, `0` throttled requests).
- **3 CloudWatch Alarms (chuẩn Free Tier, `period=60s`, `evaluation-periods=1`, `treat-missing-data=notBreaching`)**:
  - `HighLoadTicketing-DLQ-NotEmpty`: `AWS/SQS ApproximateNumberOfMessagesVisible > 0` trên `ticketing-purchase-dlq.fifo`.
  - `HighLoadTicketing-Worker-Errors`: `AWS/Lambda Errors > 0` trên `ticketing-ticket-worker`.
  - `HighLoadTicketing-Worker-Throttles`: `AWS/Lambda Throttles > 0` trên `ticketing-ticket-worker`.
- **Minh chứng**: [`w3_01_monitoring_cfn_worker_update.png`](../../evidence/week-3/sv1/w3_01_monitoring_cfn_worker_update.png), [`w3_04_cw_dashboard_console.png`](../../evidence/week-3/sv1/w3_04_cw_dashboard_console.png), [`w3_06_cw_alarms_console.png`](../../evidence/week-3/sv1/w3_06_cw_alarms_console.png).

### 1.2. Automation / IaC (CloudFormation Template)
- **Template IaC**: [`infra/week-3/week3_cloudformation_core.yaml`](../../../infra/week-3/week3_cloudformation_core.yaml) định nghĩa trọn bộ tầng lưu trữ, hàng đợi FIFO + DLQ, SNS và CloudWatch Alarm tuân thủ Learner Lab (`PAY_PER_REQUEST`, `LabRole`, tags `Project=HighLoadTicketing`, `Owner=24110178`).
- **Xác minh cú pháp**: `aws cloudformation validate-template --template-body file://infra/week-3/week3_cloudformation_core.yaml --region us-east-1` trả về hợp lệ với 3 tham số `ResourcePrefix=ticketing-iac`, `ProjectTag=HighLoadTicketing`, `OwnerTag=24110178` (chỉ kiểm chứng template, **không tạo stack mới** để tránh trùng tài nguyên và giữ chi phí `$0`).
- **Minh chứng**: [`w3_01_monitoring_cfn_worker_update.png`](../../evidence/week-3/sv1/w3_01_monitoring_cfn_worker_update.png).

---

## 2. Kết quả kiểm thử lỗi có kiểm soát (TC04, TC05) & Đối soát 3 bảng DynamoDB

Cập nhật [`src/ticket_worker/lambda_function.py`](../../../src/ticket_worker/lambda_function.py) qua [`infra/week-3/week3_update_worker.sh`](../../../infra/week-3/week3_update_worker.sh) lúc `2026-12-24T04:28:28Z` (bật lại SQS FIFO Event Source Mapping `17582551-34ed-4d01-b51d-b03b10eecff6`, `BatchSize=1`, bổ sung hook `simulateTransientError` cho TC04 và giữ hook `simulateError` cho TC05). Chạy kiểm thử tự động bằng [`tests/week-3/week3_test_tc04_tc05.py`](../../../tests/week-3/week3_test_tc04_tc05.py) và đối soát bằng [`tests/week-3/week3_reconcile.py`](../../../tests/week-3/week3_reconcile.py).

| Test Case | Mục tiêu kiểm thử | Kết quả đo thực tế trên AWS (`764619658840`, `us-east-1`) | Bằng chứng PNG |
| :--- | :--- | :--- | :--- |
| **TC04** | Worker lỗi tạm thời lần 1 (`simulateTransientError=true`), SQS FIFO tự retry lần 2 — không trừ tồn kho 2 lần | **PASS** — `eventId=show-tc04-b73b68`, `orderId=ord-tc04-38aa04`. CloudWatch Logs ghi nhận `[04:29:32Z] [ERROR] attempt 1` → `[04:30:31Z] [CONFIRMED] receiveCount=2`. Kết quả DynamoDB: `initial=1`, `remaining=0`, `ticket=SOLD (orderId=ord-tc04-38aa04)`, `order.status=CONFIRMED (lastReceiveCount=2)`. Đối soát 4/4 bất biến **PASS** (`mismatches=0`). | [`w3_02_tc04_tc05_cloudwatch_logs.png`](../../evidence/week-3/sv1/w3_02_tc04_tc05_cloudwatch_logs.png), [`w3_03_reconcile_security_cost.png`](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png) |
| **TC05** | Worker lỗi liên tục vượt `maxReceiveCount=3` (`simulateError=true`) → đẩy vào `ticketing-purchase-dlq.fifo` | **PASS** — `eventId=show-tc05-e51704`, `orderId=ord-tc05-be44d9`. CloudWatch Logs ghi nhận 3 lần lỗi liên tiếp tại `04:30:37Z` (`receiveCount=1`), `04:30:52Z` (`receiveCount=2`), `04:31:07Z` (`receiveCount=3`) → message chuyển sang `ticketing-purchase-dlq.fifo` (`MessageId=f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3`). Tồn kho bảo toàn: `initial=1`, `remaining=1`, `ticket=AVAILABLE`, `order=PENDING`. Khôi phục `VisibilityTimeout=60s`. Đối soát 4/4 bất biến **PASS** (`mismatches=0`). | [`w3_02_tc04_tc05_cloudwatch_logs.png`](../../evidence/week-3/sv1/w3_02_tc04_tc05_cloudwatch_logs.png), [`w3_03_reconcile_security_cost.png`](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png), [`w3_05_sqs_dlq_message_console.png`](../../evidence/week-3/sv1/w3_05_sqs_dlq_message_console.png) |
| **TC09 — Lượt A** *(Phối hợp Tùng — `9/10` concurrency)* | 500 concurrent requests / 100 vé (`show-tc09-20261224-a`, `Purchase=2`, `Burst=500/Rate=200`) + đối soát 3 bảng theo `orderId` | **PASS bất biến dữ liệu (tiếp nhận một phần)** — `07:48:59–07:49:11Z`: tiếp nhận `112/500` (`22.4%`) HTTP `202`, `388` HTTP `503` (do `Purchase=2`), `0` HTTP `429`/timeout, `p50=9.81s`. Đối soát chéo cả `week3_reconcile.py` & `tc09-reconcile.py` (`07:56:59Z`): `initial=100`, `remaining=26`, `SOLD=74`, `CONFIRMED=74`, `TICKET_TAKEN=38`, `total=112`, `problems=[]`, **4/4 bất biến PASS (`mismatches=0`)**, **0 đơn ma** từ `388` lỗi `503`; `SQS=0`, `DLQ=1` (của TC05). | [`w3_07_tc09_run_a_preflight.png`](../../evidence/week-3/sv2/tc09/evidence/w3_07_tc09_run_a_preflight.png), [`w3_08_tc09_run_a_reconcile.png`](../../evidence/week-3/sv2/tc09/evidence/w3_08_tc09_run_a_reconcile.png), [`reconcile-20261224-a-summary.json`](../../evidence/week-3/sv2/tc09/reconcile-20261224-a-summary.json) |
| **TC09 — Lượt B** *(Thử nghiệm nâng tải)* | 500 concurrent requests / 100 vé (`show-tc09-20261224-b`, tạm nâng `Purchase=50`, `Burst=600/Rate=500`) | **Tiếp nhận `435/500` (`87.0%`)** (`08:24:29–08:24:34Z`): `65` HTTP `503`, `0` HTTP `429`/timeout, `p50` giảm từ `9.81s` → **`3.90s`** (`p95=4.17s`, `p99=4.23s`). Sau đó 6 phút (`08:30:27Z`), Vocareum tự động gắn `policy/voc-cancel-cred` & `AWS account deactivated` (ngân sách vẫn `Used $0 of $50`) nên **chưa thể chạy đối soát DynamoDB hoặc chụp thêm CloudWatch sau Run B** (xem Mục 3). | [`w3_09_tc09_run_b_preflight.png`](../../evidence/week-3/sv2/tc09/evidence/w3_09_tc09_run_b_preflight.png), [`w3_10_vocareum_guardrail_voc_cancel_cred.png`](../../evidence/week-3/sv2/tc09/evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png), [`w3_11_learner_lab_deactivated_zero_cost.png`](../../evidence/week-3/sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png) |

### Chi tiết CloudWatch Logs (`/aws/lambda/ticketing-ticket-worker`) xác minh TC04 & TC05
```text
[04:29:32Z] [ERROR] Failed record messageId=87874d32-99db-4c8a-8e4a-1a4f071674ee: [TC04] Simulated transient failure on attempt 1 orderId=ord-tc04-38aa04 (expect SQS retry)
[04:30:31Z] [CONFIRMED] orderId=ord-tc04-38aa04 eventId=show-tc04-b73b68 ticketId=T-001 receiveCount=2
[04:30:37Z] [ERROR] Failed record messageId=f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3: [TC05] Simulated persistent failure orderId=ord-tc05-be44d9 receiveCount=1
[04:30:52Z] [ERROR] Failed record messageId=f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3: [TC05] Simulated persistent failure orderId=ord-tc05-be44d9 receiveCount=2
[04:31:07Z] [ERROR] Failed record messageId=f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3: [TC05] Simulated persistent failure orderId=ord-tc05-be44d9 receiveCount=3
```

---

## 3. Kiểm tra Bảo mật & Chi phí AWS Learner Lab (`2026-12-24T04:32:23Z`)

Kết quả kiểm tra cấu hình và chi phí dưới đây ghi nhận phiên sáng. Để đối chiếu trạng thái sau Run B và phạm vi xác minh từ ảnh, xem [Security Audit trong báo cáo nhóm](group-report.md#security-audit-và-sự-cố-vocareum).

- **Bảo mật API Gateway (`l76kmii5u3`, stage `week2`)**: Cả 3 route đều đang khóa **`AWS_IAM`**:
  - `POST /purchases` → `AWS_IAM`
  - `GET /purchases/{orderId}` → `AWS_IAM`
  - `GET /events/{eventId}/availability` → `AWS_IAM`
- **Tài nguyên tính phí theo giờ**: `EC2_RUNNING=0 | NAT_GW=0 | REDIS=0 | RDS=0`.
- **Chi phí thực tế tháng 12 (`aws ce get-cost-and-usage`, `2026-12-01` → `2026-12-26`)**:
  - `Amazon ElastiCache` *(từ phiên test Redis tạm Tuần 2 đã xóa)*: `$0.048`
  - `AmazonCloudWatch`: `$0.00096`
  - `Amazon DynamoDB`: `$0.000147`
  - `Amazon API Gateway`: `$0.000062`
  - `Amazon Simple Storage Service`: `$0.000057`
  - `AWS Lambda`, `SQS`, `SNS`, `CloudFormation`, `Tax`: **`$0`**
  - **Tổng chi phí lũy kế cả 3 tuần**: **`~$0.049`** (~5 cent, an toàn tuyệt đối trong ngân sách Learner Lab).
- **Minh chứng phiên sáng**: [`w3_03_reconcile_security_cost.png`](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png).
- **Ghi nhận sự cố Vocareum Guardrail sau Run B (`2026-12-24T08:30:27Z` / `15:30:27` giờ VN)**:
  - Trong lượt Run B (`08:24:29–08:24:34Z`), sau khi thử nâng tạm `ticketing-sv2-purchase` lên `ReservedConcurrentExecutions=50` (dựa trên `AccountLimit=1000` trả về từ `aws lambda get-account-settings`), hệ thống Vocareum đã tự động gắn policy `arn:aws:iam::764619658840:policy/voc-cancel-cred` và đặt trạng thái **`AWS account deactivated at 2026-12-24T00:30:27-08:00`**.
  - Giao diện Learner Lab xác nhận **`Used $0 of $50`** (không vượt ngân sách, không phát sinh tài nguyên trả phí ngầm). Do mất quyền truy cập tài khoản sau `08:30:27Z`, không thể chạy đối soát DynamoDB cho Run B, chụp thêm CloudWatch Dashboard sau Run B hay chạy lệnh thủ công hạ `Purchase` về `2` / khôi phục `SNS_TOPIC_ARN` / khóa `POST /purchases` về `AWS_IAM` (tuy nhiên chính trạng thái `deactivated` và `voc-cancel-cred` đã khóa toàn bộ quyền gọi AWS).
  - Đã không nhấn `Reset` và đã gửi email báo cáo sự cố kèm 3 ảnh minh chứng cho GVHD lúc `17:01` ngày `24/12/2026` để xin hướng dẫn xử lý cho Tuần 4.
  - **Minh chứng sự cố**: [`w3_10_vocareum_guardrail_voc_cancel_cred.png`](../../evidence/week-3/sv2/tc09/evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png), [`w3_11_learner_lab_deactivated_zero_cost.png`](../../evidence/week-3/sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png).

---

## 4. Khai báo sử dụng AI (Phân tách rõ phần AI tạo ra vs. phần em tự thực hiện/chỉnh sửa)

- **Công cụ**: Gemini (Antigravity).
- **Phần AI hỗ trợ tạo khung ban đầu**:
  - Đề xuất cấu trúc script dựng CloudWatch Dashboard/Alarms (`week3_setup_monitoring.sh`), template CloudFormation (`week3_cloudformation_core.yaml`), hook mô phỏng lỗi TC04/TC05 (`src/ticket_worker/lambda_function.py`, `week3_test_tc04_tc05.py`), script đối soát 3 bảng (`week3_reconcile.py`) và cặp script chuẩn bị/khóa hạ tầng cho TC09 dựa trên bản thiết kế em đã tự chuẩn bị.
  - Hỗ trợ phân tích log tải `load-20261224-a/b.json`.
- **Phần em tự thực hiện, chỉnh sửa & xác minh trên AWS thật**:
  - Trực tiếp điều phối và thực thi toàn bộ kịch bản trên AWS Learner Lab `764619658840` (`us-east-1`), bổ sung và tự sửa lỗi phát sinh thực tế trên 2 script điều phối TC09 khi phối hợp cùng Tùng:
    - Trong [`infra/week-3/week3_prepare_tc09.sh#L51-L65`](../../../infra/week-3/week3_prepare_tc09.sh#L51-L65): `"# 3. Temporarily suppress SNS email notifications on worker during TC09 (avoid 100 spam emails)"` — khi chạy thực tế trên CloudShell lúc `07:44:44Z`, cú pháp shorthand `Variables={...,SNS_TOPIC_ARN=}` bị AWS CLI báo lỗi `ParamValidation`, nên em đã debug và sửa sang cú pháp JSON chuẩn `--environment '{"Variables":{"EVENTS_TABLE":"ticketing-events","TICKETS_TABLE":"ticketing-tickets","ORDERS_TABLE":"ticketing-orders","SNS_TOPIC_ARN":""}}'`; đồng thời chỉnh bước `"# 4. Temporarily open ONLY POST /purchases (NONE), keep GET routes locked to AWS_IAM, and raise throttling"` để chỉ mở duy nhất route `POST /purchases`, giữ 2 route `GET` khóa `AWS_IAM`.
    - Trong [`infra/week-3/week3_post_tc09_lock_and_cost.sh#L21-L30`](../../../infra/week-3/week3_post_tc09_lock_and_cost.sh#L21-L30): `"# 2. Restore SNS_TOPIC_ARN on ticketing-ticket-worker"` — truy vấn lại ARN topic `ticketing-confirmations` và khôi phục `SNS_TOPIC_ARN=${SNS_TOPIC_ARN}` ngay sau khi đối soát xong.
  - Phối hợp cùng Tùng chạy 2 lượt TC09 (`show-tc09-20261224-a` & `show-tc09-20261224-b`), trực tiếp kiểm chứng CloudWatch Logs, SQS FIFO DLQ message, CloudWatch Dashboard/Alarms, 4 bất biến đối soát DynamoDB (TC04, TC05 và TC09 Run A) và báo cáo Cost Explorer; kiểm soát nghiêm ngặt không khởi chạy tài nguyên tính phí theo giờ; ghi nhận trung thực sự cố Vocareum `voc-cancel-cred` / `AWS account deactivated` (`Used $0 of $50`), bàn giao dữ liệu cho Tùng, tự rà soát lỗi phát sinh trong quá trình thực hành và đã báo cáo tường minh sự cố cho thầy ngày `24/12`; chủ động commit sau khi hoàn thành việc, đã chủ động khắc phục tình trạng để trên máy local và dồn commit lại cùng thời điểm như trước đó.
