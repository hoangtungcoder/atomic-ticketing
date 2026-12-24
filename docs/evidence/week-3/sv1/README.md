# Bằng chứng Tuần 3 — SV1 (`24110178`)

**AWS Account ID**: `764619658840` | **Region**: `us-east-1` | **Ngày chụp**: `2026-12-24` (UTC `04:28–04:37`)

| Tệp PNG | Thời điểm (UTC) | Nội dung minh chứng |
| :--- | :---: | :--- |
| [`w3_01_monitoring_cfn_worker_update.png`](./w3_01_monitoring_cfn_worker_update.png) | `04:28:28Z` | CloudWatch Dashboard & 3 Alarms tạo thành công, `aws cloudformation validate-template` hợp lệ (`week3_cloudformation_core.yaml`), cập nhật `ticketing-ticket-worker` & bật lại SQS FIFO trigger. |
| [`w3_02_tc04_tc05_cloudwatch_logs.png`](./w3_02_tc04_tc05_cloudwatch_logs.png) | `04:31:07Z` | Kết quả `[PASS] TC04` (`show-tc04-b73b68`, retry lần 2 `CONFIRMED`, không trừ tồn kho 2 lần), `[PASS] TC05` (`show-tc05-e51704`, lỗi 3 lần đẩy vào DLQ `f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3`), khôi phục `VisibilityTimeout=60s` và 5 dòng CloudWatch Logs `/aws/lambda/ticketing-ticket-worker`. |
| [`w3_03_reconcile_security_cost.png`](./w3_03_reconcile_security_cost.png) | `04:32:23Z` | Đối soát 3 bảng DynamoDB (`Orders/Tickets/Events` theo `orderId`) đạt 4/4 bất biến (`mismatches=0`), kiểm tra `EC2=0 | NAT_GW=0 | REDIS=0 | RDS=0`, 3 route API Gateway khóa `AWS_IAM`, 3 Alarm `OK`, và Cost Explorer tháng 12 tổng `~$0.049`. |
| [`w3_04_cw_dashboard_console.png`](./w3_04_cw_dashboard_console.png) | `04:34 UTC` | Giao diện AWS Console **CloudWatch Dashboard** `HighLoadTicketing-Dashboard` (`1h`, UTC) hiển thị đồ thị Lambda Invocations/Errors, Duration (`p95 = 223.6 ms`) và DynamoDB WCU tại mốc `04:30 UTC`. |
| [`w3_05_sqs_dlq_message_console.png`](./w3_05_sqs_dlq_message_console.png) | `04:35 UTC` | Giao diện AWS Console **SQS** `ticketing-purchase-dlq.fifo` poll thực tế message lỗi TC05 (`f22ec39a-bf08-4d7d-a4cc-aa77a86cfca3`) với JSON Body `orderId=ord-tc05-be44d9`, `eventId=show-tc05-e51704`, `simulateError=true`. |
| [`w3_06_cw_alarms_console.png`](./w3_06_cw_alarms_console.png) | `04:36 UTC` | Giao diện AWS Console **CloudWatch Alarms** hiển thị đủ 3 alarm `HighLoadTicketing-DLQ-NotEmpty`, `HighLoadTicketing-Worker-Errors`, `HighLoadTicketing-Worker-Throttles` trên tài khoản `7646-1965-8840`. |
