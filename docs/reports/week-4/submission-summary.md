# High-load event ticketing system · Kết quả tuần 4 & tổng kết dự án

**Nhóm Capstone** · Bùi Nguyễn Nhật Duy (`24110178`, SV1) và Tống Hoàng Tùng (`24110374`, SV2)

Nhóm đã dựng lại toàn bộ hạ tầng trên AWS Academy Learner Lab của SV2 (`504699785828`, Region `us-east-1`, stage `week4`) với mức khóa trần Lambda concurrency `9/10` theo chấp thuận của giảng viên, hoàn tất kiểm thử chống bán trùng và TC09 có điều tiết **`500/500` đơn đối soát sạch (`0` bán trùng)**, hoàn thiện báo cáo tối ưu chi phí, dọn dẹp tài nguyên và Video Demo.

- **Báo cáo tổng kết tuần 4 & toàn dự án**: [group-report.md](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-4/group-report.md)
- **Video Demo (`<= 10 phút`)**: `[CHỜ LINK VIDEO DEMO — YouTube Unlisted hoặc Google Drive công khai]` · [Kịch bản quay Demo](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/demo/week-4-demo-script.md)
- **Sơ đồ kiến trúc**: [Kiến trúc logic](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/architecture/logical.svg) · [Sơ đồ mạng VPC](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/architecture/network.svg)

## 1. Phân công và bằng chứng

- **SV1 · 8.5 giờ thực tế** xây dựng bộ script tái dựng tự động không hardcode Account ID cũ và khóa cứng tổng concurrency `<= 10` (`week4_bootstrap_all.sh`, `week4_tc09_window.sh`, `week4_cleanup_and_cost.sh`), biên soạn báo cáo tối ưu chi phí & quy trình dọn dẹp, kịch bản demo, đối chiếu kết quả kiểm thử nhánh SV2, quay Phần 1 Video Demo và tổng hợp báo cáo nhóm. [Nhật ký SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/worklogs/week-4-sv1.md) · [Bộ script tuần 4](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/infra/week-4/README.md)
- **SV2 · `[CHỜ SV2 >= 8 giờ thực tế]`** dựng lại hạ tầng trên Account `504699785828`, thực thi ca 3 người tranh 1 vé, TC09 có điều tiết (`500/500`), 2 lượt TC09 đồng thời, lưu 17 ảnh chụp cùng log JSON gốc, quay Phần 2 Video Demo và chạy dọn dẹp/xuất Cost Explorer cuối đợt. [Nhật ký SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/worklogs/week-4-sv2.md) · [Biên bản kiểm thử SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-4/sv2-test-results.md) · [Danh mục bằng chứng SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-4/sv2/README.md)

## 2. Kết quả tái dựng hạ tầng và kiểm thử tuần 4

- **Tái dựng an toàn (`9/10` concurrency)**: Hạ tầng dựng lại thành công trên Account `504699785828` (`Purchase=4, Worker=3, OrderQuery=1, Availability=1`), không phát sinh cảnh báo hay khóa tài khoản Vocareum.
- **Ca 3 người tranh 1 vé (`show-w4-race-ee6afd0a7314`, giãn cách `0,38 ms`, `AWS_IAM`)**: Đạt — 3× HTTP `202`, đối soát **`1 CONFIRMED`, `2 TICKET_TAKEN`, `1` vé `SOLD`, tồn `0`, `0` bán trùng**. [JSON gốc](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-4/sv2/logs/one-ticket-race.json)
- **TC09 có điều tiết (`show-tc09-w4-paced-20261230-095450-0892a3`, `1 req/s`, tối đa `2` in-flight, ký `AWS_IAM`)**: Đạt **`500/500` yêu cầu** sau `501` lần gọi HTTP (`495`× `202` + `1`× `403` ở lượt đầu `p50/p95/p99 = 70,19/96,84/852,05 ms`; chạy tiếp `5` lần gồm retry `403` và `4` yêu cầu còn lại đều nhận `202`). Đối soát cuối lúc `10:15:00 UTC`: **`100 CONFIRMED`, `400 TICKET_TAKEN`, `100` vé `SOLD`, tồn `0`, `0` bán trùng**, SQS FIFO và DLQ trống (`0`). [JSON đối soát cuối](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/evidence/week-4/sv2/logs/paced/reconcile-resumed.json)
- **TC09 đồng thời (500 yêu cầu dồn cùng lúc)**: Ghi nhận riêng cả Tuần 3 Run A (Account `764619658840`, tiếp nhận `112/500`, đối soát sạch `112/112` với `74 CONFIRMED / 38 TICKET_TAKEN / 0 bán trùng`) và 2 lượt Tuần 4 trên Account `504699785828` (mỗi lượt tiếp nhận `4/500` do throttle tại biên dưới trần `9/10`, `274` lần throttle và `0` lỗi thực thi; cả `4/4` đơn tiếp nhận đều đối soát sạch, `0` bán trùng).

## 3. Tối ưu chi phí, bảo mật và dọn dẹp tài nguyên

- **Kiến trúc `$0 idle`**: Dùng DynamoDB VPC Gateway Endpoint thay NAT Gateway (tiết kiệm `~$32.40/tháng`), DynamoDB On-Demand, ElastiCache Redis chỉ bật tạm khi test TC07 rồi xóa ngay (nhờ fallback DynamoDB), không chạy EC2/RDS.
- **Chi phí thực tế**: Giai đoạn Tuần 1–3 trên Account `764619658840` tốn tổng cộng **`~$0.0492`** (`Used $0 of $50`). Giai đoạn Tuần 4 trên Account `504699785828`: `[CHỜ SV2 — cập nhật tổng USD Cost Explorer & ảnh xác nhận dọn dẹp sạch sau --teardown]`. [Báo cáo tối ưu chi phí & dọn dẹp](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-4/cost-optimization-and-cleanup.md)
- **Bảo mật**: Cả 3 route API Gateway giữ `AWS_IAM`, SNS đã khôi phục, S3 bật `Block All Public Access = ON` + `SSE-S3`, dùng duy nhất `LabRole`.

## 4. Commit và khai báo AI

- SV1 [`9f61471`](https://github.com/hoangtungcoder/atomic-ticketing/commit/9f61471) tạo bộ script tái dựng/kiểm thử/dọn dẹp tuần 4 (`29/12`); [`9aca7f7`](https://github.com/hoangtungcoder/atomic-ticketing/commit/9aca7f7) thêm báo cáo tối ưu chi phí, kịch bản demo và nhật ký (`30/12`); `[COMMIT_3_SV1]` hoàn thiện báo cáo tổng kết và hồ sơ nộp (`01/01`).
- SV2 [`23e1af5`](https://github.com/hoangtungcoder/atomic-ticketing/commit/23e1af5) lưu toàn bộ kết quả dựng hạ tầng, kiểm thử tranh vé, TC09 và 17 ảnh minh chứng trên Account `504699785828` (`30/12`); `[COMMIT_FINAL_SV2]` bổ sung ảnh Cost Explorer sau dọn dẹp, link video và hoàn tất nhật ký (`01/01`).

Sinh viên 1 dùng Gemini để cung cấp script dựng lại bộ khung hạ tầng dựa trên cấu hình và thông số như đã triển khai trên lab sinh viên 1 trước đó, sau đó tự kiểm tra cú pháp, rà soát code tuần trước, đối chiếu số liệu trên nhánh Sinh viên 2, tự quay Phần 1 video demo và hoàn thiện báo cáo tổng kết. Sinh viên 2 dùng Codex để hỗ trợ chuẩn bị script kiểm thử trên CloudShell và đối chiếu log, sau đó trực tiếp mở Learner Lab `504699785828`, dựng lại hệ thống, thực hiện các lượt kiểm thử tải, chụp ảnh minh chứng theo từng mốc, `[CHỜ SV2: quay Phần 2 video demo, dọn dẹp tài nguyên và xuất Cost Explorer]`. [Chi tiết báo cáo và khai báo](https://github.com/hoangtungcoder/atomic-ticketing/blob/main/docs/reports/week-4/group-report.md)
