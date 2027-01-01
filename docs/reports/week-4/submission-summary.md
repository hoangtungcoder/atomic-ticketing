# High-load event ticketing system · Kết quả tuần 4

**Nhóm Capstone** · Bùi Nguyễn Nhật Duy (24110178, SV1) và Tống Hoàng Tùng (24110374, SV2)

Nhóm đã dựng lại hệ thống trên AWS Academy Learner Lab `504699785828`, Region `us-east-1`, stage `week4`. Ca ba người tranh một vé có đúng một đơn được xác nhận. TC09 có điều tiết đối soát đủ 500 mã đơn sau 501 lần gọi HTTP, bán đủ 100 vé và không phát hiện vé bán trùng. Hai lượt TC09 đồng thời tiếp nhận 4/500 yêu cầu mỗi lượt. [Repository](https://github.com/hoangtungcoder/atomic-ticketing) · [Bản tổng kết kỹ thuật của SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/5ef9e1a/docs/reports/week-4/group-report.md) · [Biên bản kiểm thử SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/23e1af5/docs/reports/week-4/sv2-test-results.md)

## 1. Phân công và thời lượng

- **SV1 · 8 giờ 30 phút.** Duy chuẩn bị ba script bootstrap, kiểm soát phiên thử và audit/dọn dẹp; lập báo cáo chi phí, rà kết quả Tuần 4 và quay Phần 1 theo nhật ký. [Nhật ký SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/5ef9e1a/docs/worklogs/week-4-sv1.md) · [Hướng dẫn hạ tầng](https://github.com/hoangtungcoder/atomic-ticketing/blob/9aca7f7/infra/week-4/README.md)
- **SV2 · 8 giờ.** Tùng trực tiếp dựng stage `week4`, chạy thử trên Learner Lab, kiểm tra kết quả, chụp ảnh và lưu log. Ngày 30/12/2026 ghi nhận 3 giờ. Ngày 31/12/2026 bổ sung 2 giờ chạy thử và kiểm tra bước chuẩn bị demo. Ngày 01/01/2027 bổ sung 3 giờ chạy lại, kiểm tra output, rà quy trình đối soát và chạy teardown. [Nhật ký SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/week4/sv2-tc09/docs/worklogs/week-4-sv2.md) · [Danh mục 18 ảnh và log](https://github.com/hoangtungcoder/atomic-ticketing/blob/week4/sv2-tc09/docs/evidence/week-4/sv2/README.md)

Tổng thời lượng nhóm theo worklog là **16 giờ 30 phút**.

## 2. Kết quả kiểm thử trên AWS

| Ca kiểm thử | API tiếp nhận | Kết quả đối soát |
| --- | ---: | --- |
| Ba người tranh một vé | 3/3 HTTP `202` | `1 CONFIRMED`, `2 TICKET_TAKEN`, một vé `SOLD`, tồn 0. |
| TC09 đồng thời, Run A Tuần 3 | 112/500 | Khớp 112 mã đơn, `74 CONFIRMED`, `38 TICKET_TAKEN`, tồn 26, không phát hiện bán trùng. |
| TC09 đồng thời, hai lượt Tuần 4 | 4/500 mỗi lượt | Khớp 4 mã đơn mỗi lượt, bán 4 vé, tồn 96. Cả hai lượt chưa đạt tiêu chí tiếp nhận của bài tải đồng thời. |
| TC09 có điều tiết, Tuần 4 | 500/500 yêu cầu khác nhau sau 501 lần gọi HTTP | `100 CONFIRMED`, `400 TICKET_TAKEN`, 100 vé `SOLD`, tồn 0, không phát hiện bán trùng. |

Ở TC09 có điều tiết, client bắt đầu tối đa 1 yêu cầu/giây, giữ tối đa 2 yêu cầu chưa có phản hồi và ký AWS IAM. Lượt đầu dừng khi gặp một phản hồi `403`. Nhóm kiểm tra phiên bằng GET ký IAM, thử lại yêu cầu đó với cùng khóa rồi gửi bốn yêu cầu còn lại. Đối soát cuối khớp toàn bộ mã đơn từ HTTP `202`. [JSON ca tranh vé](https://github.com/hoangtungcoder/atomic-ticketing/blob/23e1af5/docs/evidence/week-4/sv2/logs/one-ticket-race.json) · [Đối soát TC09 có điều tiết](https://github.com/hoangtungcoder/atomic-ticketing/blob/23e1af5/docs/evidence/week-4/sv2/logs/paced/reconcile-resumed.json) · [Đối soát Run A Tuần 3](https://github.com/hoangtungcoder/atomic-ticketing/blob/30fd422/docs/evidence/week-3/sv2/tc09/reconcile-20261224-a-summary.json)

## 3. Vận hành, chi phí và video

Mức Lambda reserved concurrency của dự án là 9 trên ngưỡng 10 nhóm dùng cho Learner Lab, gồm Purchase 4, Worker 3, Order Query 1, Availability 1. Lần kiểm tra cuối trong hồ sơ ghi ba route `AWS_IAM`, SNS đã khôi phục và Purchase FIFO cùng DLQ đều trống. Kiến trúc dùng DynamoDB Gateway Endpoint cho nhánh đọc trong private subnet. Redis được dùng trong phiên thử cache ở Tuần 2. [Thiết kế mạng](https://github.com/hoangtungcoder/atomic-ticketing/blob/30fd422/docs/architecture/network.svg) · [Bộ script audit và dọn dẹp](https://github.com/hoangtungcoder/atomic-ticketing/blob/9aca7f7/infra/week-4/week4_cleanup_and_cost.sh)

- Audit sau teardown trên account SV2 lúc **07:54:27 UTC ngày 01/01/2027** ghi nhận `EC2_RUNNING=0`, `NAT_GW=0`, `REDIS=0`, `RDS=0`, `EIP=0` và `TOTAL_RESERVED=0`. API, bốn Lambda và bucket dự án đã vắng mặt. VPC còn chờ Lambda ENI giải phóng tại thời điểm chụp. [Ảnh teardown và audit](https://github.com/hoangtungcoder/atomic-ticketing/blob/week4/sv2-tc09/docs/evidence/week-4/sv2/screenshots/Screenshot%202027-01-01%20145747.png)
- Chi phí Tuần 1–3 trên account SV1 khoảng **0,0492 USD**, chủ yếu từ Redis thử tạm. Lần truy vấn Cost Explorer tháng 12 trên account SV2 trước teardown ghi chi phí ước tính xấp xỉ **0 USD**. Audit sau teardown truy vấn kỳ tháng 1 và không hiển thị số chi phí trong ảnh. [Báo cáo chi phí và dọn dẹp](https://github.com/hoangtungcoder/atomic-ticketing/blob/week4/sv2-tc09/docs/reports/week-4/cost-optimization-and-cleanup.md)
- Video demo tối đa 10 phút. [Thư mục Google Drive của nhóm](https://drive.google.com/drive/folders/1-zrlb_FyHG8UouI_76ol3tsCg9RVGiN4?usp=sharing)

## 4. Commit minh chứng

- SV1 bổ sung bộ script hạ tầng ở [9f61471](https://github.com/hoangtungcoder/atomic-ticketing/commit/9f61471), báo cáo chi phí và kịch bản ở [9aca7f7](https://github.com/hoangtungcoder/atomic-ticketing/commit/9aca7f7), báo cáo tổng kết ở [5ef9e1a](https://github.com/hoangtungcoder/atomic-ticketing/commit/5ef9e1a).
- SV2 lưu biên bản kiểm thử, script CloudShell, JSON và 17 ảnh ở [23e1af5](https://github.com/hoangtungcoder/atomic-ticketing/commit/23e1af5).

## 5. Khai báo sử dụng AI

SV1 dùng Gemini để hỗ trợ viết script khung hạ tầng; SV1 trực tiếp rà cấu hình và tổng hợp kết quả. SV2 dùng Codex để hỗ trợ viết script kiểm thử và đối soát. SV2 trực tiếp mở Learner Lab, triển khai stage, chạy thử, kiểm tra output và chụp minh chứng. Biên bản kiểm thử có ghi các lượt bổ sung được Codex hỗ trợ thực thi trên CloudShell. [Nhật ký SV1](https://github.com/hoangtungcoder/atomic-ticketing/blob/5ef9e1a/docs/worklogs/week-4-sv1.md) · [Biên bản kiểm thử SV2](https://github.com/hoangtungcoder/atomic-ticketing/blob/23e1af5/docs/reports/week-4/sv2-test-results.md)
