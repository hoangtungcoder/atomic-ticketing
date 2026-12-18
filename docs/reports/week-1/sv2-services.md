# Nghiên cứu dịch vụ cho hệ thống bán vé — tuần 1

Trạng thái: bản nghiên cứu và đề xuất cấu hình. Chưa có bằng chứng triển khai các dịch vụ ứng dụng trên AWS Learner Lab. Các giá trị timeout, concurrency và TTL phải được kiểm tra với quota, quyền và kết quả thử thực tế trước khi ghi là cấu hình đã áp dụng.

Đề tài yêu cầu sáu dịch vụ: API Gateway, Lambda, SQS FIFO, DynamoDB, ElastiCache và SNS. Yêu cầu nghiệp vụ là tiếp nhận nhiều yêu cầu mua cùng lúc, bảo đảm một vé không được gán cho hai đơn và số vé xác nhận không vượt số vé ban đầu. Hệ thống dùng SQS FIFO để điều phối request. Điều kiện ghi ở DynamoDB quyết định giao dịch bán vé có thành công hay không.

## Bảng nghiên cứu sáu dịch vụ

| Dịch vụ | Vai trò và lý do dùng | Kết nối và cấu hình dự kiến | Bằng chứng cần thu thập khi triển khai |
| --- | --- | --- | --- |
| API Gateway | Cung cấp HTTP API cho người mua, chuyển request đến Lambda. Tách điểm nhận request khỏi worker để trả lời nhanh khi queue đã tiếp nhận. | `POST /purchases` gọi Lambda tiếp nhận, `GET /purchases/{orderId}` gọi Lambda tra cứu đơn, `GET /events/{eventId}/availability` gọi Lambda tra cứu tồn. Thiết lập route, integration, CORS nếu có frontend trình duyệt, throttling phù hợp bài tải. `202` chỉ có nghĩa đã tiếp nhận vào queue; `400` cho dữ liệu sai, `404` cho đơn không tồn tại, `409` cho khóa idempotency trùng với nội dung khác, `429` khi bị giới hạn, `5xx` cho lỗi hệ thống. | Ảnh API routes, integration, stage, kết quả gọi từng endpoint và log phản hồi; ghi Account ID, Region, thời gian. |
| Lambda | Chạy hàm tiếp nhận, worker từ SQS và hàm tra cứu. Hỗ trợ mở rộng theo tải và giới hạn số lần chạy đồng thời. | Purchase Lambda tạo đơn `PENDING` rồi gửi FIFO; worker ở ngoài VPC dùng giao dịch DynamoDB và phát SNS khi đơn `CONFIRMED`. Order Query Lambda cũng ở ngoài VPC. Chỉ Availability Lambda gắn vào hai private subnet để đọc ElastiCache; khi cache miss hoặc hết TTL, hàm đọc DynamoDB qua gateway endpoint rồi nạp lại cache. Các hàm dùng `LabRole` có sẵn. Chọn timeout và reserved concurrency sau khi kiểm tra quota; maximum concurrency của SQS trigger không vượt reserved concurrency của worker. | Ảnh cấu hình từng hàm, role, trigger, timeout, reserved concurrency; CloudWatch Logs và kết quả gọi thử. |
| SQS FIFO | Giữ yêu cầu mua khi nhiều người cùng gửi, bảo toàn thứ tự trong mỗi message group và lọc bản gửi trùng trong cửa sổ deduplication. | Queue tên kết thúc `.fifo`. Đề xuất `MessageGroupId = eventId`, `MessageDeduplicationId = orderId`. Worker nhận qua event source mapping. Đặt batch size 1 lúc đầu để dễ kiểm tra; visibility timeout ít nhất 6 lần timeout Lambda; cấu hình redrive đến FIFO DLQ sau số lần nhận phù hợp. Cùng event xử lý theo một group, nên cần đo thời gian xả queue với bài test 500 request. | Ảnh thuộc tính FIFO, redrive policy, mapping; thử gửi message, xem log worker, kiểm tra retry và DLQ. |
| DynamoDB | Lưu nguồn dữ liệu chính về vé, đơn và tồn kho. Conditional write chặn tranh chấp khi nhiều request nhắm cùng vé. | Thiết kế `Events(eventId, initial, remaining)`, `Tickets(eventId, ticketId, status, orderId)`, `Orders(orderId, eventId, ticketId, status, requestHash)`. Worker dùng `TransactWriteItems`: vé còn `AVAILABLE`, đơn còn `PENDING`, `remaining >= 1`; cùng giao dịch chuyển vé sang `SOLD`, xác nhận đơn và giảm tồn. Trường hợp retry phải nhận diện đơn đã xác nhận. Khóa idempotency của ứng dụng cần tồn tại bền vững trong dữ liệu đơn. | Ảnh cấu trúc bảng, dữ liệu trước/sau, kết quả hai request tranh một vé, log giao dịch từ chối và script đối soát `SOLD = CONFIRMED`, `remaining + SOLD = initial`. |
| ElastiCache | Cung cấp số vé còn lại cho API tra cứu nhanh, nhất là khi người dùng liên tục làm mới trang sự kiện. | Dự kiến dùng Redis OSS với node `cache.t4g.micro`, cần kiểm tra loại cache Learner Lab cho phép trước khi tạo. Cache nằm trong VPC và chỉ nhận kết nối từ Security Group của Availability Lambda. Khóa gợi ý `remaining:<eventId>` có TTL ngắn; worker ngoài VPC không xóa hay cập nhật cache trực tiếp. Khi cache miss, hết TTL hoặc lỗi kết nối, Availability Lambda đọc Events trong DynamoDB qua gateway endpoint rồi nạp lại cache khi có thể. Số hiển thị có thể trễ trong TTL; quyết định bán luôn dựa vào DynamoDB. | Ảnh cache, VPC/subnet group, Security Group, Lambda VPC settings; log cache hit, miss, fallback và số liệu trước/sau mua. |
| SNS | Gửi email xác nhận đơn demo đã bán thành công. Tách thông báo khỏi kết quả giao dịch bán vé. | Dùng SNS **standard topic** cho email, tạo email subscription và xác nhận trong hộp thư. Publish chỉ khi order `CONFIRMED`; thiết kế chống gửi trùng thông báo khi worker retry. Trong bài tải 500 request, dùng hộp thư demo và kiểm soát lượng email theo giới hạn dịch vụ. | Ảnh topic, subscription `Confirmed`, thông điệp email có `orderId` và log publish; không công khai địa chỉ cá nhân trong báo cáo. |

## Kết luận rà soát thiết kế tuần 1

Sơ đồ logic và sơ đồ mạng cùng dùng một phương án: Purchase Lambda, Order Query Lambda và Ticket Worker Lambda ở ngoài VPC; Availability Lambda ở private subnets để đọc cache. Worker không có đường kết nối trực tiếp đến ElastiCache. Cache có TTL và được Availability Lambda nạp lại từ DynamoDB khi miss hoặc hết hạn. Sơ đồ mạng phân biệt mũi tên liền cho luồng dữ liệu với mũi tên đứt cho quan hệ cấu hình VpcConfig, route table và endpoint. Các giá trị node cache, batch size, TTL và concurrency vẫn là đề xuất cho tuần 2.

Phản hồi `202` chỉ xác nhận SQS đã tiếp nhận yêu cầu; trạng thái bán vé phải đọc từ Orders. SQS FIFO giữ thứ tự trong từng event nhưng không phải cơ chế bảo đảm một vé chỉ bán một lần. Điều kiện `Tickets.status=AVAILABLE`, `Orders.status=PENDING` và `Events.remaining>=1` trong cùng giao dịch DynamoDB mới là chốt chặn overselling. Với `MessageGroupId=eventId`, các đơn của cùng sự kiện đến worker theo thứ tự; bài tải qua queue không tự tạo ra hai giao dịch cùng lúc tranh một vé. Kế hoạch kiểm thử có thêm ca gọi hai giao dịch song song trên cùng item để kiểm tra điều kiện ghi riêng. Khi test, cần kiểm tra cả những đơn còn `PENDING` và message trong DLQ.

## Quyết định sơ bộ và phần cần kiểm tra ở tuần 2

1. Đề xuất một request mua một `ticketId` xác định để đo được việc một vé bị tranh mua. Nếu nhóm chọn bán theo số lượng, cần bổ sung cách cấp mã vé duy nhất cho từng đơn.
2. API gửi vào SQS rồi trả `202` và `orderId`. Client gọi endpoint tra cứu để biết `CONFIRMED` hoặc kết quả từ chối. Tổng số request `202` không phải số vé đã bán.
3. FIFO deduplication chỉ duy trì trong cửa sổ 5 phút. Worker từ SQS vẫn có thể nhận lại message, vì vậy lưu trạng thái đơn bền vững và kiểm tra điều kiện trong DynamoDB khi retry. Khi chốt reserved concurrency, cần tính cả các Lambda API/tra cứu trong giới hạn account, không chỉ worker.
4. `TransactWriteItems` cập nhật nhiều item theo cơ chế tất cả thành công hoặc tất cả hủy. Nhóm cần thiết kế riêng cách tạo đơn `PENDING` và cách phục hồi khi gửi message sang SQS thất bại, để tránh đơn treo.
5. ElastiCache cần VPC và cấu hình kết nối phù hợp engine. Đối chiếu quyền của `LabRole` và giới hạn Learner Lab trước khi chọn loại cache, không ghi giả định chi phí bằng 0.
6. SNS email subscription yêu cầu người sở hữu email xác nhận. Cần định nghĩa trạng thái thông báo để tránh email lặp khi worker retry sau khi đã bán vé.

## Ràng buộc bàn giao liên quan

Chỉ sử dụng `us-east-1` hoặc `us-west-2`. Dùng `LabRole`/`LabInstanceProfile` có sẵn, không tạo IAM user/role. Gắn `Project` và `Owner` cho tài nguyên hỗ trợ tag. Test cuối yêu cầu 500 request đồng thời và dữ liệu đối soát chứng minh không vé nào bán hai lần.

## Tài liệu AWS đối chiếu

- [API Gateway Lambda proxy integration](https://docs.aws.amazon.com/apigateway/latest/developerguide/set-up-lambda-proxy-integrations.html)
- [API Gateway HTTP API throttling](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-throttling.html)
- [Lambda reserved concurrency](https://docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html)
- [Lambda SQS event source mapping](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html)
- [Lambda xử lý lại message SQS](https://docs.aws.amazon.com/lambda/latest/dg/with-sqs.html)
- [SQS FIFO key terms](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/FIFO-key-terms.html)
- [DynamoDB TransactWriteItems](https://docs.aws.amazon.com/amazondynamodb/latest/APIReference/API_TransactWriteItems.html)
- [Lambda truy cập ElastiCache trong VPC](https://docs.aws.amazon.com/AmazonElastiCache/latest/dg/LambdaRedis.html)
- [SNS email subscription](https://docs.aws.amazon.com/sns/latest/dg/sns-email-notifications.html)
