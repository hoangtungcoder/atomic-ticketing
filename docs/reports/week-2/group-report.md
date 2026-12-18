# Báo cáo nhóm tuần 2 · High-load event ticketing system

**Nhóm Capstone · 12–18/12/2026 · AWS Learner Lab `764619658840` · `us-east-1`**

Nhóm đã triển khai ba route trên stage `week2` và kiểm tra luồng mua vé trên AWS. SV1 kiểm thử giao dịch DynamoDB, Redis và SNS ở cấp thành phần. SV2 chạy đủ 19 request trong Postman Desktop, ghi nhận 67 assertion đạt sau khi chạy lại ca SNS. Hồ sơ có 32 ảnh, gồm 8 ảnh kiểm thử thành phần, 3 ảnh bàn giao triển khai, 19 ảnh Postman và 2 ảnh kiểm tra sau phiên cuối. [Danh mục bằng chứng](../../evidence/week-2/README.md)

## Phân công và kết quả bàn giao

| Thành viên | Phần thực hiện | Hồ sơ |
|---|---|---|
| Bùi Nguyễn Nhật Duy · 24110178 · SV1 | Dựng DynamoDB, SQS FIFO/DLQ, SNS và Redis. Viết Worker Lambda và Availability Lambda, chạy kiểm thử thành phần và triển khai gói API của SV2 trong Learner Lab. | [Báo cáo SV1](sv1-report.md), [bàn giao triển khai](sv2-deployment-report.md) |
| Tống Hoàng Tùng · 24110374 · SV2 | Viết Purchase Lambda và Order Query Lambda, chuẩn bị script CloudShell cho API Gateway và dữ liệu thử, xây dựng collection và kiểm thử qua stage `week2`. | [Script triển khai](../../../infra/week-2/week2_deploy_sv2_cloudshell.sh), [bộ Postman](../../../tests/week-2/postman/README.md), [kết quả Postman](sv2-postman-report.md) |

Worklog ghi 8 giờ 30 phút cho SV1 và 8 giờ 15 phút cho SV2, tổng cộng 16 giờ 45 phút. [Worklog tuần 2](../../worklogs/week-2.md)

## Luồng mua vé đã triển khai

| Route | Lambda | Kết quả và dữ liệu xử lý |
|---|---|---|
| `POST /purchases` | `ticketing-sv2-purchase` | Kiểm tra đầu vào và `Idempotency-Key`, ghi đơn `PENDING`, gửi SQS FIFO. Khi SQS tiếp nhận, API trả `202` cùng `orderId`. |
| `GET /purchases/{orderId}` | `ticketing-sv2-order-query` | Đọc đơn từ DynamoDB để trả trạng thái và thông tin thông báo. |
| `GET /events/{eventId}/availability` | `ticketing-availability` | Đọc Redis khi có dữ liệu trong TTL, đọc DynamoDB khi cache miss hoặc Redis không khả dụng. |

Worker lấy message từ `ticketing-purchase.fifo` theo nhóm `eventId` và dùng giao dịch DynamoDB để cập nhật vé, đơn và số tồn. Đơn thành công chuyển sang `CONFIRMED` trước khi worker gửi thông báo SNS. Stage dùng `NONE` trong phiên Postman. Hai Lambda của SV2 có reserved concurrency 2 mỗi hàm. Worker và Availability của SV1 lần lượt dùng 3 và 2, tổng mức đặt trước là 9 trên giới hạn 10 của Learner Lab được ghi trong bàn giao. [Ảnh triển khai và cấu hình](sv2-deployment-report.md)

## Kết quả đã quan sát

Ngày 14/12, SV1 gửi hai giao dịch đồng thời cho cùng một vé trong TC10. Một giao dịch xác nhận thành công, giao dịch còn lại bị hủy và tồn cuối bằng 0. Trong TC07, hai lần đọc liên tiếp đi từ `dynamodb_miss` đến `cache_hit`. Sau khi xóa Redis của phiên này, Availability trả `200` với `dynamodb_fallback`. TC08 có đơn `CONFIRMED`, trạng thái `SENT` và ảnh email nhận thực tế khớp mã đơn của ca kiểm thử thành phần. [Kết quả thành phần SV1](sv1-report.md)

| Folder Postman | Request | Kết quả qua API Gateway |
|---|---:|---|
| 01 · Luồng mua và gửi lại | 9 | Tạo đơn `202`, tra được `CONFIRMED`. Gửi lại cùng khóa và payload trả cùng mã đơn, đổi payload trả `409`. Tồn từ 2 xuống 1. Các phản hồi `400` và `404` đúng với ca kiểm tra đầu vào. |
| 02 · Tranh cùng một vé | 3 | Hai yêu cầu được tiếp nhận. Một đơn `CONFIRMED`, một đơn `TICKET_TAKEN`, tồn về 0. |
| 03 · Hết vé | 4 | Worker trả trạng thái `SOLD_OUT` cho đơn thử và tồn vẫn bằng 0. |
| 04 · Nguồn dữ liệu cache | 2 | Đọc DynamoDB lần đầu và trúng Redis lần sau, số tồn khớp. |
| 05 · SNS | 1 | Request 05.1 trả `200` với `CONFIRMED` và `notificationStatus=SENT` sau khi sửa biến `snsOrderId`. |

Folder 01 có 29 assertion đạt. Lượt chạy folder 02–05 có 35 assertion đạt ở folder 02–04 và một lỗi `404` ở 05.1 do chép sai mã đơn. Lần chạy lại 05.1 với mã lấy từ log 01.5 đạt cả 3 assertion. Tổng 67 gồm các assertion chạy lặp khi Postman chờ trạng thái thay đổi. Ảnh email của SV1 thuộc đơn TC08 của phiên kiểm thử thành phần. [Chi tiết lần chạy và từng ảnh Postman](sv2-postman-report.md)

## Kiểm tra AWS sau phiên Postman cuối

Ảnh SV1 chụp lúc 04:21:15 UTC ngày 18/12/2026 ghi cả ba route ở chế độ `AWS_IAM`. Cụm Redis đang `deleting` và các bộ đếm EC2 đang chạy, NAT Gateway và RDS đều bằng 0. Mốc trong ảnh ghi nhận quá trình xóa Redis đang diễn ra. [Ảnh dọn tài nguyên](../../evidence/week-2/sv1/post-test/01_cleanup_and_iam_routes.jpg)

Hai bộ đếm xấp xỉ của SQS đều bằng 0 khi SV1 kiểm tra, gồm số message có thể nhận và số message đang xử lý. Kết quả đối soát từng đơn, vé và số tồn vẫn cần dữ liệu DynamoDB đầy đủ. [Ảnh đối chiếu SQS](../../evidence/week-2/sv1/post-test/02_sqs_after_postman.jpg)

## Việc chuyển sang tuần 3

- Chạy TC04 và TC05 với lỗi có kiểm soát, lưu CloudWatch Logs, trạng thái đơn, tồn kho và bằng chứng message vào FIFO DLQ.
- Đối chiếu dữ liệu sau các ca API với Orders, Tickets và Events theo `orderId`. Chuẩn bị script tải và theo dõi số request bị giới hạn trước khi chạy bài tải 500 request TC09.

## Khai báo sử dụng AI

SV1 dùng Gemini trong Antigravity để hỗ trợ soạn script và trao đổi về kiểm thử thành phần. SV2 dùng ChatGPT Codex để hỗ trợ mã nguồn, script CloudShell, collection, thao tác Postman và tổng hợp tài liệu. Báo cáo bàn giao ghi SV1 trực tiếp triển khai trên Learner Lab. Báo cáo Postman lưu kết quả quan sát từ API của nhóm. [Nhật ký của hai thành viên](../../worklogs/week-2.md)
