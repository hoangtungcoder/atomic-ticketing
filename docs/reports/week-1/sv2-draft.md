# Báo cáo tuần 1 — Sinh viên 2

**Đề tài:** High-load event ticketing system

**Sinh viên:** Tống Hoàng Tùng, MSSV 24110374

**Môi trường nhóm đã thống nhất:** AWS Learner Lab của SV1, Account ID `764619658840`, Region `us-east-1`
**Trạng thái:** Bản báo cáo thiết kế tuần 1. Chưa có bằng chứng triển khai hoặc kiểm thử các dịch vụ ứng dụng.

## 1. Phân công và kết quả tuần 1

SV2 phụ trách nghiên cứu sáu dịch vụ bắt buộc, mô tả API và dữ liệu, xây dựng luồng mua vé, chỉnh hai sơ đồ và lập kế hoạch kiểm thử. Kết quả lưu tại [bảng dịch vụ](sv2-services.md), [đặc tả luồng mua](../../architecture/purchase-flow.md), [sơ đồ logic](../../architecture/logical.mmd), [sơ đồ mạng](../../architecture/network.mmd) và [kế hoạch kiểm thử](../../architecture/test-plan.md). Hai sơ đồ có bản SVG trong cùng thư mục. Các file này là tài liệu thiết kế; sự tồn tại của file trên Git không chứng minh tài nguyên ứng dụng đã chạy trên AWS.

SV1 phụ trách Learner Lab, VPC, subnet, route table, Security Group, DynamoDB gateway endpoint và kiểm tra LabRole. **SV2 phụ trách S3**, bên cạnh phần nghiên cứu và thiết kế. Phần hạ tầng mạng SV1 ghi nhận nằm trên nhánh `week1/sv1-vpc-foundation`; bằng chứng công việc S3 của SV2 được lưu tại [bộ ảnh S3](../../evidence/week-1/README.md). Bucket được tạo trong account Learner Lab chung của SV1; account đăng nhập không quyết định ai là người được phân công thực hiện.

## 2. Kiến trúc đã chọn

Ba API dự kiến là `POST /purchases`, `GET /purchases/{orderId}` và `GET /events/{eventId}/availability`. Purchase Lambda tạo đơn `PENDING` rồi gửi message vào SQS FIFO; chỉ khi SQS xác nhận nhận message, API mới trả `202` và `orderId`. Người mua tra cứu trạng thái đơn sau đó. `202` không có nghĩa là vé đã bán.

Queue dùng `MessageGroupId=eventId` và `MessageDeduplicationId=orderId`. Các yêu cầu cùng sự kiện được xử lý theo thứ tự trong một group. Ticket Worker Lambda đọc queue, ban đầu đề xuất batch size 1. Reserved concurrency của worker và maximum concurrency của trigger sẽ chốt sau khi đối chiếu quota Learner Lab và kết quả chạy thử. Bài tải 500 request cần đo thời gian API tiếp nhận **và** thời gian các đơn đạt trạng thái cuối; một group cho một event có thể kéo dài thời gian xử lý hàng đợi.

DynamoDB dự kiến có `Events`, `Tickets` và `Orders`. Worker gọi `TransactWriteItems` để cùng lúc kiểm tra vé còn `AVAILABLE`, đơn còn `PENDING`, sự kiện còn ít nhất một vé; khi cả ba điều kiện đúng mới chuyển vé sang `SOLD`, đơn sang `CONFIRMED` và giảm `remaining`. Nếu điều kiện thất bại, giao dịch không ghi một phần. Worker sau đó đọc lại dữ liệu để phân biệt message lặp, vé đã có đơn khác và hết vé. Chính các điều kiện này ngăn overselling; FIFO chỉ hỗ trợ điều phối và khử trùng lặp trong cửa sổ giới hạn. Vì các message cùng `eventId` được xử lý theo thứ tự, nhóm cần một ca test giao dịch đồng thời riêng để kiểm tra điều kiện ghi khi hai worker tranh cùng vé.

Purchase, Order Query và Worker Lambda được thiết kế ở ngoài VPC. Availability Lambda nằm trong hai private subnet để đọc ElastiCache qua TCP `6379`; khi cache miss, hết TTL hoặc lỗi, hàm đọc DynamoDB qua gateway endpoint rồi nạp lại cache nếu có thể. Worker không cập nhật cache trực tiếp. Số vé hiển thị có thể trễ trong TTL, còn quyết định bán luôn dựa trên DynamoDB. SNS Standard dự kiến gửi email xác nhận sau khi đơn `CONFIRMED`; cơ chế tránh email lặp khi worker retry cần được hoàn thiện ở tuần 2.

## 3. Nền tảng AWS và giới hạn bằng chứng

Theo báo cáo trên nhánh của SV1, VPC `vpc-02a03b85e332059d9` có hai public subnet, hai private subnet, IGW `igw-00e93eabad2f7d7e4`, Security Group cho Lambda `sg-073451f232d9d795f`, Security Group cho cache `sg-03ad2af5a001a5fc6` và DynamoDB gateway endpoint `vpce-09dcbe1027a321108`. Báo cáo SV1 ghi endpoint gắn cả private và public route table; sơ đồ mạng thể hiện quan hệ cấu hình này bằng mũi tên đứt. Ảnh SV1 liệt kê 11 tài nguyên theo bộ lọc `Project=HighLoadTicketing`; script tạo hạ tầng có khai báo thêm `Owner=24110178`. Ảnh chưa hiển thị riêng tag `Owner` sau khi tạo trên từng tài nguyên. Chi phí `$0.00` là số SV1 ghi tại thời điểm kiểm tra ngày 06/12, chưa phải chi phí cuối đợt.

Tài liệu [bằng chứng S3](../../evidence/week-1/README.md) có ba ảnh chụp. Ảnh CloudShell ghi thời điểm UTC `2026-12-10T14:54:31Z`, Account ID `764619658840`, Region `us-east-1` và kết quả script xác nhận bucket `atomic-ticketing-764619658840-us-east-1`, Block Public Access đều bật, mặc định SSE-S3 `AES256`. Ảnh S3 Console cho thấy bucket ở `us-east-1`, tạo ngày 10/12/2026 lúc 21:54:33 (UTC+07:00), gắn `Project=HighLoadTicketing` và `Owner=24110178`; ảnh thuộc tính cũng hiển thị SSE-S3. Nhóm dùng `Owner=24110178` theo account Learner Lab chung; SV2 là người phụ trách phần việc S3. Danh sách ARN từ `resourcegroupstaggingapi` trong ảnh CloudShell có cả bucket. Các ảnh chứng minh trạng thái tại lúc chụp, chưa xác nhận bucket còn tồn tại hay có object nào được tải lên tại thời điểm nộp.

`LabRole` và `LabInstanceProfile` có sẵn sẽ được dùng theo quy định; nhóm không tạo IAM user/role mới. ElastiCache Redis OSS `cache.t4g.micro`, TTL 10–30 giây, batch size 1 và worker concurrency là giá trị dự kiến, chưa phải cấu hình đã chạy. Không có bằng chứng tuần 1 cho API Gateway, Lambda ứng dụng, SQS, DynamoDB bảng nghiệp vụ, ElastiCache hoặc SNS. Không đưa ảnh hay kết quả thử giả định vào báo cáo.

## 4. Tiêu chí kiểm thử và việc chuyển sang tuần 2

Khi triển khai, nhóm sẽ thử từng thành phần trước khi chạy đầu cuối: route và phản hồi API, gửi/nhận FIFO, điều kiện ghi DynamoDB khi hai đơn tranh cùng vé, kết nối cache/fallback, email SNS và giới hạn concurrency. Kế hoạch kiểm thử có các ca cho retry, DLQ, cache stale và bài tải 500 request. Sau bài tải cần đối chiếu `SOLD tickets = CONFIRMED orders`, số `ticketId` bán phân biệt bằng số vé `SOLD`, và `initial = remaining + SOLD`; đồng thời kiểm tra đơn `PENDING` cùng message trong DLQ.

Trước khi nộp báo cáo chung, nhóm cần đối chiếu lại resource IDs/tags và trạng thái S3 với AWS hiện tại, xác nhận nội dung cần lưu trong bucket, bổ sung bằng chứng chi phí cuối phiên. Ảnh S3 đã có Account ID, Region và mốc thời gian ở ảnh CloudShell/thuộc tính bucket. SV2 đã xác nhận 8,0 giờ thực tế trong [worklog chung](../../worklogs/week-1.md); ngày của các việc tài liệu được phân bổ theo yêu cầu của SV2, chưa có mốc thời gian độc lập để đối chiếu.

## 5. Khai báo hỗ trợ AI

ChatGPT hỗ trợ tra cứu tài liệu AWS, soạn nháp bảng dịch vụ, đặc tả luồng mua, sơ đồ, kế hoạch kiểm thử và báo cáo này; đồng thời rà mâu thuẫn giữa tài liệu của SV1 và SV2. Các quyết định cấu hình, mã nguồn và kết quả AWS cần được hai sinh viên tự kiểm tra, chạy và giải thích khi vấn đáp. Phần tài liệu do AI hỗ trợ không được trình bày như bằng chứng đã triển khai.

## Tài liệu tham khảo

- [API Gateway và Lambda integration](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-develop-integrations-lambda.html)
- [Lambda với SQS event source mapping](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html)
- [SQS FIFO key terms](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/FIFO-key-terms.html)
- [DynamoDB TransactWriteItems](https://docs.aws.amazon.com/amazondynamodb/latest/APIReference/API_TransactWriteItems.html)
- [Lambda VPC access](https://docs.aws.amazon.com/lambda/latest/dg/configuration-vpc.html)
- [SNS email subscriptions](https://docs.aws.amazon.com/sns/latest/dg/sns-email-notifications.html)
