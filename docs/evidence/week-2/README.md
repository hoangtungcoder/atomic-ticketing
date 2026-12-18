# Bằng chứng tuần 2

Hồ sơ gồm 32 ảnh, trong đó có 2 ảnh SV1 bổ sung sau phiên Postman cuối.

- [Bàn giao triển khai phần SV2](../../reports/week-2/sv2-deployment-report.md) có 3 ảnh về các route API Gateway, triển khai CloudShell và trạng thái DynamoDB/SQS trước khi chạy test.
- [Kết quả Postman của SV2](../../reports/week-2/sv2-postman-report.md) có 19 ảnh, mỗi ảnh tương ứng một request.
- [Worklog tuần 2 của nhóm](../../worklogs/week-2.md) ghi công việc của cả hai sinh viên.

## Bằng chứng SV1 (`24110178`)

**Account ID**: `764619658840` | **Region**: `us-east-1` | **Ngày thực hiện**: `14/12/2026`  
Tám ảnh SV1 dưới đây ghi lại quá trình triển khai và kiểm thử thành phần.

| File ảnh | Mốc UTC | Nội dung minh chứng |
| :--- | :---: | :--- |
| [w2_01_core_services_seed.png](sv1/w2_01_core_services_seed.png) | `12:34:26Z` | CloudShell chạy `week2_setup_core.sh` (3 bảng DynamoDB, SQS FIFO + DLQ `maxReceiveCount=3`, SNS Topic `ticketing-confirmations`, ElastiCache Subnet Group) và `week2_seed_data.py` (`show-01`, 100 vé). |
| [w2_02_sns_subscription_confirmed.png](sv1/w2_02_sns_subscription_confirmed.png) | `12:35Z` | Xác nhận đăng ký email SNS (`Subscription confirmed!`, ARN `arn:aws:sns:us-east-1:764619658840:ticketing-confirmations:6b333d87-...`). |
| [w2_03_redis_ready.png](sv1/w2_03_redis_ready.png) | `12:37:39Z` | CloudShell chạy `week2_setup_redis.sh`: cụm ElastiCache Redis OSS `ticketing-redis` (`cache.t4g.micro`, port `6379`) trạng thái `READY`. |
| [w2_04_lambdas_deployed.png](sv1/w2_04_lambdas_deployed.png) | `12:42:13Z` | CloudShell chạy `week2_deploy_sv1_lambdas.sh`: deploy `ticketing-ticket-worker` (`Reserved=3`, SQS FIFO `BatchSize=1`, ngoài VPC) và `ticketing-availability` (`Reserved=2`, trong VPC Private Subnets) dùng `LabRole`. |
| [w2_05_tests_tc10_tc08_tc07.png](sv1/w2_05_tests_tc10_tc08_tc07.png) | `12:52:44Z` | CloudShell chạy `week2_test_sv1_components.py` PASS cả 3 test: **TC10** (`1 CONFIRMED` vs `1 TransactionCanceledException`, `remaining=0`), **TC08** (`CONFIRMED`, `notificationStatus=SENT`), **TC07** (`dynamodb_miss 895.0ms` → `cache_hit 47.3ms`). |
| [w2_06_tc08_sns_email_received.png](sv1/w2_06_tc08_sns_email_received.png) | `12:52:46Z` | Hộp thư `24110178@student.hcmute.edu.vn` nhận email xác nhận từ AWS Notifications (`[HighLoadTicketing] Order Confirmed: ord-tc08-5c6a59`). |
| [w2_07_cleanup_redis_zero_cost.png](sv1/w2_07_cleanup_redis_zero_cost.png) | `12:55:11Z` | CloudShell chạy `week2_cleanup_redis.sh`: xóa `ticketing-redis` (`deleting`), xác nhận 0 EC2 chạy, 0 NAT Gateway. |
| [w2_08_tc07_redis_deleted_fallback.png](sv1/w2_08_tc07_redis_deleted_fallback.png) | `13:03:17Z` | `describe-cache-clusters` trống (0 cụm Redis đang chạy) và `ticketing-availability` trả HTTP `200`, `"source": "dynamodb_fallback"` qua DynamoDB Gateway Endpoint (`$0`). |

## Đối chiếu sau phiên Postman cuối

| Ảnh | Kết quả đọc được |
|---|---|
| [Dọn tài nguyên và khóa API](sv1/post-test/01_cleanup_and_iam_routes.jpg) | CloudShell lúc 04:21:15 UTC ngày 18/12/2026 tại account `764619658840`, region `us-east-1`. Cụm `ticketing-redis` đang `deleting`. Kết quả kiểm tra ghi 0 EC2 đang chạy, 0 NAT Gateway và 0 RDS. Cả ba route của API Gateway có `AuthorizationType=AWS_IAM`. |
| [Đối chiếu SQS sau Postman](sv1/post-test/02_sqs_after_postman.jpg) | Kết quả `GetQueueAttributes` ghi `ApproximateNumberOfMessages=0` và `ApproximateNumberOfMessagesNotVisible=0` tại lúc kiểm tra. Ảnh không hiển thị rõ mã đơn, trạng thái vé, số tồn DynamoDB hay kết quả DLQ. |
