# Báo cáo Tối ưu Chi phí & Quy trình Dọn dẹp Tài nguyên (Tuần 4)

- **Đề tài**: High-load event ticketing system (Group: Capstone)
- **Người biên soạn**: Bùi Nguyễn Nhật Duy (`24110178`, SV1)
- **Phạm vi**: Tổng hợp toàn bộ chiến lược tối ưu chi phí `$0 idle`, số liệu thực tế từ AWS Cost Explorer trên Account SV1 (`764619658840`, Tuần 1–3) và quy trình kiểm toán/dọn dẹp tài nguyên trên Account SV2 (Tuần 4).

---

## 1. Kiến trúc tối ưu chi phí (`$0` khi không có tải)

Hệ thống được thiết kế theo mô hình **Serverless + Event-Driven**, ưu tiên loại bỏ hoàn toàn các thành phần tính phí cố định theo giờ trong môi trường AWS Academy Learner Lab:

| Thành phần kiến trúc | Lựa chọn tối ưu của nhóm | Phương án thay thế tốn phí | Chi phí ước tính tiết kiệm |
| :--- | :--- | :--- | :--- |
| **Truy cập DynamoDB từ Private Subnet** (`ticketing-availability`) | **DynamoDB VPC Gateway Endpoint** (`vpce-...`) — **$0/giờ**, **$0/GB** | **NAT Gateway** (`~$0.045/giờ` + `$0.045/GB`) | Tiết kiệm **`~$32.40/tháng`** (100% chi phí mạng cố định) |
| **Lưu trữ 3 bảng dữ liệu** (`Events`, `Tickets`, `Orders`) | **DynamoDB On-Demand (`PAY_PER_REQUEST`)** | Provisioned Capacity (tốn phí liên tục kể cả khi rảnh) | **`$0` khi rảnh**, chỉ trả theo số thao tác đọc/ghi thực tế (`~$0.00015` suốt 3 tuần) |
| **Bộ nhớ đệm ElastiCache Redis** (`ticketing-redis`) | **Ephemeral (bật tạm khi test TC07 rồi xóa ngay)** + cơ chế **graceful fallback** đọc trực tiếp DynamoDB qua Gateway Endpoint khi không có Redis | Treo `cache.t3.micro` 24/7 (`~$0.017/giờ`) | Chỉ tốn **`$0.048`** cho cả 2 phiên test Tuần 2 thay vì **`~$12.40/tháng`** |
| **Xử lý giao dịch (`ticketing-ticket-worker`)** | Đặt **ngoài VPC** (gọi thẳng DynamoDB, SQS FIFO, SNS qua AWS backbone, không cần NAT Gateway hay Interface Endpoint) | Đặt trong VPC Private Subnet + 3 Interface Endpoints (`~$0.01/giờ/endpoint`) | Tiết kiệm **`~$21.60/tháng`** phí VPC Interface Endpoint |
| **Compute & Hàng đợi & Thông báo** | **AWS Lambda** (`256 MB`, Reserved Concurrency `<= 10`), **SQS FIFO + DLQ**, **SNS Standard** | Cụm EC2 `t3.small/medium` chạy nền 24/7 | **`$0`** (nằm gọn trong AWS Free Tier cho quy mô kiểm thử) |
| **Giám sát (CloudWatch)** | **1 Dashboard** (`HighLoadTicketing-Dashboard`) + **3 Standard Alarms** (`period=60s`) | Custom high-resolution metrics / nhiều dashboard | **`~$0.001`** (nằm trong hạn mức Free Tier: 3 dashboards, 10 alarms) |
| **Lưu trữ artifact (`S3`)** | S3 Standard (`Block All Public Access = ON`, `SSE-S3`), không bật Replication/Versioning thừa | Bật Replication / lưu file nặng | **`$0.00006`** suốt 3 tuần |

---

## 2. Tổng hợp chi phí thực tế từ AWS Cost Explorer

### 2.1. Giai đoạn Tuần 1–3 — Tài khoản SV1 (`764619658840`, `us-east-1`)
Số liệu trích trực tiếp từ lệnh `aws ce get-cost-and-usage --time-period Start=2026-12-01,End=2026-12-26 --granularity MONTHLY` lúc `2026-12-24T04:32:23Z` (minh chứng: [`w3_03_reconcile_security_cost.png`](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png) và giao diện Learner Lab [`w3_11_learner_lab_deactivated_zero_cost.png`](../../evidence/week-3/sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png)):

| Dịch vụ AWS | Chi phí thực tế (USD) | Ghi chú |
| :--- | :---: | :--- |
| Amazon ElastiCache | `$0.048000` | Phiên test Redis tạm Tuần 2 (`cache.t3.micro`), đã xóa ngay sau khi test TC07 |
| Amazon CloudWatch | `$0.000960` | Logs & 1 Dashboard + 3 Alarms |
| Amazon DynamoDB | `$0.000147` | 3 bảng `PAY_PER_REQUEST` (TC01–TC10 & Run A/B) |
| Amazon API Gateway | `$0.000062` | HTTP API `l76kmii5u3` (Postman + TC09) |
| Amazon S3 | `$0.000057` | Bucket `atomic-ticketing-764619658840-us-east-1` |
| AWS Lambda / SQS / SNS / CloudFormation / CloudShell / Tax | `$0.000000` | Nằm hoàn toàn trong Free Tier |
| **Tổng chi phí lũy kế Tuần 1–3 (Account `764619658840`)** | **`~$0.0492`** | Giao diện Learner Lab hiển thị **`Used $0 of $50`** (~0.1% ngân sách) |

### 2.2. Giai đoạn Tuần 4 — Tài khoản SV2 (`504699785828`, `us-east-1`, dựng lại theo chấp thuận GVHD)
Tùng (`24110374`) đã dựng lại toàn bộ hạ tầng trên Learner Lab mới bằng [`week4_bootstrap_all.sh`](../../../infra/week-4/week4_bootstrap_all.sh) ngày `30/12/2026` và hoàn tất toàn bộ các lượt kiểm thử tranh vé + TC09 mà không phát sinh khóa tài khoản Vocareum ([chi tiết kiểm thử SV2](sv2-test-results.md)):

| Hạng mục kiểm chứng | Kết quả thực đo trên Account `504699785828` | Bằng chứng |
| :--- | :--- | :--- |
| **Account ID, Region & Stage** | Account **`504699785828`**, Region **`us-east-1`**, stage **`week4`** | [Kiểm tra LabRole & quota](<../../evidence/week-4/sv2/screenshots/Screenshot 2026-12-30 145824.png>) · [Kết quả bootstrap](<../../evidence/week-4/sv2/screenshots/Screenshot 2026-12-30 153233.png>) |
| **Tổng Lambda Reserved Concurrency** | **`9 / 10`** (`Purchase=4, Worker=3, Query=1, Avail=1`, khóa cứng `<= 10`) | [Danh mục bằng chứng SV2](../../evidence/week-4/sv2/README.md) |
| **Trạng thái bảo mật & hàng đợi sau kiểm thử** | Cả 3 route API Gateway khóa **`AWS_IAM`**, `SNS_TOPIC_ARN` đã khôi phục, SQS Purchase FIFO và DLQ đều trống (`0` message) | [Biên bản kiểm thử SV2](sv2-test-results.md) |
| **Tài nguyên tính phí theo giờ sau teardown** | `EC2_RUNNING=0`, `NAT_GW=0`, `REDIS=0`, `RDS=0`, `EIP=0` tại `2027-01-01T07:54:27Z`. Bốn Lambda, API và bucket dự án đã vắng mặt. | [Ảnh audit sau teardown](<../../evidence/week-4/sv2/screenshots/Screenshot 2027-01-01 145747.png>) |
| **VPC dự án sau teardown** | Tại mốc chụp, `vpc-0998d39e2d300ff40` còn chờ Lambda ENI giải phóng. | [Dòng trạng thái VPC trong ảnh](<../../evidence/week-4/sv2/screenshots/Screenshot 2027-01-01 145747.png>) |
| **Cost Explorer tại lần kiểm tra trước teardown** | Kỳ `01/12–31/12/2026` trên account SV2, UnblendedCost `-0.000000472 USD` (`Estimated=True`), hiển thị xấp xỉ 0 USD. | [Ghi nhận trong lượt thử trước quay](../../demo/week-4-sv2-recording-guide.md#kết-quả-chạy-thử-ngày-01012027) |
| **Cost Explorer trong audit sau teardown** | Ảnh hiển thị kỳ truy vấn `2027-01-01 → 2027-01-02` và không có số chi phí. | [Ảnh audit sau teardown](<../../evidence/week-4/sv2/screenshots/Screenshot 2027-01-01 145747.png>) |

---

## 3. Quy trình kiểm toán & Dọn dẹp tài nguyên cuối đợt (`infra/week-4/`)

Để đảm bảo không để sót tài nguyên tính phí và tránh lặp lại sự cố `voc-cancel-cred` ở Tuần 3, toàn bộ vòng đời tài nguyên Tuần 4 được kiểm soát bằng 3 script tự động hóa:

1. **Dựng lại an toàn (`$0 idle`, trần concurrency `<= 10`)**:
   - [`infra/week-4/week4_bootstrap_all.sh`](../../../infra/week-4/week4_bootstrap_all.sh) — tự động nhận diện `Account ID`, từ chối chạy nếu tổng `ReservedConcurrentExecutions > 10`, mặc định khóa toàn bộ 3 route API Gateway về `AWS_IAM`.
2. **Đóng/mở cửa sổ kiểm thử TC09**:
   - [`infra/week-4/week4_tc09_window.sh`](../../../infra/week-4/week4_tc09_window.sh) hỗ trợ lượt thử cần mở tạm `POST /purchases`. Khi đóng, script đối soát 3 bảng, khôi phục SNS và đưa cả ba route về `AWS_IAM`. Lượt TC09 có điều tiết giữ `AWS_IAM` trong suốt phiên.
3. **Kiểm toán & Dọn dẹp cuối kỳ**:
   - [`infra/week-4/week4_cleanup_and_cost.sh`](../../../infra/week-4/week4_cleanup_and_cost.sh):
     - `--audit` (chỉ đọc): liệt kê số lượng `EC2`, `NAT Gateway`, `ElastiCache`, `RDS`, `EIP`, tổng concurrency Lambda, trạng thái `AWS_IAM` của API Gateway, S3 Block Public Access và xuất bảng **AWS Cost Explorer**.
     - `--teardown --confirm-teardown` *(chỉ chạy sau khi hoàn tất Video Demo và chụp đủ bằng chứng)*: xóa sạch tài nguyên theo đúng thứ tự phụ thuộc ngược (ElastiCache → API Gateway → Event Source Mapping & 4 Lambdas → CloudWatch Dashboard/Alarms → SQS/DLQ & SNS → 3 bảng DynamoDB → S3 → VPC Endpoint, Security Groups, Subnets, Route Tables, IGW, VPC) và tự chạy lại `--audit` xác nhận sạch.
   - **Lưu ý thực tế AWS**: Sau khi xóa VPC Lambda (`ticketing-availability`), AWS cần khoảng `5–15 phút` để tự giải phóng Hyperplane ENI trước khi lệnh `delete-vpc` thành công hoàn toàn (có thể chạy lại `--teardown --confirm-teardown` một lần nữa sau 10 phút; VPC rỗng có chi phí `$0`).
   - Kết thúc phiên luôn nhấn **End Lab** trên AWS Academy (tuyệt đối không dùng **Reset** trước khi chụp xong bằng chứng).
