# Báo cáo tuần 1: High-load event ticketing system

**Môn học:** Cloud Computing, đợt 2, HK1 2026–2027

**GVHD:** Huỳnh Xuân Phụng

**Nhóm Capstone:** Bùi Nguyễn Nhật Duy (24110178, SV1) và Tống Hoàng Tùng (24110374, SV2)

**Môi trường thực hành:** AWS Learner Lab, Account ID `764619658840`, Region `us-east-1`
**Tổng thời gian tuần 1:** 16,5 giờ theo [worklog nhóm](../worklogs/week-1.md): SV1 8,5 giờ, SV2 xác nhận 8,0 giờ.

## 1. Phạm vi tuần 1

Đề tài yêu cầu bán vé khi nhiều người mua cùng lúc nhưng không để một mã vé thuộc hai đơn hoặc số vé đã xác nhận vượt số vé ban đầu. Tuần 1 nhóm tìm hiểu sáu dịch vụ bắt buộc, thiết kế luồng mua và mạng, chuẩn bị VPC/IAM/S3, gắn tag và lưu bằng chứng. Phần API, queue, bảng nghiệp vụ, cache và email mới ở mức thiết kế; các ca kiểm thử và bài tải 500 request chưa chạy.

SV1 phụ trách môi trường Learner Lab, VPC, subnet, route table, Security Group, DynamoDB gateway endpoint và kiểm tra `LabRole`. SV2 phụ trách nghiên cứu dịch vụ, API/dữ liệu, sơ đồ, kế hoạch kiểm thử và S3. Nhóm dùng account của SV1 để thao tác AWS, vì vậy bucket S3 có tag `Owner=24110178` theo account chung dù việc S3 do SV2 thực hiện.

## 2. Dịch vụ và quyết định thiết kế

| Dịch vụ | Vai trò trong phương án tuần 1 | Trạng thái |
| --- | --- | --- |
| API Gateway | Dự kiến có `POST /purchases`, `GET /purchases/{orderId}` và `GET /events/{eventId}/availability`; định tuyến đến các Lambda. | Chưa tạo API. |
| Lambda | Purchase Lambda tạo đơn `PENDING` rồi gửi FIFO; Worker xử lý queue; Order Query đọc đơn; Availability đọc cache hoặc DynamoDB. Worker reserved concurrency sẽ chốt sau khi kiểm tra quota Learner Lab. | Chưa triển khai hàm. |
| SQS FIFO | Xếp yêu cầu theo `MessageGroupId=eventId`, đề xuất `MessageDeduplicationId=orderId`; dùng FIFO DLQ cho message vượt ngưỡng retry. | Chưa tạo queue. |
| DynamoDB | Ba bảng dự kiến là `Events`, `Tickets`, `Orders`. Worker sẽ dùng `TransactWriteItems` có điều kiện để bán một vé và trừ tồn cùng giao dịch. | Chưa tạo bảng nghiệp vụ. |
| ElastiCache | Redis OSS dự kiến giữ số vé tham khảo với TTL ngắn. Availability Lambda trong private subnet đọc cache; khi miss/hết TTL thì đọc DynamoDB qua gateway endpoint. | Chưa tạo cache. |
| SNS | Standard topic gửi email demo sau khi đơn được xác nhận; cần kiểm thử xử lý gửi lặp. | Chưa tạo topic/subscription. |

Chi tiết lý do chọn, cách kết nối và bằng chứng cần thu thập nằm trong [bảng nghiên cứu dịch vụ](week-1-student-2-services.md). Nhóm chọn một `ticketId` xác định cho mỗi yêu cầu mua trong phiên bản lab để kiểm tra trực tiếp việc hai người tranh cùng vé. Nếu chuyển sang bán theo số lượng, nhóm cần thiết kế thêm bước cấp mã vé duy nhất.

## 3. Luồng mua vé và điều kiện chống overselling

1. Client gửi `eventId`, `ticketId`, `buyerId` và `Idempotency-Key` đến `POST /purchases`. Purchase Lambda ghi đơn `PENDING`, gửi message vào SQS FIFO và chỉ trả `202` cùng `orderId` khi queue đã xác nhận tiếp nhận. `202` chưa phải kết quả bán vé.
2. Worker đọc message. Giao dịch DynamoDB kiểm tra `Tickets.status=AVAILABLE`, `Orders.status=PENDING`, `Events.remaining>=1`; nếu cả ba điều kiện đúng, cùng giao dịch đổi vé thành `SOLD`, đơn thành `CONFIRMED` và giảm `remaining` một đơn vị. Giao dịch thất bại không được ghi một phần.
3. Nếu message chạy lại, Worker đọc trạng thái đơn trước khi xử lý tiếp. Trường hợp vé đã thuộc đơn khác hoặc hết vé được ghi thành trạng thái từ chối phù hợp. Lỗi tạm thời phải retry, không được biến thành đơn từ chối.
4. Client tra cứu `GET /purchases/{orderId}` để nhận trạng thái cuối. Availability API trả số tồn tham khảo từ cache; giao dịch bán luôn dựa trên DynamoDB. Email SNS chỉ phát sau khi đơn `CONFIRMED`.

FIFO giúp giữ thứ tự trong từng nhóm sự kiện và giảm message trùng trong cửa sổ deduplication; điều kiện ghi trong DynamoDB là cơ chế quyết định chống bán trùng. Các giới hạn còn phải giải trong tuần 2 là đơn `PENDING` nếu gửi SQS thất bại mà client không retry, và email SNS có thể lặp khi Worker chạy lại. Xem [đặc tả API, dữ liệu và retry](../architecture/purchase-flow.md).

- [Sơ đồ logic, bản Mermaid](../architecture/logical.mmd), [bản SVG](../architecture/logical.svg).
- [Sơ đồ mạng, bản Mermaid](../architecture/network.mmd), [bản SVG](../architecture/network.svg).
- [Kế hoạch kiểm thử](../architecture/test-plan.md): hai đơn tranh một vé qua FIFO, hai giao dịch DynamoDB tranh cùng item trong bài test thành phần, retry, DLQ, cache và bài tải 500 request/100 vé. Đây là kết quả mong đợi, chưa phải kết quả đo.

## 4. Hạ tầng AWS đã ghi nhận

Theo [báo cáo SV1 tại commit `41a4234`](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/reports/sv1_week1_report.md) và [file ảnh đính kèm của SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/reports/sv1_week1_report.docx), SV1 đã tạo hạ tầng mạng ngày 06/12/2026. Bảng dưới ghi các ID từ báo cáo đó; nhóm cần đối chiếu lại trên AWS trước khi nộp.

| Thành phần | Giá trị theo báo cáo SV1 | Dùng để làm gì |
| --- | --- | --- |
| VPC | `vpc-02a03b85e332059d9`, `10.20.0.0/16` | Mạng dự án. |
| Public subnets | `subnet-0621d39b2c5234e98` (`10.20.1.0/24`, AZ a); `subnet-0652b2621de047ec3` (`10.20.2.0/24`, AZ b) | Gắn public route table ra IGW; hiện chưa có ứng dụng. |
| Private subnets | `subnet-0adc34d5410e28953` (`10.20.11.0/24`, AZ a); `subnet-0256c3be559190118` (`10.20.12.0/24`, AZ b) | Dự kiến đặt Availability Lambda và cache. |
| Internet Gateway | `igw-00e93eabad2f7d7e4` | Default route của public subnets. |
| Route tables | `rtb-0d0297688fc4a9436` (public); `rtb-0a55f456afeecd8ba` (private) | Endpoint DynamoDB được SV1 ghi là gắn với cả hai. |
| DynamoDB gateway endpoint | `vpce-09dcbe1027a321108` | Đường đọc DynamoDB từ private subnets theo thiết kế. |
| Security Groups | `sg-073451f232d9d795f` (Lambda); `sg-03ad2af5a001a5fc6` (cache) | Cache SG nhận TCP `6379` từ Lambda SG. |

Script của SV1 gắn `Project=HighLoadTicketing`, `Owner=24110178` khi tạo 11 tài nguyên mạng; ảnh kiểm tra bằng `resourcegroupstaggingapi` lọc theo `Project`, chưa hiển thị riêng giá trị `Owner` của từng tài nguyên sau khi tạo. Script kiểm tra trong repo đã bổ sung bộ lọc cả hai tag cho lần đối chiếu tiếp theo; chưa có ảnh chạy lệnh bổ sung này. Ảnh của SV1 cũng ghi không có EC2, NAT Gateway hay ElastiCache đang chạy và chi phí `$0.00` tại thời điểm kiểm tra ngày 06/12; số này chưa phải chi phí cuối đợt. SV1 đã kiểm tra `LabRole`/`LabInstanceProfile` có sẵn; nhóm dự kiến dùng chúng khi triển khai, không tạo IAM user/role mới. Báo cáo SV1 ghi Lambda API quota `ConcurrentExecutions=1000` và nêu giới hạn Learner Lab là 10; giá trị reserved concurrency cụ thể vẫn cần kiểm tra khi triển khai và tính chung với các Lambda nhận/tra cứu API. [Thiết kế VPC của SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/docs/architecture/vpc_network_design.md) và [script tạo hạ tầng](https://github.com/hoangtungcoder/atomic-ticketing/blob/41a4234/infra/week1_setup_vpc.sh) đã được đưa vào repo chung.

SV2 đã chuẩn bị bucket `atomic-ticketing-764619658840-us-east-1` ngày 10/12/2026 trong account chung. [Ba ảnh S3](../evidence/week-1/s3.docx) cho thấy Account ID, Region, mốc thời gian, bucket, tag `Project=HighLoadTicketing`/`Owner=24110178` và SSE-S3; ảnh CloudShell ghi kết quả script kiểm tra cả bốn cờ Block Public Access. [Script S3](../../infra/week1_setup_s3.sh) đã có trong repo. Ảnh chưa chứng minh bucket có object hoặc trạng thái tài nguyên ở thời điểm nộp.

## 5. Worklog, bằng chứng và việc cần tiếp tục

| Thành viên | Phần việc | Giờ tuần 1 |
| --- | --- | ---: |
| Bùi Nguyễn Nhật Duy, 24110178 | Learner Lab/IAM, thiết kế và tạo VPC, kiểm tra tag và chi phí theo worklog SV1. | 8,5 |
| Tống Hoàng Tùng, 24110374 | Nghiên cứu dịch vụ, đặc tả API/dữ liệu, sơ đồ, kế hoạch test/báo cáo và S3. | 8,0 |
| **Tổng** | | **16,5** |

SV2 đã xác nhận tổng 8 giờ thực tế; ngày và giờ của từng việc tài liệu trong [worklog](../worklogs/week-1.md) được phân bổ theo yêu cầu của SV2, còn ngày S3 đối chiếu bằng ảnh. [Danh mục ảnh SV1](../evidence/week-1/README.md) ghi 11 nội dung bằng chứng trong 9 ảnh nhúng; một số ảnh ghép nhiều nội dung console/CLI. Tài liệu SV2 đã được đẩy lên Git tại commit `55fcfac`; commit SV1 `41a4234` cũng có trong repo chung. Trước khi nộp, nhóm vẫn cần đối chiếu trạng thái AWS, hai tag trên tài nguyên và chi phí cuối phiên. Chưa có bằng chứng AWS cho các dịch vụ ứng dụng hoặc kết quả test chống overselling; các phần đó thuộc giai đoạn triển khai và kiểm thử tiếp theo.

Tuần 2 nhóm dự kiến tạo bảng DynamoDB, queue FIFO/DLQ, Lambda, API Gateway, cache và SNS rồi kiểm thử từng thành phần. Các cấu hình dự kiến trong sơ đồ như node `cache.t4g.micro`, TTL 10–30 giây, batch size 1 và worker reserved concurrency chỉ được chốt sau khi kiểm tra quyền, quota, chi phí và kết quả chạy thật.

## 6. Khai báo sử dụng AI

- **SV1:** Theo báo cáo của SV1, AI Assistant (Antigravity) hỗ trợ tra cứu cú pháp AWS CLI, rà giới hạn Learner Lab và biên tập báo cáo. SV1 ghi đã tự chạy lệnh và chụp ảnh tài nguyên trên AWS.
- **SV2:** ChatGPT/Codex hỗ trợ tham khảo tài liệu AWS, soạn và chỉnh bảng dịch vụ, đặc tả luồng mua, mã Mermaid, kế hoạch test, báo cáo và worklog. SV2 cung cấp bằng chứng S3, xác nhận phân công và tổng 8 giờ, rồi yêu cầu sửa các điểm không đúng với thực tế nhóm.

Hai sinh viên cần đọc lại các quyết định, cấu hình và mã trước khi nộp để giải thích được khi vấn đáp. Nội dung do AI hỗ trợ không thay thế bằng chứng triển khai và chạy thử trên AWS Learner Lab.
