# Worklog tuần 1

| Ngày | Thành viên | Vai trò và công việc thực tế | Số giờ | Commit / bằng chứng |
|---|---|---|---:|---|
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 (SV1 - Trưởng nhóm) | Buổi 1: Khởi động AWS Academy Learner Lab (`us-east-1`, Account `764619658840`), kiểm tra `sts get-caller-identity`, xác minh `LabRole` & `LabInstanceProfile`, kiểm tra quota Lambda concurrency và khảo sát Node type ElastiCache (`Demo cache.t4g.micro`). | 2.0 | `docs/reports/sv1_week1_report.docx` (Ảnh 01–05) |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 (SV1 - Trưởng nhóm) | Buổi 2: Thiết kế kiến trúc mạng VPC (`10.20.0.0/16`, 2 Public / 2 Private Subnets across 2 AZs), đường kết nối Lambda -> ElastiCache (`6379`) & DynamoDB VPC Gateway Endpoint (`$0`), chốt phương án IAM dùng `LabRole`. | 2.0 | `docs/architecture/vpc_network_design.md` |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 (SV1 - Trưởng nhóm) | Buổi 3: Triển khai hạ tầng nền qua CloudShell (`ticketing-vpc`, IGW, 4 Subnets, 2 Route Tables, DynamoDB Endpoint, 2 Security Groups) và gắn tag `Project=HighLoadTicketing`, `Owner=24110178`. | 3.0 | `infra/week1_setup_vpc.sh`, `docs/reports/sv1_week1_report.docx` (Ảnh 06–10) |
| 06/12/2026 | Bùi Nguyễn Nhật Duy, 24110178 (SV1 - Trưởng nhóm) | Buổi 4: Đối chiếu 11/11 tài nguyên gắn tag qua `resourcegroupstaggingapi`, xác minh 0 EC2/NAT Gateway/ElastiCache chạy ngầm (chi phí `$0.00`), hoàn thiện báo cáo SV1 và đẩy lên Git. | 1.5 | `infra/week1_verify.sh`, `docs/reports/sv1_week1_report.md` (Ảnh 11) |
| [ngày] | [Họ tên, 24110374 (SV2)] | [Nội dung thực tế SV2] | [giờ] | [SHA hoặc ảnh] |

Tổng giờ sinh viên 1 (`24110178`): **8.5 giờ** / tối thiểu 8 giờ.

Tổng giờ sinh viên 2 (`24110374`): [ ] / tối thiểu 8 giờ.

Việc làm chung: SV1 (`24110178`) phụ trách kiểm tra môi trường Learner Lab, thiết kế mạng VPC/IAM, dựng hạ tầng nền (VPC, Subnets, Route Tables, DynamoDB Endpoint, Security Groups), gắn tags và kiểm tra chi phí `$0.00`. SV2 (`24110374`) phụ trách khởi tạo Git repo, tạo S3, nghiên cứu dịch vụ, thiết kế API/dữ liệu/kịch bản test 500 và tổng hợp báo cáo tuần 1.

AI hỗ trợ:
- **SV1 (`24110178`)**: Sử dụng AI Assistant (Antigravity) để tra cứu cú pháp AWS CLI tạo đồng bộ VPC/Subnets/Security Groups/DynamoDB VPC Endpoint kèm tags, rà soát giới hạn Learner Lab (tối đa 10 concurrent Lambda executions) và chuẩn hóa cấu trúc báo cáo Tuần 1. Toàn bộ lệnh CLI và tài nguyên đã được sinh viên tự chạy, kiểm chứng và chụp bằng chứng trên AWS Account `764619658840`.
- **SV2 (`24110374`)**: [SV2 bổ sung nếu có].
