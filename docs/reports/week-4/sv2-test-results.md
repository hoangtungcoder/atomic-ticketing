# Kiểm thử chống bán trùng và khả năng tiếp nhận tuần 4

## Ca ba người cùng mua một vé

Ngày 30/12/2026, ca thử chạy trên Learner Lab SV2, Account `504699785828`, Region `us-east-1`, stage `week4`. Sự kiện `show-w4-race-ee6afd0a7314` có một vé `T-001` ở trạng thái `AVAILABLE` và tồn kho ban đầu bằng 1. Cả ba route giữ `AWS_IAM`. Tổng Lambda reserved concurrency là 9, gồm Purchase 4, Worker 3, Query 1 và Availability 1.

Ba yêu cầu mua cùng vé được phát lúc 09:47:56 UTC với ba khóa idempotency riêng. Log phía gửi ghi nhận khoảng cách giữa yêu cầu đầu và cuối là 0,38 ms. Cả ba nhận HTTP `202` và mã đơn, cho thấy cả ba yêu cầu đã được gửi vào SQS FIFO. Khi đối soát lúc 09:48:00 UTC, có đúng một đơn `CONFIRMED`, hai đơn `TICKET_TAKEN`, một vé `SOLD` trỏ về đơn xác nhận và tồn cuối bằng 0. Không phát hiện bán trùng. **Ca thử đạt.**

Minh chứng gồm [JSON gốc](../../evidence/week-4/sv2/logs/one-ticket-race.json) và [ảnh CloudShell](../../evidence/week-4/sv2/screenshots/w4_sv2_one_ticket_race_pass.jpg).

## Bằng chứng chống bán trùng từ tuần 3

Run A tuần 3 gửi 500 yêu cầu đồng thời. API tiếp nhận **112/500** và nhóm đối soát khớp đủ **112/112** mã đơn. Có **74 `CONFIRMED`, 38 `TICKET_TAKEN`**, 26 vé còn lại và **0 vé bán trùng**. Kết quả cho thấy hệ thống đã xử lý các yêu cầu tranh vé và chỉ xác nhận một đơn cho mỗi vé trong tập đã đối soát. [Báo cáo tuần 3](../week-3/group-report.md) · [JSON đối soát Run A](../../evidence/week-3/sv2/tc09/reconcile-20261224-a-summary.json)

## TC09 với 500 yêu cầu đồng thời ở tuần 4

| Lượt | Đã gửi | HTTP `202` | HTTP `429` | HTTP `5xx` | Đối soát |
| --- | ---: | ---: | ---: | ---: | --- |
| Run A | 500 | 4 | 134 | 362 | 4 đơn khớp, 4 vé bán, còn 96. |
| Lượt chạy lại | 500 | 4 | 150 | 346 | 4 đơn khớp, 4 vé bán, còn 96. |

Cả hai lượt chưa đạt tiêu chí TC09 đầy đủ của nhóm. Lượt chạy lại ghi nhận 274 lần throttle, 4 lần thực thi và 0 lỗi thực thi của Purchase Lambda lúc 09:19 UTC. Điểm yếu quan sát được là khả năng tiếp nhận yêu cầu khi tải dồn đến. Kết quả của bài tải có điều tiết được ghi riêng.

## TC09 có điều tiết

Sự kiện `show-tc09-w4-paced-20261230-095450-0892a3` bắt đầu với 100 vé `AVAILABLE` và 0 đơn. Kế hoạch có 500 yêu cầu, mỗi vé có 5 người mua với khóa idempotency riêng. Client bắt đầu tối đa 1 yêu cầu mỗi giây, giữ tối đa 2 yêu cầu chưa có phản hồi và ký AWS IAM. Cả ba route giữ `AWS_IAM`, Lambda reserved concurrency giữ 9/10. SNS được tạm tắt trong lượt tải chính rồi khôi phục.

| Giai đoạn | Số lần gọi HTTP | Kết quả |
| --- | ---: | --- |
| Lượt đầu, 10:00–10:08 UTC | 496 | 495 phản hồi `202`, 1 phản hồi `403`, 0 `429`, 0 `5xx`, 0 lỗi kết nối. Độ trễ p50/p95/p99 lần lượt là 70,19/96,84/852,05 ms. |
| Chạy tiếp sau kiểm tra IAM | 5 | Một lần thử lại với cùng khóa của yêu cầu `403` và bốn yêu cầu chưa gửi. Cả năm nhận `202`. |
| **Tổng** | **501** | **500 yêu cầu khác nhau nhận `202`, 1 phản hồi `403` ở lượt đầu.** |

Lượt đầu dừng khi nhận `403` ở yêu cầu thứ 496. Stage chưa bật access log nên chưa xác định được nguyên nhân cụ thể. Trước khi gửi tiếp, lệnh GET ký IAM bằng phiên hiện tại trả `200`. Log lượt đầu được giữ riêng để phản ánh đúng kết quả trước khi thử lại. [Log lượt đầu](../../evidence/week-4/sv2/logs/paced/load.json) · [Log chạy tiếp](../../evidence/week-4/sv2/logs/paced/resume-requests.jsonl)

Đối soát cuối lúc **10:15:00 UTC** khớp toàn bộ **500 mã đơn** từ các phản hồi `202`. Kết quả có **100 `CONFIRMED`, 400 `TICKET_TAKEN`, 100 vé `SOLD`, tồn 0 và không có vé được xác nhận hai lần**. Purchase FIFO và DLQ đều trống. **Ca tải có điều tiết đạt mục tiêu xử lý đủ 500 yêu cầu.** Kết quả của TC09 đồng thời vẫn được ghi riêng. [JSON đối soát cuối](../../evidence/week-4/sv2/logs/paced/reconcile-resumed.json) · [Ảnh theo các mốc](../../evidence/week-4/sv2/README.md)

## Mã nguồn, công việc và trạng thái bàn giao

- SV1 chuẩn bị bộ bootstrap và công cụ đóng cửa sổ kiểm thử. SV2 dựng stage trên Lab của mình và chụp minh chứng trong từng phiên. [Hướng dẫn hạ tầng ở commit a45fc2d](https://github.com/hoangtungcoder/atomic-ticketing/blob/a45fc2de6161cc606bed913a83d2226e155f2722/infra/week-4/README.md)
- Codex hỗ trợ chuẩn bị và thực thi script ca tranh vé, tạo dữ liệu, ký IAM, phát tải có điều tiết, đối soát và gửi tiếp các yêu cầu còn thiếu. Repo lưu [bản sao chính xác của các script CloudShell](../../../tests/week-4/cloudshell/) và [phiên bản công cụ tải đã tham số hóa](../../../tests/week-4/tc09-load.mjs). Các bản sao CloudShell có Account ID, API ID và Event ID của lần chạy đã ghi, cần rà các giá trị đó và dùng dữ liệu mới nếu tái lập.
- Lần kiểm tra cuối ghi nhận cả ba route đã ở `AWS_IAM`, SNS đã khôi phục và hai queue trống. Biên bản kiểm thử này có phạm vi đến bước đối soát. Chi phí cuối đợt, dọn tài nguyên sau demo và video cần bằng chứng riêng. [Worklog SV2](../../worklogs/week-4-sv2.md)
