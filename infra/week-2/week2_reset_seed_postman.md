# Reset và chuẩn bị fixture Postman tuần 2

Gửi script này cho SV1 chạy trong CloudShell đã đăng nhập đúng Learner Lab:

```bash
bash infra/week-2/week2_reset_seed_postman_cloudshell.sh
```

Lệnh đầu chỉ chạy **dry run**. Kiểm tra đúng account `764619658840`, API `ticketing-sv2-week2`, stage `week2`, ba route và số dòng DynamoDB được tìm thấy. Nếu đúng, chạy:

```bash
bash infra/week-2/week2_reset_seed_postman_cloudshell.sh --apply
```

Script yêu cầu nhập `DELETE show-sv2-` trước khi xóa. Nó chỉ xóa hàng trong ba bảng DynamoDB có `eventId` bắt đầu bằng `show-sv2-`, sau đó tạo bốn event mới: event chính có hai vé, race event còn đúng một vé, sold-out event có tồn bằng không, và event cache chưa từng được đọc. Nếu còn order `PENDING` thuộc prefix này, script dừng để worker xử lý trước.

Script không purge SQS/DLQ, không sửa Lambda/API Gateway, không xóa tài nguyên AWS, không gửi email SNS, và không tự ghi trạng thái order giả. Sau khi chạy, nhập các giá trị `baseUrl`, `eventId`, `ticketId`, `raceEventId`, `raceTicketId`, `soldOutEventId`, `soldOutTicketId`, `cacheEventId`, `cacheMode` mà script in ra vào Postman environment.

Chạy folder `01` trước. Lấy `orderId` thực từ request `01.5 - Gui don mua`, chờ `01.6` xác nhận trạng thái `CONFIRMED`, rồi điền cùng `orderId` vào biến môi trường `snsOrderId` và chạy folder `05`. Điều này kiểm tra trạng thái SNS thật qua worker, không tạo một hàng DynamoDB giả.

Folder `04` chỉ đạt khi Redis đang hoạt động và Lambda availability truy cập được Redis. Event cache mới giúp lần đọc đầu là cache miss và lần đọc kế tiếp là cache hit. Script in tên các biến môi trường liên quan đến cache/SNS (không in giá trị), để SV1 kiểm tra cấu hình. Nếu Redis chưa được khởi động hoặc SNS chưa cấu hình/đăng ký email chưa xác nhận, các folder tương ứng cần SV1 hoàn tất trước khi chụp ảnh đạt.
