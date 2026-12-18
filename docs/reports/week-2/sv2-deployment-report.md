# Báo cáo Hoàn thành Triển khai Script SV2 (Tuần 2) — Bàn giao chạy Postman

- **Người thực hiện triển khai** · SV1, Bùi Nguyễn Nhật Duy (`24110178`)
- **Người nhận bàn giao** · SV2, Tống Hoàng Tùng (`24110374`)
- **Môi trường AWS** · Learner Lab Account `764619658840` | Region `us-east-1` (`N. Virginia`)
- **Thời điểm hoàn tất và đối chiếu** · `17/12/2026` (`13:45Z – 15:40Z` UTC / `20:45 – 22:40` giờ VN)

---

## 1. Thông số kết nối Postman (sẵn sàng chạy ngay)

| Tham số | Giá trị thực tế |
| :--- | :--- |
| **Postman `baseUrl`** | `https://l76kmii5u3.execute-api.us-east-1.amazonaws.com/week2` |
| **HTTP API Gateway** | `ticketing-sv2-week2` (API ID: `l76kmii5u3`, Stage: `week2`) |
| **Authorization** | `NONE` (chế độ `--public`, đang mở tạm trong phiên test) |
| **`eventId` thử nghiệm** | `show-sv2-1ad422385419` |
| **Vé khả dụng (`AVAILABLE`)** | `T-001` và `T-002` (`initial = 2`, `remaining = 2`) |
| **3 Route đã cấu hình** | `POST /purchases` → `ticketing-sv2-purchase`<br>`GET /purchases/{orderId}` → `ticketing-sv2-order-query`<br>`GET /events/{eventId}/availability` → `ticketing-availability` |

---

## 2. Các bước đã thực hiện & kết quả xác minh

1. **Triển khai gói `week2-sv2-cloudshell.zip` trên AWS CloudShell**:
   - Đã chạy `bash infra/week-2/week2_deploy_sv2_cloudshell.sh --public` đúng tài khoản `764619658840`, region `us-east-1`, dùng `LabRole` và gắn tag `Project=HighLoadTicketing`, `Owner=24110374`.
   - Đã tạo 2 hàm Lambda SV2 (`ticketing-sv2-purchase`, `ticketing-sv2-order-query`, mỗi hàm `Reserved Concurrency = 2` → tổng toàn nhóm `9/10` trong giới hạn Learner Lab).
   - Giữ nguyên mã, cấu hình VPC và concurrency của 2 hàm SV1 (`ticketing-ticket-worker`, `ticketing-availability`), không chạm vào sự kiện `show-01`.
2. **Phát hiện & khôi phục SQS FIFO Trigger**:
   - Khi kiểm tra trước lúc deploy, trigger SQS FIFO (`arn:aws:sqs:us-east-1:764619658840:ticketing-purchase.fifo`) gắn trên `ticketing-ticket-worker` đang ở trạng thái **`Disabled`** (tự tắt sau khi đóng phiên Lab ngày `14/12`).
   - Đã chạy `aws lambda update-event-source-mapping --enabled` (UUID `17582551-34ed-4d01-b51d-b03b10eecff6`) và xác minh trạng thái đã chuyển về **`Enabled`** (`BatchSize = 1`).
3. **Trạng thái dữ liệu & hàng đợi trước khi SV2 chạy Postman (`15:40 UTC`)**:
   - `ticketing-events` (`show-sv2-1ad422385419`): `status = OPEN`, `initial = 2`, `remaining = 2`.
   - `ticketing-tickets`: `T-001` = `AVAILABLE`, `T-002` = `AVAILABLE` (chưa tiêu thụ vé nào).
   - `ticketing-orders` (lọc `show-sv2-1ad422385419`): `0` đơn.
   - `ticketing-purchase.fifo` & `ticketing-purchase-dlq.fifo`: `0` message tồn đọng.
   - **ElastiCache Redis**: đang tắt theo phần dọn dẹp Tuần 2 của SV1 nên route `GET /events/{eventId}/availability` hoạt động ở chế độ fallback đọc trực tiếp DynamoDB qua Gateway Endpoint (`$0`, trả `source: "dynamodb_fallback"`).

---

## 3. Bằng chứng triển khai

| File ảnh | Nội dung minh chứng |
| :--- | :--- |
| [01_apigw_sv2_routes.png](../../evidence/week-2/sv2/deployment/01_apigw_sv2_routes.png) | API Gateway Console (`ticketing-sv2-week2`, `l76kmii5u3`) hiển thị đủ 3 route (`POST /purchases`, `GET /purchases/{orderId}`, `GET /events/{eventId}/availability`), Account ID `7646-1965-8840`, Region `us-east-1`. |
| [02_cloudshell_deploy_and_sqs_enabled.png](../../evidence/week-2/sv2/deployment/02_cloudshell_deploy_and_sqs_enabled.png) | CloudShell output chạy `week2_deploy_sv2_cloudshell.sh --public` in `Postman baseUrl`, `eventId`, `ticketId` và xác nhận bật lại SQS FIFO trigger của `ticketing-ticket-worker` lên **`Enabled`**. |
| [03_pretest_state_ddb_sqs_apigw.png](../../evidence/week-2/sv2/deployment/03_pretest_state_ddb_sqs_apigw.png) | Kiểm tra trước khi test (`15:16 UTC`): `show-sv2-1ad422385419` (`remaining = 2`), `T-001` & `T-002` `AVAILABLE`, `0` đơn hàng, `0` SQS/DLQ message, 3 route API Gateway `AuthorizationType = NONE`. |

---

## 4. Lưu ý sau khi SV2 chạy Postman xong
- Sau khi hoàn tất các ca test Postman, SV2 gửi lại danh sách `orderId` cần đối chiếu (DynamoDB / CloudWatch / SQS-DLQ) và báo SV1 chạy lại `bash infra/week-2/week2_deploy_sv2_cloudshell.sh --iam` để khóa quyền công khai stage `week2` về `AWS_IAM`.
