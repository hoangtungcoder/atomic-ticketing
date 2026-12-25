# Bằng chứng tuần 3

- [Bộ ảnh SV1](sv1/README.md) gồm 6 ảnh kiểm thử Worker, đối soát, IaC và CloudWatch.
- [Báo cáo nhóm](../../reports/week-3/group-report.md) tổng hợp Security Audit, TC04, TC05 và TC09.

## TC09 · Hồ sơ SV2

Hồ sơ ngày 24/12 gồm hai log tải gốc, một bản tóm tắt đối soát Run A, năm ảnh AWS và [tài liệu bàn giao của SV1](sv2/tc09/ban-giao-sv2-week3-tc09.md). Tài liệu bàn giao lưu nguyên văn để giữ nguồn. Các kết luận dưới đây dựa trên dữ liệu và ảnh hiện có.

## TC09 · Bản chuẩn bị ngày 23/12/2026

Bộ script được chuẩn bị ngày 23/12. [Cách chuẩn bị, chạy và đối soát](../../../tests/week-3/README.md)

## TC09 · Lượt 20261224-a

Lượt chạy trên event `show-tc09-20261224-a` trong Learner Lab `764619658840`, region `us-east-1`, từ 07:48:59.664 đến 07:49:11.533 UTC ngày 24/12/2026. Script ở commit `095330f`. Theo bàn giao SV1, event có 100 vé khả dụng và chưa có đơn. Stage dùng burst 500, rate 200 request/giây và Purchase Lambda có reserved concurrency 2.

| Chỉ số | Kết quả |
|---|---:|
| Lượt client thử gửi | 500 |
| HTTP 202 có mã đơn hợp lệ | 112 |
| HTTP 503 | 388 |
| HTTP 429 / timeout | 0 / 0 |
| p50 / p95 / p99 của toàn bộ lượt, ms | 9814.25 / 11341.82 / 11500.42 |
| p50 / p95 / p99 của phản hồi 202, ms | 10259.68 / 11341.82 / 11489.86 |

[JSON gốc của 500 lượt](sv2/tc09/load-20261224-a.json) có 500 mã request API. Các phản hồi 503 trong log chưa xác định được nguyên nhân. [Ảnh preflight của SV1](sv2/tc09/evidence/w3_07_tc09_run_a_preflight.png)

Theo kết quả SV1 bàn giao, đối soát sau lượt chạy khớp cả 112 mã đơn nhận HTTP 202. Có 74 vé `SOLD` khớp 74 đơn `CONFIRMED`, 38 đơn `TICKET_TAKEN` và còn 26 vé. SV1 báo cáo `problems=[]`, không có vé bị bán trùng và không thấy đơn phát sinh từ 388 lỗi 503. Hàng đợi mua về 0. DLQ còn 1 message đã có từ TC05 trước lượt tải.

Bản tóm tắt đối soát và ảnh CloudShell xác nhận cả bốn bất biến trên dữ liệu Run A. `fullTc09Pass` là `false` vì chỉ 112/500 lượt được tiếp nhận. Bản bàn giao lưu số liệu tổng hợp, còn danh sách từng item của Orders và Tickets nằm ngoài file tóm tắt. [JSON tóm tắt](sv2/tc09/reconcile-20261224-a-summary.json) · [Ảnh đối soát](sv2/tc09/evidence/w3_08_tc09_run_a_reconcile.png)

## TC09 · Lượt 20261224-b

Lượt chạy trên event `show-tc09-20261224-b` từ 08:24:29.542 đến 08:24:34.158 UTC ngày 24/12/2026. Theo bàn giao SV1, event mới có 100 vé khả dụng, Purchase Lambda tạm đặt reserved concurrency 50, Worker giữ 3 và stage dùng burst 600, rate 500 request/giây.

| Chỉ số | Kết quả |
|---|---:|
| Lượt client thử gửi | 500 |
| HTTP 202 có mã đơn hợp lệ | 435 |
| HTTP 503 | 65 |
| HTTP 429 / timeout | 0 / 0 |
| p50 / p95 / p99 của toàn bộ lượt, ms | 3900.93 / 4168.13 / 4232.91 |
| p50 / p95 / p99 của phản hồi 202, ms | 3911.29 / 4168.13 / 4232.91 |

[JSON gốc Run B](sv2/tc09/load-20261224-b.json) có đủ 500 mã request API và 435 mã đơn khác nhau từ phản hồi 202. Tỷ lệ tiếp nhận tăng từ 22,4% lên 87,0% giữa hai cấu hình. Cả reserved concurrency của Purchase và throttling của stage đều thay đổi giữa hai lượt. Run B chưa đạt 500/500 lượt tiếp nhận. [Ảnh preflight của SV1](sv2/tc09/evidence/w3_09_tc09_run_b_preflight.png)

## Sự cố Learner Lab sau Run B

Giao diện Learner Lab ghi tài khoản bị deactivated lúc **08:30:27 UTC**, khoảng 6 phút sau khi Run B kết thúc. CloudShell từ chối quyền tạo môi trường. SV1 ghi nhận chính sách `voc-cancel-cred` trong bàn giao. Ảnh Lab hiển thị `Used $0 of $50` tại thời điểm chụp. Các ảnh xác nhận trạng thái Lab và lỗi truy cập, còn quy tắc hoặc ngưỡng cụ thể kích hoạt việc khóa tài khoản chưa được xác minh từ bằng chứng này. [Ảnh CloudShell](sv2/tc09/evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png) · [Ảnh Lab đã ngắt](sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png)

SV1 chưa lấy được đối soát DynamoDB hoặc ảnh CloudWatch sau Run B. Do mất quyền truy cập, SV1 cũng chưa xác nhận hạ lại concurrency của Purchase, bật lại SNS hoặc khôi phục `AWS_IAM` cho route POST. Kết quả chống bán trùng của Run A chỉ áp dụng cho Run A. Nguyên nhân 65 phản hồi 503 của Run B còn chờ đối chiếu.
