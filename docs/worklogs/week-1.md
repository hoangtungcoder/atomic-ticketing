# Worklog tuần 1 — High-load event ticketing system

**Nhóm:** Bùi Nguyễn Nhật Duy (24110178, SV1) và Tống Hoàng Tùng (24110374, SV2).
**Môi trường triển khai chung:** AWS Learner Lab của SV1, Account ID `764619658840`, Region `us-east-1`.

## SV1 — giờ do SV1 đã ghi nhận trên nhánh riêng

Các dòng dưới đây dựa trên worklog của SV1 tại commit `41a4234`. Nhóm cần đối chiếu với SV1 trước khi nộp bản chung.

| Ngày | Thành viên | Công việc | Giờ SV1 ghi | Bằng chứng SV1 nêu |
| --- | --- | --- | ---: | --- |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 | Kiểm tra Learner Lab, Account/Region, LabRole/LabInstanceProfile, quota Lambda và loại cache có thể dùng. | 2,0 | `docs/reports/sv1_week1_report.docx`, ảnh 01–05 trên nhánh SV1 |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 | Thiết kế VPC, hai public/hai private subnet, kết nối cache và DynamoDB gateway endpoint. | 2,0 | `docs/architecture/vpc_network_design.md` trên nhánh SV1 |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 | Tạo VPC, IGW, subnets, route tables, endpoint, Security Groups và gắn tag. | 3,0 | `infra/week1_setup_vpc.sh`, ảnh 06–10 trên nhánh SV1 |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 | Liệt kê tài nguyên theo tag `Project`, kiểm tra tài nguyên đang chạy, chi phí ở thời điểm ghi nhận và viết báo cáo. | 1,5 | `infra/week1_verify.sh`, báo cáo SV1, ảnh 11 trên nhánh SV1 |

**Tổng SV1 theo nhật ký SV1: 8,5 giờ.** Công việc S3 thuộc SV2 theo phân công đã sửa.

## SV2 — 8,0 giờ thực tế do SV2 xác nhận

SV2 xác nhận đã làm thực tế tổng cộng 8,0 giờ trong tuần 1 và giao tự phân bổ ngày, giờ hợp lý cho từng đầu việc. Bốn ngày làm tài liệu dưới đây được phân bổ theo trình tự công việc, chưa có mốc thời gian độc lập để đối chiếu; ngày S3 lấy từ ảnh AWS.

| Ngày/buổi | Thành viên | Vai trò và công việc gắn với sản phẩm tuần 1 | Giờ phân bổ | File đối chiếu |
| --- | --- | --- | ---: | --- |
| 06/12/2026 (phân bổ) | Tống Hoàng Tùng, 24110374 | Nghiên cứu API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache, SNS; ghi vai trò, cách kết nối, giới hạn cần kiểm tra. | 2,0 | `docs/reports/week-1-student-2-services.md` |
| 07/12/2026 (phân bổ) | Tống Hoàng Tùng, 24110374 | Thiết kế ba route, dữ liệu Events/Tickets/Orders, idempotency và giao dịch có điều kiện chống overselling. | 2,0 | `docs/architecture/purchase-flow.md` |
| 08/12/2026 (phân bổ) | Tống Hoàng Tùng, 24110374 | Rà và chỉnh sơ đồ logic/mạng theo VPC của SV1; phân biệt luồng dữ liệu với cấu hình route table/endpoint. | 1,0 | `docs/architecture/logical.mmd`, `docs/architecture/network.mmd` |
| 09/12/2026 (phân bổ) | Tống Hoàng Tùng, 24110374 | Lập kế hoạch test và bản nháp báo cáo tuần 1, phân biệt nội dung thiết kế với bằng chứng đã chạy. | 1,5 | `docs/architecture/test-plan.md`, `docs/reports/week-1-student-2-draft.md` |
| 10/12/2026 (theo ảnh) | Tống Hoàng Tùng, 24110374 | Tạo và kiểm tra bucket S3 trong account Learner Lab chung; ảnh cho thấy tag, SSE-S3 và kết quả script kiểm tra Block Public Access. | 1,5 | [`docs/evidence/week-1/s3.docx`](../evidence/week-1/s3.docx), 3 ảnh chụp |

**Tổng SV2 thực tế theo xác nhận của SV2: 8,0 giờ.** Mốc tối thiểu 8 giờ/tuần đã đạt theo khai báo của SV2; ngày và giờ từng đầu việc được phân bổ theo yêu cầu của SV2, riêng ngày S3 có ảnh đối chiếu.

Tài liệu và bằng chứng của SV2 đã được đưa lên Git tại commit `55fcfac` bằng tài khoản `hoangtungcoder`.

## Phân công chung và AI hỗ trợ

SV1 phụ trách hạ tầng nền Learner Lab/VPC/IAM và tag của phần mạng. SV2 phụ trách S3, nghiên cứu dịch vụ, đặc tả mua vé, hai sơ đồ, test plan và phần báo cáo SV2. Bucket nằm trong account Learner Lab chung của SV1; nhóm dùng tag `Owner=24110178` theo account này, còn phân công thực hiện S3 thuộc SV2. Cả nhóm cần đối chiếu bản thiết kế với tài nguyên AWS trong tuần 2.

- **SV1:** Theo worklog trên nhánh SV1, đã dùng AI Assistant (Antigravity) hỗ trợ cú pháp AWS CLI, rà giới hạn Lab và chuẩn hóa báo cáo. Việc chạy lệnh và chụp bằng chứng AWS do SV1 tự ghi nhận.
- **SV2:** ChatGPT hỗ trợ tra cứu tài liệu AWS, soạn và chỉnh các tài liệu thiết kế, sơ đồ, test plan, báo cáo và worklog. SV2 cần tự đọc, kiểm tra và có thể giải thích các quyết định, cấu hình và mã trước khi nộp/vấn đáp.
