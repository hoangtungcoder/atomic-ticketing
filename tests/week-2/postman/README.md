# Postman tuần 2 cho SV2

## Chạy thử với API của nhóm

1. Import `week2-sv2.postman_collection.json` và `week2-lab.postman_environment.json` vào Postman. Chọn môi trường **Atomic Ticketing - Week 2 Lab**.
2. Nhập `baseUrl` đầy đủ do SV1 gửi, gồm `/week2` và không có dấu `/` cuối. Nhập `eventId` mới và `ticketId` còn `AVAILABLE`. Nếu SV1 đã dùng `T-001` để test Lambda Console, dùng `T-002` sau khi xác nhận vé còn trống.
3. Chọn **Run** cho thư mục `01 - Luong mua va gui lai`. Collection dùng **No Auth** khi SV1 chạy script với `--public`. Với API IAM, cần cấu hình AWS Signature bằng quyền được cấp. Ca TC01 gửi hai POST từ script và được chuẩn bị cho API mở hoặc máy giả lập cục bộ.
4. Lưu báo cáo và `orderId` in trong Postman Console. Mỗi lần chạy thư mục `01` cần một vé còn trống. Khi chạy lại bằng CLI sau Postman Desktop, dùng vé hoặc sự kiện mới.

Chạy thư mục `01` bằng Postman CLI từ thư mục gốc của repo. Có thể điền giá trị thật vào bản environment cục bộ hoặc truyền chúng bằng `--env-var` như dưới đây.

```powershell
postman collection run tests/week-2/postman/week2-sv2.postman_collection.json -e tests/week-2/postman/week2-lab.postman_environment.json -i "01 - Luong mua va gui lai" --env-var "baseUrl=INVOKE_URL_CUA_SV1" --env-var "eventId=EVENT_ID_CUA_SV1" --env-var "ticketId=T-002" --bail failure -r cli,json --reporter-json-export work/week2-postman-results.json
```

Thư mục `work/` cần có sẵn nếu xuất báo cáo vào đó. Cú pháp chọn thư mục, truyền biến và xuất báo cáo theo [tài liệu Postman CLI](https://learning.postman.com/docs/postman-cli/postman-cli-collections/postman-collection-run).

## Dữ liệu và bằng chứng từng ca

| Thư mục | Dữ liệu cần có | Collection kiểm tra |
| --- | --- | --- |
| `01 - Luong mua va gui lai` | `eventId`, `ticketId` còn trống | Cả ba route, `400` khi thiếu khóa, `404` khi không tìm thấy, `202` rồi tra tới `CONFIRMED`, TC02 gửi lại nhận cùng `orderId`, TC03 đổi payload nhận `409`, tồn giảm đúng một. |
| `02 - TC01 Tranh cung mot ve` | `raceEventId`, `raceTicketId`. Nhờ SV1 tạo sự kiện riêng có đúng một vé trống và `remaining=1`. | Hai POST gần đồng thời với hai buyer và hai khóa. Một đơn `CONFIRMED`, một đơn `TICKET_TAKEN`, tồn cuối bằng 0. Nhờ SV1 đối chiếu item Ticket với `orderId` thắng. |
| `03 - TC06 Het ve` | `soldOutEventId`, `soldOutTicketId`. Dữ liệu thử riêng có `remaining=0` và vé vẫn `AVAILABLE`. | Đơn về `SOLD_OUT`, tồn vẫn bằng 0. |
| `04 - TC07 Nguon du lieu cache` | `cacheEventId`, `cacheMode`. Dùng `redis` với cache đang chạy và khóa chưa có hoặc vừa hết TTL. Dùng `fallback` khi Lambda vẫn cấu hình Redis nhưng không truy cập được cụm. | Chế độ `redis` kiểm tra `dynamodb_miss` rồi `cache_hit`. Chế độ `fallback` kiểm tra `dynamodb_fallback`. Thư mục `01` kiểm tra tồn cập nhật sau khi mua. |
| `05 - TC08 Trang thai SNS` | `snsOrderId` của đơn demo từ `POST /purchases`, có thể lấy từ thư mục `01`. | Đơn `CONFIRMED` và `notificationStatus=SENT`. Đối chiếu email thực nhận với `orderId` và thời điểm nhận. |

Với **TC02**, folder `01` kiểm tra gửi lại sau khi đơn đã xác nhận. Nếu cần xác nhận ngoài cửa sổ chống trùng FIFO, gửi lại cùng body và `Idempotency-Key` sau 5 phút hoặc phối hợp SV1 phát lại message thử, rồi đối chiếu Orders, Tickets và tồn kho.

**TC04 và TC05** cần SV1 phối hợp tạo lỗi có kiểm soát trên dữ liệu thử và lấy log CloudWatch hoặc bằng chứng từ SQS/DLQ. Collection chỉ gửi các request mua vé bình thường. Ghi riêng các bước AWS và kết quả thực tế trước khi đánh dấu hai ca này đạt.
