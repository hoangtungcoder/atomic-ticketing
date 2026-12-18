# Báo cáo Tuần 2 (Phần SV1) — Bùi Nguyễn Nhật Duy (`24110178`)

**Đề tài**: High-load event ticketing system (Group: Capstone)  
**Account ID**: `764619658840` | **Region**: `us-east-1` | **Ngày triển khai & kiểm thử**: `14/12/2026`  
**Thư mục bằng chứng PNG**: [docs/evidence/week-2/](../../evidence/week-2/README.md) (8 ảnh PNG, không dùng file `.docx`)

---

## 1. Tài nguyên cốt lõi đã triển khai trên AWS (`us-east-1`)

Toàn bộ tài nguyên đều dùng **`LabRole`** (không tạo IAM User/Role mới) và gắn tag `Project=HighLoadTicketing`, `Owner=24110178`:

| Dịch vụ | Tên tài nguyên / Cấu hình | Vai trò & Ghi chú | Bằng chứng |
| :--- | :--- | :--- | :--- |
| **DynamoDB** | `ticketing-events`, `ticketing-tickets`, `ticketing-orders` (`PAY_PER_REQUEST`, đã seed `show-01` gồm 100 vé `T-001..T-100`) | Lưu trữ chuẩn (`$0` khi idle), hỗ trợ `TransactWriteItems` có điều kiện. | [w2_01_core_services_seed.png](../../evidence/week-2/sv1/w2_01_core_services_seed.png) |
| **SQS FIFO + DLQ** | `ticketing-purchase.fifo` (Redrive `maxReceiveCount=3`) → `ticketing-purchase-dlq.fifo` | Hấp thụ tải đột biến, giữ thứ tự theo `MessageGroupId=eventId`, chống trùng theo `orderId`. | [w2_01_core_services_seed.png](../../evidence/week-2/sv1/w2_01_core_services_seed.png) |
| **SNS Standard** | `arn:aws:sns:us-east-1:764619658840:ticketing-confirmations` (Email `24110178@student.hcmute.edu.vn` đã **Confirmed**) | Gửi email xác nhận vé bất đồng bộ sau khi đơn chuyển `CONFIRMED`. | [w2_02_sns_subscription_confirmed.png](../../evidence/week-2/sv1/w2_02_sns_subscription_confirmed.png) |
| **ElastiCache (Redis OSS)** | Subnet Group `ticketing-cache-subnets` (`ticketing-private-a/b`) + cụm tạm `ticketing-redis` (`cache.t4g.micro`, port `6379`, `sg-03ad2af5a001a5fc6`) | Test xong TC07 đã **xóa ngay cụm Redis** bằng `week2_cleanup_redis.sh` để giữ budget `$100`. | [w2_03_redis_ready.png](../../evidence/week-2/sv1/w2_03_redis_ready.png), [w2_07_cleanup_redis_zero_cost.png](../../evidence/week-2/sv1/w2_07_cleanup_redis_zero_cost.png) |
| **Lambda (SV1)** | `ticketing-ticket-worker` (ngoài VPC, `Reserved=3`, SQS FIFO trigger `BatchSize=1`, `ReportBatchItemFailures`) & `ticketing-availability` (trong VPC Private Subnets, `sg-073451f232d9d795f`, `Reserved=2`) | Tổng Reserved Concurrency phần SV1 = **5/10** (chừa 5 slot trong trần 10 của Learner Lab cho 2 hàm API của SV2). | [w2_04_lambdas_deployed.png](../../evidence/week-2/sv1/w2_04_lambdas_deployed.png) |

---

## 2. Kết quả kiểm thử thành phần thực tế (`14/12/2026`, UTC `12:52Z – 13:03Z`)

Chạy trực tiếp qua [tests/week-2/week2_test_sv1_components.py](../../../tests/week-2/week2_test_sv1_components.py):

| Test Case | Kịch bản kiểm thử | Kết quả đo thực tế trên AWS | Trạng thái | Bằng chứng |
| :--- | :--- | :--- | :---: | :--- |
| **TC10** | 2 luồng `TransactWriteItems` chạy đồng thời tranh cùng 1 vé `T-001` (`initial=1, remaining=1`) | `ord-tc10-b-6fc379` → **`CONFIRMED` (`65.7 ms`)**; `ord-tc10-a-02e0aa` → **`TransactionCanceledException` (`78.4 ms`)**; `remaining=0`, `status=SOLD` chỉ gắn 1 `orderId` (**0 overselling**). | **PASS** | [w2_05_tests_tc10_tc08_tc07.png](../../evidence/week-2/sv1/w2_05_tests_tc10_tc08_tc07.png) |
| **TC08** | Gửi đơn `ord-tc08-5c6a59` qua `ticketing-purchase.fifo` → `ticketing-ticket-worker` → DynamoDB → SNS | Đơn chuyển `status=CONFIRMED`, `notificationStatus=SENT`; hộp thư nhận email thật `[HighLoadTicketing] Order Confirmed: ord-tc08-5c6a59` lúc `12:52:46Z`. | **PASS** | [w2_05_tests_tc10_tc08_tc07.png](../../evidence/week-2/sv1/w2_05_tests_tc10_tc08_tc07.png), [w2_06_tc08_sns_email_received.png](../../evidence/week-2/sv1/w2_06_tc08_sns_email_received.png) |
| **TC07 (Hit/Miss)** | Gọi `ticketing-availability` 2 lần liên tiếp khi `ticketing-redis` đang chạy (TTL 15s) | Call #1: `895.0 ms`, `source="dynamodb_miss"`, `remaining=99`; Call #2: **`47.3 ms`**, `source="cache_hit"`, `remaining=99` (**giảm độ trễ ~19 lần**). | **PASS** | [w2_05_tests_tc10_tc08_tc07.png](../../evidence/week-2/sv1/w2_05_tests_tc10_tc08_tc07.png) |
| **TC07 (Fallback)** | Xóa hoàn toàn `ticketing-redis` (`describe-cache-clusters` trống) rồi gọi lại `ticketing-availability` | Trả **HTTP `200`**, `source="dynamodb_fallback"`, `remaining=99` lúc `13:03:17Z` — chứng minh Lambda trong Private Subnet tự đọc DynamoDB qua Gateway Endpoint (`$0`) không cần NAT Gateway. | **PASS** | [w2_08_tc07_redis_deleted_fallback.png](../../evidence/week-2/sv1/w2_08_tc07_redis_deleted_fallback.png) |

---

## 3. Kiểm soát chi phí & Bàn giao cho SV2 (`24110374`)

- **Dọn dẹp sau phiên test**: Đã chạy `infra/week-2/week2_cleanup_redis.sh` và xác minh **0 EC2**, **0 NAT Gateway**, **0 ElastiCache** chạy ngầm ([w2_07_cleanup_redis_zero_cost.png](../../evidence/week-2/sv1/w2_07_cleanup_redis_zero_cost.png), [w2_08_tc07_redis_deleted_fallback.png](../../evidence/week-2/sv1/w2_08_tc07_redis_deleted_fallback.png)).
- **Thông số bàn giao để SV2 nối `Purchase Lambda`, `Order Query Lambda` & `API Gateway`**:
  - DynamoDB Tables: `ticketing-events`, `ticketing-tickets`, `ticketing-orders`
  - SQS FIFO Queue: `ticketing-purchase.fifo`
  - Lambda Availability sẵn có để gắn route `GET /events/{eventId}/availability`: `ticketing-availability`
  - Quota Reserved Concurrency còn lại cho 2 hàm API của SV2: **≤ 5** (trong trần 10 của Learner Lab).

---

## 4. Khai báo sử dụng AI (Phần SV1)

- **Công cụ**: Gemini (Antigravity).
- **Mục đích**: Hỗ trợ soạn thảo script triển khai AWS CLI/Python và trao đổi kiến thức kỹ thuật liên quan đến công việc kiểm thử thành phần (TC07, TC08, TC10).
- **Phần sinh viên thực hiện và xác nhận**: Trực tiếp triển khai toàn bộ tài nguyên trên AWS Learner Lab Account `764619658840`, xử lý các lỗi phát sinh trong quá trình chạy thực tế (tham số JSON SQS CLI, thời điểm kiểm tra fallback sau khi xóa Redis), chụp và chuẩn hóa 8 ảnh bằng chứng PNG, dọn dẹp ElastiCache giữ ngân sách và hoàn thiện nội dung báo cáo.
