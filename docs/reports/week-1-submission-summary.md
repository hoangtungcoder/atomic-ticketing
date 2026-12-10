# High-load event ticketing system: kết quả tuần 1

- Repository: [atomic-ticketing](https://github.com/hoangtungcoder/atomic-ticketing).
- Báo cáo chi tiết và worklog: [Báo cáo tuần 1 (Markdown)](week-1-group-report.md), [bản Word](week-1-group-report.docx), [worklog tuần 1](../worklogs/week-1.md).
- Tổng thời gian thực hiện theo worklog: **16,5 giờ**, gồm SV1 **8,5 giờ** và SV2 **8,0 giờ thực tế đã xác nhận**.

## 1. Các commit minh chứng

- [`e9b91ac`](https://github.com/hoangtungcoder/atomic-ticketing/commit/e9b91ac): SV2 khởi tạo cấu trúc repository và worklog tuần 1.
- [`41a4234`](https://github.com/hoangtungcoder/atomic-ticketing/commit/41a4234): SV1 bổ sung script VPC, tài liệu thiết kế mạng, báo cáo, ảnh đính kèm và worklog trên nhánh `week1/sv1-vpc-foundation`.
- [`55fcfac`](https://github.com/hoangtungcoder/atomic-ticketing/commit/55fcfac): SV2 bổ sung nghiên cứu dịch vụ, đặc tả API, sơ đồ, kế hoạch test, script/bằng chứng S3, báo cáo nhóm và bản Word.
- [`06da35f`](https://github.com/hoangtungcoder/atomic-ticketing/commit/06da35f): Hợp nhất nhánh SV1 vào `main`; đối chiếu worklog, sửa chú thích bằng chứng, cập nhật báo cáo nhóm và bổ sung lệnh kiểm tra đồng thời hai tag.

## 2. Thành viên 1: Bùi Nguyễn Nhật Duy

**MSSV: 24110178. Tổng thời gian: 8,5 giờ theo worklog SV1.**

- **Kiểm tra Learner Lab, IAM, quota và loại cache: 2,0 giờ.** Ghi nhận Account ID `764619658840`, Region `us-east-1`, `LabRole`/`LabInstanceProfile` và khảo sát tùy chọn ElastiCache. Ảnh 01–05 nằm trong [báo cáo SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/reports/sv1_week1_report.docx).
- **Thiết kế VPC và đường kết nối: 2,0 giờ.** Chọn VPC `10.20.0.0/16`, hai public và hai private subnet ở hai AZ, route ra IGW, DynamoDB gateway endpoint và Security Group cho Lambda/cache. Cấu hình đề xuất nằm trong [thiết kế VPC/IAM](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/architecture/vpc_network_design.md).
- **Tạo hạ tầng mạng và gắn tag: 3,0 giờ.** SV1 ghi đã tạo VPC `vpc-02a03b85e332059d9`, IGW, bốn subnet, hai route table, một DynamoDB gateway endpoint và hai Security Group; dùng `Project=HighLoadTicketing`, `Owner=24110178`. Xem [script tạo VPC](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/infra/week1_setup_vpc.sh) và ảnh 06–10 trong báo cáo SV1.
- **Kiểm tra tag, tài nguyên và chi phí tại thời điểm chụp: 1,5 giờ.** Ảnh SV1 liệt kê 11 tài nguyên mạng theo bộ lọc tag `Project`; script tạo tài nguyên có cả tag `Owner=24110178`. SV1 ghi không có EC2/NAT Gateway/ElastiCache chạy và chi phí `$0.00` ngày 06/12/2026. [Script đối chiếu trên `main`](../../infra/week1_verify.sh) đã thêm lệnh lọc đồng thời `Project` và `Owner`, nhưng chưa có ảnh chạy lệnh mới. Kết quả trước đó được ghi ở [báo cáo SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/reports/sv1_week1_report.md).

## 3. Thành viên 2: Tống Hoàng Tùng

**MSSV: 24110374. Tổng thời gian thực tế SV2 đã xác nhận: 8,0 giờ.** Ngày và giờ từng việc tài liệu được phân bổ theo yêu cầu của SV2 trong [worklog](../worklogs/week-1.md); ngày S3 có ảnh AWS đối chiếu.

- **Nghiên cứu sáu dịch vụ: 2,0 giờ phân bổ.** [Bảng nghiên cứu](week-1-student-2-services.md) ghi vai trò và cách kết nối của API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS; phân biệt thiết kế với cấu hình đã chạy.
- **Đặc tả API, dữ liệu và điều kiện bán vé: 2,0 giờ phân bổ.** [Đặc tả luồng mua](../architecture/purchase-flow.md) có ba route, đơn `PENDING`, SQS FIFO và giao dịch DynamoDB có điều kiện trên `Tickets`, `Orders`, `Events`.
- **Sơ đồ kiến trúc: 1,0 giờ phân bổ.** [Sơ đồ logic](../architecture/logical.mmd) và [sơ đồ mạng](../architecture/network.mmd) đặt Worker ngoài VPC, Availability Lambda trong private subnet; cache hết TTL thì đọc lại DynamoDB. Có [bản SVG](../architecture/network.svg) để xem nhanh.
- **Kế hoạch kiểm thử và bản nháp báo cáo: 1,5 giờ phân bổ.** [Kế hoạch test](../architecture/test-plan.md) có ca hai buyer tranh một vé qua FIFO, ca hai giao dịch ghi tranh cùng item, retry, DLQ, cache và bài tải 500 request. [Bản nháp SV2](week-1-student-2-draft.md) ghi rõ các kết quả này chưa được chạy.
- **Chuẩn bị S3 trên account chung: 1,5 giờ phân bổ.** [Ba ảnh S3](../evidence/week-1/s3.docx) chụp ngày 10/12/2026 cho thấy bucket `atomic-ticketing-764619658840-us-east-1` ở `us-east-1`, tag `Project=HighLoadTicketing`, `Owner=24110178` theo account chung, mặc định SSE-S3 và kết quả kiểm tra Block Public Access. [Script S3](../../infra/week1_setup_s3.sh) lưu trong thư mục `infra/`.

## 4. Phạm vi hoàn thành tuần 1

Nhóm đã nghiên cứu dịch vụ, thiết kế luồng mua và điều kiện chống overselling, chuẩn bị mạng VPC/IAM và tạo bucket S3 trên Learner Lab. Hai sơ đồ có bản Mermaid và SVG; worklog ghi rõ phần việc từng người. Danh mục SV1 ghi 11 nội dung bằng chứng trong 9 ảnh nhúng ở DOCX; một số ảnh ghép nhiều màn hình console/CLI. Ảnh AWS cho thấy Account ID, Region và mốc thời gian trong các phần được chụp.

API Gateway, Lambda ứng dụng, SQS FIFO, bảng DynamoDB nghiệp vụ, ElastiCache và SNS chưa được triển khai trong tuần 1. Chưa có kết quả test 500 request hoặc bằng chứng số vé không bán trùng; các nội dung đó nằm trong các tuần triển khai và kiểm thử. Chi phí `$0.00` trong báo cáo SV1 là số tại ngày 06/12, chưa phải chi phí cuối đợt. Bucket S3 chưa có bằng chứng về object đã tải lên hoặc trạng thái AWS tại lúc nộp.

## 5. Khai báo sử dụng AI

- **Công cụ:** AI Assistant (Antigravity) theo báo cáo SV1; ChatGPT/Codex cho phần SV2.
- **Mục đích:** Tham khảo tài liệu AWS, rà cấu hình và hỗ trợ viết tài liệu, sơ đồ, script/bản nháp báo cáo.
- **Phần AI hỗ trợ:** SV1 ghi AI hỗ trợ cú pháp AWS CLI, rà giới hạn Learner Lab và biên tập báo cáo. SV2 dùng AI để tham khảo dịch vụ, soạn đặc tả API, Mermaid, kế hoạch test, báo cáo và worklog.
- **Phần sinh viên thực hiện và xác nhận:** SV1 ghi đã thao tác VPC trên AWS, kiểm tra tài nguyên và cung cấp ảnh. SV2 cung cấp ảnh S3, xác nhận phân công S3 và tổng 8 giờ thực tế, yêu cầu chỉnh tài liệu theo kiến trúc nhóm. Hai sinh viên cần đọc lại toàn bộ cấu hình/mã trước khi nộp và giải thích được khi vấn đáp.
- **Sản phẩm có AI hỗ trợ:** [báo cáo tuần 1](week-1-group-report.md), [sơ đồ Mermaid](../architecture/logical.mmd), [sơ đồ mạng](../architecture/network.mmd), [bảng nghiên cứu](week-1-student-2-services.md).
