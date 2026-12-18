# Báo cáo kiểm thử Postman tuần 2 · SV2

Đã kiểm thử **19/19 request** của collection **Atomic Ticketing - Week 2 SV2** trên API Gateway stage `week2`, bằng Postman Desktop và environment `Atomic Ticketing - Week 2 Evidence`. Bộ dữ liệu SV1 bàn giao có hậu tố `20261218024758-362794`.

## Kết quả theo request

| Ảnh | Request | Kết quả quan sát |
|---|---|---|
| [01.1](../../evidence/week-2/sv2/postman/postman-01.1.png) | GET availability trước khi mua | `200`, sự kiện mở, tồn ban đầu 2 vé. |
| [01.2](../../evidence/week-2/sv2/postman/postman-01.2.png) | GET sự kiện không tồn tại | `404 EVENT_NOT_FOUND` đúng kỳ vọng. |
| [01.3](../../evidence/week-2/sv2/postman/postman-01.3.png) | GET đơn không tồn tại | `404 ORDER_NOT_FOUND` đúng kỳ vọng. |
| [01.4](../../evidence/week-2/sv2/postman/postman-01.4.png) | POST purchase thiếu Idempotency-Key | `400 INVALID_REQUEST` đúng kỳ vọng. |
| [01.5](../../evidence/week-2/sv2/postman/postman-01.5.png) | POST purchase với vé T-001 | `202`, đơn có mã và ở trạng thái `PENDING`. |
| [01.6](../../evidence/week-2/sv2/postman/postman-01.6.png) | GET đơn vừa tạo | `200`, đúng mã đơn, trạng thái cuối `CONFIRMED`. |
| [01.7](../../evidence/week-2/sv2/postman/postman-01.7.png) | POST lại cùng key và payload | `200`, cùng mã đơn và vẫn `CONFIRMED`. |
| [01.8](../../evidence/week-2/sv2/postman/postman-01.8.png) | POST cùng key, đổi ticketId | `409 IDEMPOTENCY_KEY_REUSED` đúng kỳ vọng. |
| [01.9](../../evidence/week-2/sv2/postman/postman-01.9.png) | GET availability sau khi mua | `200`, tồn giảm đúng một lần, từ 2 xuống 1. |
| [02.1](../../evidence/week-2/sv2/postman/postman-02.1.png) | GET tồn trước khi gửi hai đơn cạnh tranh | `200`, còn đúng một vé. Script của request xác nhận hai POST đều được nhận và có mã đơn khác nhau. |
| [02.2](../../evidence/week-2/sv2/postman/postman-02.2.png) | GET trạng thái hai đơn cạnh tranh | Một đơn `CONFIRMED`, một đơn `TICKET_TAKEN`. |
| [02.3](../../evidence/week-2/sv2/postman/postman-02.3.png) | GET tồn sau khi tranh vé | `200`, tồn về 0. |
| [03.1](../../evidence/week-2/sv2/postman/postman-03.1.png) | GET tồn của sự kiện hết vé | `200`, tồn ban đầu bằng 0. |
| [03.2](../../evidence/week-2/sv2/postman/postman-03.2.png) | POST purchase vào sự kiện hết vé | `202`, đơn vào hàng đợi với trạng thái `PENDING`. |
| [03.3](../../evidence/week-2/sv2/postman/postman-03.3.png) | GET kết quả đơn mua khi hết vé | `200`, đơn chuyển sang `SOLD_OUT`. |
| [03.4](../../evidence/week-2/sv2/postman/postman-03.4.png) | GET tồn sau khi từ chối đơn | `200`, tồn vẫn bằng 0. |
| [04.1](../../evidence/week-2/sv2/postman/postman-04.1.png) | GET availability lần đầu | `200`, nguồn `dynamodb_miss` đúng như cấu hình Redis. |
| [04.2](../../evidence/week-2/sv2/postman/postman-04.2.png) | GET availability lần hai trong TTL | `200`, nguồn `cache_hit`, số vé còn lại khớp lần đầu. |
| [05.1](../../evidence/week-2/sv2/postman/postman-05.1.png) | GET đơn để kiểm tra trạng thái SNS | Lần chạy xác nhận trả `200`, đơn `CONFIRMED`, `notificationStatus=SENT`. |

## Trình tự và kết quả lần chạy

1. Chạy folder 01 trên Collection Runner. Postman ghi nhận 29 assertion đạt, gồm các lần đọc lại trong lúc chờ đơn và số tồn cập nhật.
2. Lấy `orderId` từ 01.5 và điền vào `snsOrderId`. Lần chạy 02–05 có 35 assertion đạt ở folder 02–04 và một assertion lỗi ở 05.1. Tra cứu SNS trả `404` do mã đơn bị chép sai. Vì vậy ảnh folder 02–04 còn hiện nhãn `Error` của lượt chạy chung.
3. Chép lại mã trực tiếp từ log 01.5 và chạy riêng 05.1. Cả 3 assertion của lần chạy lại đạt. Giá trị đã xác nhận là `ord-c63a520a1fbaa5b8e0a6a22cb30245b31dc661d1734393beca2b68a3dc574ce6`.

Kết quả cuối có **67 assertion đạt** khi cộng 29 của folder 01, 35 của folder 02–04 và 3 của lần chạy xác nhận 05.1. Các lần chờ trạng thái hoặc số tồn được Postman tính nhiều assertion cho cùng một request trong collection. Ca SNS xác nhận trạng thái do API trả về. Việc đối chiếu email nhận thực tế nằm ngoài bộ ảnh này.

## Bằng chứng

19 ảnh PNG giữ toàn bộ cửa sổ Postman đã phóng tối đa ở kích thước 1280 × 720. Mỗi ảnh Runner mở phần assertion của một request. Ảnh 05.1 hiển thị trực tiếp response và số assertion đạt. Vùng nhỏ trên thanh tiêu đề chứa con trỏ Codex được thay bằng pixel từ ảnh Postman đối chiếu cùng giao diện. Nội dung kiểm thử nằm ngoài vùng thay thế.
