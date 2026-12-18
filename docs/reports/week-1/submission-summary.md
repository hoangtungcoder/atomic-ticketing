# High-load event ticketing system: kết quả tuần 1

- **Repository:** [atomic-ticketing](https://github.com/hoangtungcoder/atomic-ticketing)
- **Tài liệu & Bằng chứng (Markdown + ảnh PNG, không đính kèm Word):** [Báo cáo nhóm tuần 1](group-report.md) | [Worklog tuần 1](../../worklogs/week-1.md) | [Thư mục ảnh bằng chứng (`docs/evidence/week-1/`)](../../evidence/week-1/README.md)
- **Tổng thời gian thực hiện theo worklog:** **16,5 giờ**, gồm SV1 **8,5 giờ** và SV2 **8,0 giờ thực tế đã xác nhận**.

## 1. Các commit minh chứng

- [`e9b91ac`](https://github.com/hoangtungcoder/atomic-ticketing/commit/e9b91ac): SV2 khởi tạo cấu trúc repository và worklog tuần 1.
- [`41a4234`](https://github.com/hoangtungcoder/atomic-ticketing/commit/41a4234): SV1 bổ sung script VPC, tài liệu thiết kế mạng, báo cáo, bằng chứng và worklog trên nhánh `week1/sv1-vpc-foundation`.
- [`55fcfac`](https://github.com/hoangtungcoder/atomic-ticketing/commit/55fcfac): SV2 bổ sung nghiên cứu dịch vụ, đặc tả API, sơ đồ, kế hoạch test, script/bằng chứng S3 và báo cáo nhóm.
- [`06da35f`](https://github.com/hoangtungcoder/atomic-ticketing/commit/06da35f): Hợp nhất nhánh SV1 vào `main`; đối chiếu worklog, cập nhật báo cáo nhóm và bổ sung lệnh kiểm tra đồng thời hai tag.
- Commit cập nhật theo nhận xét tuần 1 trên `main`: loại bỏ toàn bộ file `.docx` thừa, trích xuất đủ **12 ảnh bằng chứng PNG** vào `docs/evidence/week-1/` và chuẩn hóa toàn bộ link tuyệt đối GitHub.

## 2. Thành viên 1: Bùi Nguyễn Nhật Duy

**MSSV: 24110178. Tổng thời gian: 8,5 giờ theo worklog SV1.**

- **Kiểm tra Learner Lab, IAM, quota và loại cache: 2,0 giờ.** Ghi nhận Account ID `764619658840`, Region `us-east-1`, `LabRole`/`LabInstanceProfile` và khảo sát tùy chọn ElastiCache (`Demo cache.t4g.micro`). Bằng chứng ảnh: [sv1_vpc_01.png](../../evidence/week-1/sv1/sv1_vpc_01.png), [sv1_vpc_02.png](../../evidence/week-1/sv1/sv1_vpc_02.png), [sv1_vpc_03.png](../../evidence/week-1/sv1/sv1_vpc_03.png), [sv1_vpc_04.png](../../evidence/week-1/sv1/sv1_vpc_04.png).
- **Thiết kế VPC và đường kết nối: 2,0 giờ.** Chọn VPC `10.20.0.0/16`, hai public và hai private subnet ở hai AZ, route ra IGW, DynamoDB gateway endpoint và Security Group cho Lambda/cache. Xem [thiết kế VPC/IAM](../../architecture/vpc_network_design.md).
- **Tạo hạ tầng mạng và gắn tag: 3,0 giờ.** Tạo VPC `vpc-02a03b85e332059d9`, IGW, bốn subnet, hai route table, một DynamoDB gateway endpoint và hai Security Group; gắn `Project=HighLoadTicketing`, `Owner=24110178`. Xem [script tạo VPC](../../../infra/week-1/week1_setup_vpc.sh) và ảnh [sv1_vpc_05.png](../../evidence/week-1/sv1/sv1_vpc_05.png), [sv1_vpc_06.png](../../evidence/week-1/sv1/sv1_vpc_06.png), [sv1_vpc_07.png](../../evidence/week-1/sv1/sv1_vpc_07.png), [sv1_vpc_08.png](../../evidence/week-1/sv1/sv1_vpc_08.png).
- **Kiểm tra tag, tài nguyên và chi phí tại thời điểm chụp: 1,5 giờ.** Liệt kê 11 tài nguyên mạng gắn tag `Project=HighLoadTicketing`, kiểm tra 0 EC2/NAT Gateway/ElastiCache chạy và chi phí `$0.00` ngày 06/12/2026: xem ảnh [sv1_vpc_09.png](../../evidence/week-1/sv1/sv1_vpc_09.png), [script đối chiếu `week1_verify.sh`](../../../infra/week-1/week1_verify.sh) và [báo cáo SV1](sv1-report.md).

## 3. Thành viên 2: Tống Hoàng Tùng

**MSSV: 24110374. Tổng thời gian thực tế SV2 đã xác nhận: 8,0 giờ.** Chi tiết phân bổ ngày/giờ xem trong [worklog tuần 1](../../worklogs/week-1.md).

- **Nghiên cứu sáu dịch vụ: 2,0 giờ phân bổ.** [Bảng nghiên cứu dịch vụ](sv2-services.md) ghi vai trò và cách kết nối của API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS.
- **Đặc tả API, dữ liệu và điều kiện bán vé: 2,0 giờ phân bổ.** [Đặc tả luồng mua](../../architecture/purchase-flow.md) có ba route, đơn `PENDING`, SQS FIFO và giao dịch DynamoDB có điều kiện trên `Tickets`, `Orders`, `Events`.
- **Sơ đồ kiến trúc: 1,0 giờ phân bổ.** [Sơ đồ logic (`logical.mmd`)](../../architecture/logical.mmd) và [sơ đồ mạng (`network.mmd`)](../../architecture/network.mmd) (kèm [bản SVG](../../architecture/network.svg)) đặt Worker ngoài VPC, Availability Lambda trong private subnet; cache hết TTL thì đọc lại DynamoDB qua Gateway Endpoint.
- **Kế hoạch kiểm thử và bản nháp báo cáo: 1,5 giờ phân bổ.** [Kế hoạch kiểm thử](../../architecture/test-plan.md) và [bản nháp SV2](sv2-draft.md) ghi rõ các kịch bản kiểm thử cho tuần 2–4.
- **Chuẩn bị S3 trên account chung: 1,5 giờ phân bổ.** Bucket `atomic-ticketing-764619658840-us-east-1` ở `us-east-1`, tag `Project=HighLoadTicketing`, `Owner=24110178`, mặc định `SSE-S3` và `Block all public access: On`. Xem [script S3 (`week1_setup_s3.sh`)](../../../infra/week-1/week1_setup_s3.sh) và 3 ảnh bằng chứng: [s3_01.png](../../evidence/week-1/sv2/s3_01.png), [s3_02.png](../../evidence/week-1/sv2/s3_02.png), [s3_03.png](../../evidence/week-1/sv2/s3_03.png).

## 4. Phạm vi hoàn thành tuần 1

Nhóm đã nghiên cứu 6 dịch vụ bắt buộc, thiết kế luồng mua chống overselling, vẽ sơ đồ logic/mạng, dựng hạ tầng nền VPC/IAM/S3 gắn tag chuẩn trên Learner Lab và lưu đủ **12 ảnh bằng chứng PNG** (hiển thị Account ID, Region và mốc thời gian) trong [docs/evidence/week-1/](../../evidence/week-1/README.md).

API Gateway, Lambda ứng dụng, SQS FIFO, bảng DynamoDB nghiệp vụ, ElastiCache và SNS chưa triển khai ở tuần 1; các thành phần ứng dụng và bài test tải 500 request thực hiện ở tuần 2–4.

## 5. Khai báo sử dụng AI

- **Công cụ:** Gemini (Antigravity) cho phần SV1; ChatGPT/Codex cho phần SV2.
- **Mục đích:** Tham khảo tài liệu AWS, rà cấu hình/giới hạn Learner Lab và hỗ trợ soạn tài liệu, sơ đồ, script, báo cáo.
- **Phần sinh viên thực hiện và xác nhận:** SV1 trực tiếp triển khai VPC/IAM trên AWS Learner Lab `764619658840`, kiểm tra tài nguyên và chụp ảnh bằng chứng. SV2 đối chiếu thiết kế, triển khai/xác minh S3 và xác nhận 8,0 giờ thực tế. Cả hai thành viên đã rà soát toàn bộ cấu hình và sẵn sàng giải thích khi vấn đáp.
- **Sản phẩm có AI hỗ trợ:** [báo cáo nhóm tuần 1](group-report.md), [sơ đồ logic](../../architecture/logical.mmd), [sơ đồ mạng](../../architecture/network.mmd), [bảng nghiên cứu dịch vụ](sv2-services.md).
