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
| **TC09** *(Phối hợp SV2 — Commit #2)* | 500 concurrent requests / 100 vé (`show-tc09-*`) + đối soát 3 bảng theo `orderId` | Đã chuẩn bị sẵn bộ script điều phối [`infra/week-3/week3_prepare_tc09.sh`](../../../infra/week-3/week3_prepare_tc09.sh) (seed 100 vé, tạm tắt SNS email tránh spam 100 thư, mở API + nâng throttling `50/100`) và [`infra/week-3/week3_post_tc09_lock_and_cost.sh`](../../../infra/week-3/week3_post_tc09_lock_and_cost.sh) (đối soát, khôi phục SNS, khóa `AWS_IAM`, kiểm tra chi phí). Sẽ cập nhật số liệu thực đo trong Commit #2 sau khi chạy cùng SV2 (`24110374`). | *(Cập nhật ở Commit #2)* |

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
- **Minh chứng**: [`w3_03_reconcile_security_cost.png`](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png).

---

## 4. Khai báo sử dụng AI (Phân tách rõ phần AI tạo ra vs. phần sinh viên thực hiện/chỉnh sửa)

- **Công cụ**: Gemini (Antigravity).
- **Phần AI hỗ trợ tạo khung ban đầu**:
  - Đề xuất cấu trúc script dựng CloudWatch Dashboard/Alarms (`week3_setup_monitoring.sh`), template CloudFormation (`week3_cloudformation_core.yaml`), hook mô phỏng lỗi TC04/TC05 (`src/ticket_worker/lambda_function.py`, `week3_test_tc04_tc05.py`), script đối soát 3 bảng (`week3_reconcile.py`) và cặp script chuẩn bị/khóa hạ tầng cho TC09 dựa trên bản thiết kế đã tự chuẩn bị.
- **Phần sinh viên tự thực hiện, chỉnh sửa & xác minh trên AWS thật**:
  - Trực tiếp điều phối và thực thi toàn bộ kịch bản trên AWS Learner Lab `764619658840` (`us-east-1`), bổ sung trực tiếp 2 đoạn lệnh tạm tắt/khôi phục `SNS_TOPIC_ARN` để khớp yêu cầu không gửi 100 email xác nhận trùng lặp khi chạy TC09 cùng SV2:
    - Trong [`infra/week-3/week3_prepare_tc09.sh#L51-L56`](../../../infra/week-3/week3_prepare_tc09.sh#L51-L56): `"# 3. Temporarily suppress SNS email notifications on worker during TC09 (avoid 100 spam emails)"` — gọi `aws lambda update-function-configuration --function-name ticketing-ticket-worker --environment "Variables={EVENTS_TABLE=ticketing-events,TICKETS_TABLE=ticketing-tickets,ORDERS_TABLE=ticketing-orders,SNS_TOPIC_ARN=}"`.
    - Trong [`infra/week-3/week3_post_tc09_lock_and_cost.sh#L21-L30`](../../../infra/week-3/week3_post_tc09_lock_and_cost.sh#L21-L30): `"# 2. Restore SNS_TOPIC_ARN on ticketing-ticket-worker"` — truy vấn lại ARN topic `ticketing-confirmations` và khôi phục `SNS_TOPIC_ARN=${SNS_TOPIC_ARN}` ngay sau khi đối soát xong.
  - Kiểm chứng trực tiếp CloudWatch Logs, SQS FIFO DLQ message, CloudWatch Dashboard/Alarms, 4 bất biến đối soát DynamoDB và báo cáo Cost Explorer; kiểm soát nghiêm ngặt không khởi chạy tài nguyên tính phí theo giờ; chủ động commit sau khi hoàn thành việc, đã chủ động khắc phục tình trạng để trên máy local và dồn commit lại cùng thời điểm như trước đó.
