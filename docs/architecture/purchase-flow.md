# Đặc tả luồng mua vé, bản thiết kế tuần 1

Trạng thái tài liệu: đã thiết kế, chưa triển khai trên AWS. Phiên bản lab xử lý một vé có `ticketId` xác định cho mỗi request. Đây là giả định phục vụ phép kiểm chứng một vé không được bán cho hai đơn. Nếu nhóm chuyển sang bán theo số lượng, phải thiết kế thêm bước cấp vé duy nhất.

## API và dữ liệu

| Route | Đầu vào | Phản hồi dự kiến | Thành phần |
| --- | --- | --- | --- |
| `POST /purchases` | Header `Idempotency-Key`, JSON `eventId`, `ticketId`, `buyerId` | `202` với `orderId`, `status=PENDING`; `400` dữ liệu sai; `409` cùng khóa nhưng payload khác; `5xx` khi không gửi được queue | API Gateway → Purchase Lambda → DynamoDB Orders và SQS FIFO |
| `GET /purchases/{orderId}` | `orderId` | `200` với trạng thái hiện tại; `404` không thấy đơn | API Gateway → Order Query Lambda → DynamoDB Orders |
| `GET /events/{eventId}/availability` | `eventId` | `200` với số vé tham khảo và `asOf`; `404` sự kiện không tồn tại | API Gateway → Availability Lambda → ElastiCache hoặc DynamoDB |

Ví dụ body của `POST /purchases` là `{"eventId":"show-01","ticketId":"T-058","buyerId":"B-123"}`. `Idempotency-Key` phải do client giữ nguyên khi retry cùng hành động. Cặp `(buyerId, Idempotency-Key)` được chuyển thành `orderId` ổn định. `requestHash` lưu payload chuẩn hóa để phát hiện việc tái sử dụng khóa cho một yêu cầu khác. Người mua không gửi trực tiếp số tồn hoặc trạng thái vé.

## Mô hình dữ liệu đề xuất

| Bảng | Khóa chính | Thuộc tính cần có | Cách dùng |
| --- | --- | --- | --- |
| `Events` | `eventId` | `initial`, `remaining`, `status` | Nguồn tồn kho chuẩn, không đọc rồi ghi thành hai bước khi bán. |
| `Tickets` | `eventId`, `ticketId` | `status=AVAILABLE/SOLD`, `orderId` | Một item cho một mã vé. |
| `Orders` | `orderId` | `buyerId`, `eventId`, `ticketId`, `requestHash`, `status`, `createdAt`, `updatedAt`, `notificationStatus` | Lưu trạng thái bền vững để tra cứu và chống xử lý trùng. |

Trong bản triển khai, chọn kiểu khóa nhất quán và thiết lập các bảng ở cùng Region. Không ghi dữ liệu thanh toán thật vào bảng hoặc message của bài lab.

## Trình tự tiếp nhận và bán vé

1. Purchase Lambda kiểm tra trường bắt buộc và tính `orderId`, `requestHash`. Ghi đơn `PENDING` bằng điều kiện item chưa tồn tại. Nếu đơn đã tồn tại, đối chiếu hash. Cùng hash thì trả lại mã đơn và cho phép thử gửi lại khi trạng thái còn `PENDING`; khác hash trả `409`.
2. Lambda gửi message gồm `orderId`, `eventId`, `ticketId` vào queue `.fifo`. Đề xuất `MessageGroupId=eventId`, `MessageDeduplicationId=orderId`. Chỉ trả `202` khi SQS xác nhận đã nhận message. Nếu send thất bại, báo lỗi để client retry cùng idempotency key. Đơn `PENDING` được giữ để lần retry có thể tiếp tục.
3. SQS kích hoạt Ticket Worker Lambda. Ban đầu dùng batch size 1 cho dễ kiểm chứng. Worker đọc Orders. Nếu đơn đã ở trạng thái cuối, kết thúc mà không giảm tồn thêm.
4. Worker gọi `TransactWriteItems` gồm ba update có điều kiện trên ba item khác nhau. `Tickets` yêu cầu `status=AVAILABLE` và gán `SOLD, orderId`; `Events` yêu cầu `remaining >= 1` và giảm một; `Orders` yêu cầu `status=PENDING` và đặt `CONFIRMED`. Cả ba thay đổi thành công cùng nhau hoặc cùng bị hủy.
5. Khi điều kiện không đạt, worker đọc lại vé, tồn kho và đơn. Nếu đơn cùng `orderId` đã `CONFIRMED`, coi message là bản lặp và kết thúc. Nếu vé đã gắn đơn khác, cập nhật đơn đang `PENDING` thành `TICKET_TAKEN` bằng điều kiện. Nếu sự kiện hết vé, đặt `SOLD_OUT`. Lỗi mạng hoặc lỗi DynamoDB tạm thời được ném lại cho SQS retry; không biến lỗi tạm thời thành từ chối mua.
6. API tra cứu trả trạng thái cuối từ Orders. `202` chỉ xác nhận queue đã nhận yêu cầu, không phải đã bán vé.

SQS FIFO chống trùng deduplication ID trong cửa sổ 5 phút. Lambda nhận message từ SQS vẫn có thể chạy lại. Điều kiện `Orders.status=PENDING` trong giao dịch và việc kiểm tra đơn đã kết thúc bảo vệ số tồn sau cửa sổ đó. Khi worker báo lỗi trong một batch FIFO lớn hơn 1, phải giữ thứ tự bằng cách dừng ở lỗi đầu và trả cả message chưa xử lý vào danh sách thất bại.

## Tra cứu tồn kho qua cache

Availability Lambda được cấu hình với `ticketing-private-a` và `ticketing-private-b` để kết nối ElastiCache. Khóa đề xuất `remaining:<eventId>`, giá trị cache gồm `remaining` và `asOf` để API cho biết thời điểm số liệu được đọc; TTL dự kiến 10–30 giây và sẽ điều chỉnh sau khi đo. Khi cache miss, hết TTL hoặc lỗi kết nối, hàm đọc Events trong DynamoDB qua gateway endpoint rồi nạp lại cache khi có thể. Worker ở ngoài VPC nên không xóa hoặc cập nhật cache trực tiếp trong phương án tuần 1. Số vé trên API tra cứu có thể trễ trong TTL; giao dịch bán vẫn kiểm tra Events trong DynamoDB. Nếu sau này cần làm mới cache ngay khi bán, nhóm phải thiết kế và kiểm thử thêm đường kết nối từ thành phần cập nhật đến cache.

## Email xác nhận

Sau khi đơn chuyển `CONFIRMED`, phát thông báo SNS Standard đến email demo đã xác nhận subscription. Đây là bước sau giao dịch. Nếu gửi email thất bại, đơn vẫn là `CONFIRMED`. Retry worker không được thực hiện giao dịch bán lại. Cơ chế bảo đảm email không gửi lặp cần thêm trạng thái thông báo/luồng riêng và kiểm thử khi triển khai. Bài tải 500 request sẽ tách khỏi hộp thư demo để tránh vượt giới hạn email SNS.

## Cấu hình và tiêu chí kiểm chứng

Worker reserved concurrency và event source maximum concurrency được chốt sau khi kiểm tra quota Learner Lab; maximum của trigger không vượt reserved concurrency. Cần để đủ concurrency cho Purchase, Order Query và Availability Lambda khi tính giới hạn chung của account. Với một `MessageGroupId` cho một sự kiện, worker xử lý tuần tự các yêu cầu của sự kiện đó. Bài tải 500 request đo cả thời gian từ tiếp nhận đến trạng thái cuối, nhưng không thay thế ca test hai giao dịch DynamoDB tranh cùng item. Hàm Availability cần quyền VPC networking từ LabRole và gateway endpoint DynamoDB trong route table private.

Phép đối soát cuối bài tải là `SOLD tickets = CONFIRMED orders`, số `ticketId` phân biệt bằng số vé `SOLD`, và `initial = remaining + SOLD`. Kiểm tra hai chiều giữa `Tickets.orderId` và `Orders.orderId`, đồng thời đối chiếu tất cả message trong DLQ và đơn còn `PENDING`.

Nguồn thiết kế: [DynamoDB transaction](https://docs.aws.amazon.com/amazondynamodb/latest/APIReference/API_TransactWriteItems.html), [SQS FIFO](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/FIFO-key-terms.html), [Lambda + SQS](https://docs.aws.amazon.com/lambda/latest/dg/services-sqs-configure.html), [Lambda trong VPC](https://docs.aws.amazon.com/lambda/latest/dg/configuration-vpc.html), [DynamoDB gateway endpoint](https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints-ddb.html).
