# Báo cáo Tuần 1 — Sinh viên 1 (24110178)
**Đề tài**: High-load event ticketing system  
**Môn học**: Cloud Computing đợt 2 - HK1 2026-2027  
**Account ID**: `764619658840` | **Region**: `us-east-1` | **Ngày thực hiện**: 06/12/2026

---

## 1. Worklog cá nhân Tuần 1 (SV1 — 24110178, Trưởng nhóm)

| Buổi | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| Buổi 1 | 2.0 giờ | Khởi động AWS Academy Learner Lab, kiểm tra `sts get-caller-identity`, xác minh `LabRole` & `LabInstanceProfile`, kiểm tra quota Lambda concurrency và các Node type ElastiCache được phép. | Ảnh CLI `sts`, `LabRole`, `lambda get-account-settings`, ảnh ElastiCache (`Demo cache.t4g.micro`). |
| Buổi 2 | 2.0 giờ | Thiết kế kiến trúc mạng VPC (`10.20.0.0/16`), phân chia 2 Public / 2 Private Subnets across 2 AZs, thiết kế đường kết nối Lambda -> ElastiCache & DynamoDB VPC Endpoint, chốt phương án dùng `LabRole`. | Tài liệu thiết kế mạng & IAM, sơ đồ luồng kết nối. |
| Buổi 3 | 3.0 giờ | Triển khai hạ tầng nền trên `us-east-1` qua AWS CloudShell: tạo VPC, IGW, 4 Subnets, 2 Route Tables, DynamoDB Gateway Endpoint, 2 Security Groups và gắn tag `Project=HighLoadTicketing`, `Owner=24110178`. | Ảnh VPC Resource Map, bảng `DescribeSubnets`, `DescribeSecurityGroups`. |
| Buổi 4 | 1.5 giờ | Đối chiếu toàn bộ 11 tài nguyên đã gắn tag qua `resourcegroupstaggingapi`, kiểm tra 0 EC2/NAT Gateway/ElastiCache chạy ngầm (chi phí `$0.00`), tổng hợp tài liệu và commit GitHub. | Ảnh `GetResources` + kiểm tra chi phí `$0.00`, commit GitHub. |
| **Tổng** | **8.5 giờ** | | |

---

## 2. Giải thích luồng (Flow) & Thiết kế Hạ tầng Tuần 1

### 2.1. Kiểm tra môi trường & IAM (`LabRole`)
- Môi trường triển khai cố định tại region `us-east-1` (Account `764619658840`).
- Tuân thủ quy định Learner Lab không tạo IAM user/role mới; toàn bộ Lambda functions sẽ sử dụng **`LabRole`** (`arn:aws:iam::764619658840:role/LabRole`) và EC2 test tải (nếu có) dùng **`LabInstanceProfile`**.
- `aws lambda get-account-settings` trả về `ConcurrentExecutions: 1000` ở mức API, tuy nhiên tài liệu giới hạn của Learner Lab quy định tối đa **10 concurrent Lambda execution environments** -> ở Tuần 2 nhóm sẽ cấu hình **Reserved Concurrency <= 10** kết hợp hàng đợi **SQS FIFO** để hấp thụ 500 concurrent requests mà không vượt trần Learner Lab.

### 2.2. Luồng mạng (Network Flow) & Bảo mật
1. **VPC & Phân vùng Subnet (`vpc-02a03b85e332059d9` — `10.20.0.0/16`)**:
   - **Public Subnets (`us-east-1a`, `us-east-1b`)**: `ticketing-public-a` (`10.20.1.0/24`) và `ticketing-public-b` (`10.20.2.0/24`), đi ra Internet qua `ticketing-igw` (`igw-00e93eabad2f7d7e4`).
   - **Private Subnets (`us-east-1a`, `us-east-1b`)**: `ticketing-private-a` (`10.20.11.0/24`) và `ticketing-private-b` (`10.20.12.0/24`), cô lập lớp xử lý Lambda gắn VPC và ElastiCache khỏi truy cập trực tiếp từ Internet.
2. **Đường kết nối tới ElastiCache & DynamoDB**:
   - Lambda gắn vào `ticketing-private-a/b` với Security Group **`ticketing-lambda-sg`** (`sg-073451f232d9d795f`).
   - ElastiCache sử dụng Security Group **`ticketing-cache-sg`** (`sg-03ad2af5a001a5fc6`), chỉ mở inbound **TCP port `6379`** từ nguồn **`ticketing-lambda-sg`**.
   - Tạo **DynamoDB VPC Gateway Endpoint** (`vpce-09dcbe1027a321108`) gắn vào cả `ticketing-private-rt` và `ticketing-public-rt`, giúp Lambda trong Private Subnet truy cập DynamoDB trực tiếp với chi phí **`$0`** (tránh dùng NAT Gateway tốn phí).

### 2.3. Danh mục tài nguyên đã tạo (Tuần 1)
- **VPC**: `vpc-02a03b85e332059d9` (`ticketing-vpc`)
- **IGW**: `igw-00e93eabad2f7d7e4` (`ticketing-igw`)
- **Subnets**: `subnet-0621d39b2c5234e98` (`public-a`), `subnet-0652b2621de047ec3` (`public-b`), `subnet-0adc34d5410e28953` (`private-a`), `subnet-0256c3be559190118` (`private-b`)
- **Route Tables**: `rtb-0d0297688fc4a9436`, `rtb-0a55f456afeecd8ba`
- **DynamoDB Endpoint**: `vpce-09dcbe1027a321108`
- **Security Groups**: `sg-073451f232d9d795f` (`ticketing-lambda-sg`), `sg-03ad2af5a001a5fc6` (`ticketing-cache-sg`)
- **Kiểm tra Tags & Chi phí**: 11/11 tài nguyên gắn đủ `Project=HighLoadTicketing`, `Owner=24110178`. Số EC2 / NAT Gateway / ElastiCache đang chạy: **0** -> Chi phí Tuần 1: **`$0.00`**.

---

## 3. Khai báo sử dụng AI / LLM hỗ trợ
- Có sử dụng AI Assistant (Antigravity) để: tra cứu cú pháp lệnh AWS CLI tạo VPC/Subnet/SG/VPC Endpoint gắn tag hàng loạt, rà soát giới hạn Learner Lab và chuẩn hóa cấu trúc báo cáo Tuần 1.
- Toàn bộ lệnh và tài nguyên đã được sinh viên trực tiếp triển khai, kiểm chứng và chụp ảnh bằng chứng trên tài khoản AWS Learner Lab `764619658840`.
