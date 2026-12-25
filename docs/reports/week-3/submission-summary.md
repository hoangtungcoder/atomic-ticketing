# High-load event ticketing system · Kết quả tuần 3

**Nhóm Capstone** · Bùi Nguyễn Nhật Duy (24110178, SV1) và Tống Hoàng Tùng (24110374, SV2)

Nhóm đã chạy đạt TC04 và TC05 trên AWS Learner Lab `764619658840`, Region `us-east-1`. TC09 có hai lượt 500 yêu cầu. Run A đối soát đủ 112 đơn được tiếp nhận và không phát hiện bán trùng. Run B tiếp nhận 435 lượt. Vocareum vô hiệu hóa tài khoản sau Run B, nên chưa có đối soát cuối của lượt này. [Báo cáo nhóm tuần 3](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-3/group-report.md)

## 1. Phân công và bằng chứng

- **SV1 · 8 giờ thực tế** dựng CloudWatch Dashboard và ba alarm, kiểm tra mẫu CloudFormation bằng `validate-template`, triển khai Worker và chạy TC04/TC05. TC04 xác nhận đơn ở lần nhận thứ hai. TC05 đưa message vào FIFO DLQ sau ba lần lỗi, tồn giữ nguyên. [Báo cáo SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-3/sv1-report.md) · [Nhật ký SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/worklogs/week-3-sv1.md) · [Ảnh CloudWatch, DLQ và IaC](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv1/README.md)
- **SV2 · 8 giờ thực tế** chuẩn bị script phát tải và đối soát, chạy hai lượt TC09, lưu JSON, đối chiếu dữ liệu Run A đã bàn giao và tổng hợp Security Audit. [Nhật ký SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/worklogs/week-3.md) · [Danh mục bằng chứng TC09](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/README.md)

## 2. Kết quả TC09

| Chỉ số | Run A | Run B |
|---|---:|---:|
| Lượt thử gửi | 500 | 500 |
| HTTP 202 có mã đơn | 112 | 435 |
| HTTP 503 | 388 | 65 |
| HTTP 429 / timeout | 0 / 0 | 0 / 0 |
| p50 / p95 / p99, giây | 9,81 / 11,34 / 11,50 | 3,90 / 4,17 / 4,23 |

Run A đạt bốn bất biến với 74 vé bán, 38 đơn `TICKET_TAKEN` và 26 vé còn lại. Run B chưa đạt mục tiêu 500/500 phản hồi tiếp nhận và chưa đối soát được ba bảng. [Đối soát Run A](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv2/tc09/reconcile-20261224-a-summary.json) · [Log Run A](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv2/tc09/load-20261224-a.json) · [Log Run B](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv2/tc09/load-20261224-b.json)

## 3. Security Audit và kế hoạch tuần 4

Trong TC09, chỉ route `POST /purchases` mở tạm, hai route GET giữ `AWS_IAM`. Learner Lab của SV1 báo tài khoản bị vô hiệu hóa lúc 08:30:27 UTC ngày 24/12. CloudShell từ chối quyền tạo môi trường, nên nhóm chưa xác minh được cấu hình khôi phục sau Run B. Hai ảnh này là bằng chứng cho sự cố truy cập. Tuần 4 nhóm sẽ chuyển sang **Learner Lab của SV2** theo quyền được cấp, xác minh hạn mức trên tài khoản mới và dựng lại hạ tầng. [Ảnh CloudShell bị chặn](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv2/tc09/evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png) · [Ảnh tài khoản bị khóa](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-3/sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png)

## 4. Commit và khai báo AI

- SV1 [`b0b51fa`](https://github.com/hoangtungcoder/atomic-ticketing/commit/b0b51fa3faa534d9826d9c293e92953df7097b3d) thêm monitoring, IaC và TC04/TC05. [`224fd46`](https://github.com/hoangtungcoder/atomic-ticketing/commit/224fd460a3650b909815044a9905fb09ffd5a042) cập nhật bàn giao sau TC09.
- SV2 [`095330f`](https://github.com/hoangtungcoder/atomic-ticketing/commit/095330f5e3a8dccbd55e8f84f12087121d529125) chuẩn bị script phát tải và đối soát. [`08bae79`](https://github.com/hoangtungcoder/atomic-ticketing/commit/08bae79c3090758d826dbaa86f1b5649a8264517) lưu kết quả hai lượt và đối soát Run A. Hồ sơ hoàn thiện ngày 25/12 nằm trong [lịch sử báo cáo tuần 3](https://github.com/hoangtungcoder/atomic-ticketing/commits/main/docs/reports/week-3).

Sinh viên 1 dùng Gemini để tạo khung script và mẫu IaC, sau đó tự sửa cấu hình SNS, giới hạn route mở tạm, chạy trên CloudShell và chụp ảnh minh chứng. Sinh viên 2 dùng Codex để hỗ trợ viết script kiểm thử, sau đó tự kiểm tra, tự chạy hai lượt tải TC09, lưu log gốc và tổng hợp hồ sơ đối chiếu cùng phần SV1 bàn giao. [Chi tiết khai báo và phân công](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-3/group-report.md)
