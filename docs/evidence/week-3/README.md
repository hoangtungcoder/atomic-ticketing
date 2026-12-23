# Bằng chứng tuần 3

## TC09 · Bản chuẩn bị ngày 23/12/2026

Bộ script đã sẵn sàng để chuẩn bị lượt tải. Kết quả TC09 trên AWS sẽ được thêm sau khi SV1 và SV2 chạy trên event thử đã bàn giao. [Cách chuẩn bị, chạy và đối soát](../../../tests/week-3/README.md)

| Bằng chứng cần lưu | Nội dung đối chiếu |
|---|---|
| Preflight, raw load và đối soát cuối | Event ID, run ID, Account ID, Region, giờ UTC, trạng thái HTTP, độ trễ và liên kết `orderId` ở ba bảng. |
| Ảnh CloudWatch và SQS | Cửa sổ thời gian của lượt chạy, lỗi, throttles, queue và DLQ trước và sau khi worker xử lý. |
| Ảnh Security và Automation | Cấu hình rate/burst, reserved concurrency, route sau khi khôi phục IAM và kết quả kiểm tra mẫu IaC do SV1 bàn giao. |
