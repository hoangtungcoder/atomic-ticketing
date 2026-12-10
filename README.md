# High-load event ticketing system

Dự án môn Điện toán đám mây, nhóm Capstone. Nhóm thiết kế hệ thống bán vé dự kiến dùng API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS để xử lý nhiều yêu cầu mua cùng lúc mà không bán trùng vé.

## Tài liệu và mã nguồn

- `docs/architecture/` lưu sơ đồ và mô tả kiến trúc.
- `docs/worklogs/` lưu nhật ký công việc từng tuần.
- `docs/reports/` lưu báo cáo từng tuần và báo cáo cuối.
- `docs/evidence/` lưu ảnh bằng chứng AWS theo tuần.
- `src/` sẽ lưu mã nguồn API và worker.
- `infra/` lưu script và template hạ tầng.
- `tests/` sẽ lưu kịch bản và kết quả kiểm thử khi triển khai.

Báo cáo tuần 1: [bản Markdown](docs/reports/week-1-group-report.md), [bản Word](docs/reports/week-1-group-report.docx), [tóm tắt theo thành viên và commit](docs/reports/week-1-submission-summary.md), [worklog](docs/worklogs/week-1.md).

Tài nguyên AWS chỉ sử dụng `us-east-1` hoặc `us-west-2`, role có sẵn `LabRole`/`LabInstanceProfile`, và tags `Project`/`Owner`. Ghi cấu hình đã triển khai và kết quả thực tế vào báo cáo. Không commit thông tin đăng nhập, khóa truy cập hoặc dữ liệu nhạy cảm.

Mỗi thành viên commit bằng tài khoản của mình. Công việc làm chung được ghi rõ phần đóng góp của từng người trong worklog.
