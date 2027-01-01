# High-load event ticketing system

Dự án môn Điện toán đám mây, nhóm Capstone. Hệ thống bán vé dùng API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS để xử lý yêu cầu mua và ngăn hai đơn cùng mua một vé.

## Hồ sơ theo tuần

| Tuần | Báo cáo nhóm | Hồ sơ nộp | Nhật ký | Bằng chứng |
|---|---|---|---|---|
| 1 | [Nghiên cứu và hạ tầng nền](docs/reports/week-1/group-report.md) | [Tóm tắt tuần 1](docs/reports/week-1/submission-summary.md) | [Worklog tuần 1](docs/worklogs/week-1.md) | [12 ảnh](docs/evidence/week-1/README.md) |
| 2 | [Triển khai và kiểm thử luồng mua](docs/reports/week-2/group-report.md) | [Tóm tắt tuần 2](docs/reports/week-2/submission-summary.md) | [Worklog tuần 2](docs/worklogs/week-2.md) | [32 ảnh](docs/evidence/week-2/README.md) |
| 3 | [Giám sát, retry, DLQ và kiểm thử tải](docs/reports/week-3/group-report.md) | [Tóm tắt tuần 3](docs/reports/week-3/submission-summary.md) | [SV1](docs/worklogs/week-3-sv1.md) · [SV2](docs/worklogs/week-3.md) | [11 ảnh và log TC09](docs/evidence/week-3/README.md) |
| 4 | [Tái dựng, kiểm thử và dọn dẹp](docs/reports/week-4/group-report.md) | [Tóm tắt tuần 4](docs/reports/week-4/submission-summary.md) | [SV1](docs/worklogs/week-4-sv1.md) · [SV2](docs/worklogs/week-4-sv2.md) | [18 ảnh và log](docs/evidence/week-4/sv2/README.md) · [Thư mục video demo](https://drive.google.com/drive/folders/1-zrlb_FyHG8UouI_76ol3tsCg9RVGiN4?usp=sharing) |

## Quy ước thư mục

| Thư mục | Nội dung |
|---|---|
| [docs/architecture](docs/architecture) | Sơ đồ, đặc tả luồng mua và kế hoạch kiểm thử dùng chung. |
| [docs/reports](docs/reports) | Báo cáo Markdown theo `week-N`. Mỗi tuần có `group-report.md` và `submission-summary.md`. |
| [docs/evidence](docs/evidence) | Ảnh theo tuần và thành viên. `README.md` của mỗi tuần dẫn tới ảnh và báo cáo liên quan. |
| [docs/worklogs](docs/worklogs) | Nhật ký của cả nhóm, một file `week-N.md` cho mỗi tuần. |
| [infra](infra) | Script triển khai, chuẩn bị dữ liệu và dọn tài nguyên theo tuần. Chạy lệnh từ thư mục gốc repo. |
| [src](src) | Mã Lambda theo chức năng, dùng chung qua các tuần. |
| [tests](tests) | Script kiểm thử theo tuần. Collection và environment tuần 2 nằm trong [tests/week-2/postman](tests/week-2/postman). |

Tài nguyên AWS chỉ sử dụng `us-east-1` hoặc `us-west-2`, role có sẵn `LabRole`/`LabInstanceProfile`, và tags `Project`/`Owner`. Ghi cấu hình đã triển khai và kết quả thực tế vào báo cáo. Không commit thông tin đăng nhập, khóa truy cập hoặc dữ liệu nhạy cảm.

Mỗi thành viên commit bằng tài khoản của mình. Công việc làm chung được ghi rõ phần đóng góp của từng người trong worklog.
