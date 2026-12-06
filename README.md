# High-load event ticketing system

Dự án môn Điện toán đám mây, nhóm Capstone. Hệ thống sử dụng API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS để xử lý yêu cầu mua vé đồng thời.

## Tài liệu và mã nguồn

- `docs/architecture/` lưu sơ đồ và mô tả kiến trúc.
- `docs/worklogs/` lưu nhật ký công việc từng tuần.
- `docs/reports/` lưu báo cáo từng tuần và báo cáo cuối.
- `docs/evidence/` lưu ảnh bằng chứng AWS theo tuần.
- `src/` lưu mã nguồn API và worker.
- `infra/` lưu template hạ tầng.
- `tests/` lưu kịch bản và kết quả kiểm thử.

Tài nguyên AWS chỉ sử dụng `us-east-1` hoặc `us-west-2`, role có sẵn `LabRole`/`LabInstanceProfile`, và tags `Project`/`Owner`. Ghi cấu hình đã triển khai và kết quả thực tế vào báo cáo. Không commit thông tin đăng nhập, khóa truy cập hoặc dữ liệu nhạy cảm.

Mỗi thành viên commit bằng tài khoản của mình. Công việc làm chung được ghi rõ phần đóng góp của từng người trong worklog.
