# High-load event ticketing system · Kết quả tuần 2

- Repository [atomic-ticketing](https://github.com/hoangtungcoder/atomic-ticketing), nhánh [week2/sv2-integration](https://github.com/hoangtungcoder/atomic-ticketing/tree/week2/sv2-integration).
- Hồ sơ gồm [báo cáo nhóm](https://github.com/hoangtungcoder/atomic-ticketing/blob/week2/sv2-integration/docs/reports/week-2/group-report.md), [worklog](https://github.com/hoangtungcoder/atomic-ticketing/blob/week2/sv2-integration/docs/worklogs/week-2.md) và [danh mục 32 ảnh](https://github.com/hoangtungcoder/atomic-ticketing/blob/week2/sv2-integration/docs/evidence/week-2/README.md).
- Thời lượng theo worklog là **16 giờ 45 phút**, gồm SV1 8 giờ 30 phút và SV2 8 giờ 15 phút.

## 1. Commit minh chứng

- [`c5f4fe8`](https://github.com/hoangtungcoder/atomic-ticketing/commit/c5f4fe8842fe84e0f960f17b4959880f74ea9a5c) · SV1 bổ sung hạ tầng tuần 2, Worker Lambda, Availability Lambda, script kiểm thử thành phần và 8 ảnh.
- [`38608ec`](https://github.com/hoangtungcoder/atomic-ticketing/commit/38608ec58a892d21d9912db60bd4d2e980d05bf4) · Bổ sung hai Lambda của SV2, script CloudShell, bộ Postman, 19 ảnh kiểm thử và 3 ảnh bàn giao trên nhánh chứa phần SV1.
- [`32b7d4c`](https://github.com/hoangtungcoder/atomic-ticketing/commit/32b7d4c7bc8af316cdbec585f4b0bd7c80f47928) · Cập nhật worklog theo báo cáo Postman Desktop.
- [`f27f326`](https://github.com/hoangtungcoder/atomic-ticketing/commit/f27f326502b909bf691bbec89c59d1c96ba5cba6) · Chuẩn hóa thư mục, bổ sung báo cáo nhóm tuần 2 và sửa bước xác nhận của script CloudShell.

## 2. SV1 · Bùi Nguyễn Nhật Duy · 24110178

SV1 dựng ba bảng DynamoDB, SQS FIFO và FIFO DLQ, SNS Standard và Redis trên Learner Lab tại `us-east-1`. SV1 triển khai Worker Lambda và Availability Lambda, chạy TC10 kiểm tra tranh vé bằng giao dịch DynamoDB, TC07 kiểm tra cache miss/hit/fallback và TC08 xác nhận email SNS. SV1 cũng triển khai gói API của SV2 trên CloudShell và bàn giao stage `week2`. [Báo cáo SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/f27f326502b909bf691bbec89c59d1c96ba5cba6/docs/reports/week-2/sv1-report.md) · [Bàn giao AWS](https://github.com/hoangtungcoder/atomic-ticketing/blob/f27f326502b909bf691bbec89c59d1c96ba5cba6/docs/reports/week-2/sv2-deployment-report.md)

## 3. SV2 · Tống Hoàng Tùng · 24110374

SV2 viết Purchase Lambda và Order Query Lambda, chuẩn bị script nối ba route API Gateway và dữ liệu thử. Bộ Postman Desktop đã chạy đủ **19 request** và ghi nhận **67 assertion đạt** sau khi sửa mã đơn của 05.1 và chạy lại. Ca tranh vé có một đơn `CONFIRMED` và một đơn `TICKET_TAKEN`. Ca gửi lại đơn giữ nguyên mã đơn và số tồn chỉ giảm một lần. [Bộ Postman](https://github.com/hoangtungcoder/atomic-ticketing/blob/f27f326502b909bf691bbec89c59d1c96ba5cba6/tests/week-2/postman/README.md) · [Báo cáo và 19 ảnh](https://github.com/hoangtungcoder/atomic-ticketing/blob/f27f326502b909bf691bbec89c59d1c96ba5cba6/docs/reports/week-2/sv2-postman-report.md)

## 4. Phạm vi đã bàn giao

Hồ sơ có 8 ảnh kiểm thử thành phần SV1, 3 ảnh triển khai AWS, 19 ảnh Postman và 2 ảnh đối chiếu sau phiên cuối. Ảnh CloudShell xác nhận ba route đã về `AWS_IAM` và Redis ở trạng thái `deleting` tại thời điểm chụp. Hai bộ đếm xấp xỉ của SQS cùng bằng 0. TC04 retry, TC05 DLQ và bài tải 500 request TC09 còn chờ kiểm thử. [Ảnh dọn tài nguyên](https://github.com/hoangtungcoder/atomic-ticketing/blob/week2/sv2-integration/docs/evidence/week-2/sv1/post-test/01_cleanup_and_iam_routes.jpg) · [Ảnh đối chiếu SQS](https://github.com/hoangtungcoder/atomic-ticketing/blob/week2/sv2-integration/docs/evidence/week-2/sv1/post-test/02_sqs_after_postman.jpg)

## 5. Khai báo sử dụng AI

SV1 dùng Gemini trong Antigravity để hỗ trợ script và kiểm thử thành phần. SV2 dùng ChatGPT Codex để hỗ trợ script, collection, thao tác Postman và tổng hợp hồ sơ. Nguồn kết quả là ảnh triển khai AWS, ảnh kiểm thử thành phần và kết quả Postman Desktop.
