# Minh chứng kiểm thử tuần 4 của SV2

Ảnh gốc được sao chép từ thư mục minh chứng của SV2 và giữ nguyên tên tệp. Các liên kết dưới đây trỏ tới ảnh chính của từng nhóm. Thư mục có cả các ảnh ghi lại quá trình chuẩn bị trong CloudShell.

| Nội dung | Ảnh chính | Log gốc |
| --- | --- | --- |
| Kiểm tra Learner Lab và LabRole | [Account, Region, quota và nhánh làm việc](<screenshots/Screenshot 2026-12-30 145824.png>) | |
| Bootstrap stage `week4` | [Kết quả dựng hạ tầng](<screenshots/Screenshot 2026-12-30 153233.png>) | |
| TC09 đồng thời, Run A | [Preflight](<screenshots/Screenshot 2026-12-30 153531.png>) · [Kết quả tải](<screenshots/Screenshot 2026-12-30 153616.png>) · [Khôi phục IAM](<screenshots/Screenshot 2026-12-30 153651.png>) · [Độ sâu SQS](<screenshots/Screenshot 2026-12-30 153951.png>) · [CloudWatch](<screenshots/Screenshot 2026-12-30 154254.png>) | [Preflight](logs/concurrent-a/preflight.json) · [500 phản hồi](logs/concurrent-a/load.json) · [Đối soát](logs/concurrent-a/reconcile.json) |
| TC09 đồng thời, lượt chạy lại | | [Preflight](logs/concurrent-retest/preflight.json) · [500 phản hồi](logs/concurrent-retest/load.json) · [Đối soát](logs/concurrent-retest/reconcile.json) · [Throttles](logs/concurrent-retest/metric-purchase-Throttles.json) · [Invocations](logs/concurrent-retest/metric-purchase-Invocations.json) · [Errors](logs/concurrent-retest/metric-purchase-Errors.json) |
| Ba yêu cầu tranh một vé | [Kết quả trước và sau](screenshots/w4_sv2_one_ticket_race_pass.jpg) | [Dữ liệu trước test, từng mã đơn và đối soát](logs/one-ticket-race.json) |
| TC09 có điều tiết | [Preflight](<screenshots/Screenshot 2026-12-30 165806.png>) · [Lượt đầu dừng ở 496](<screenshots/Screenshot 2026-12-30 171001.png>) · [Đối soát 495 đơn](<screenshots/Screenshot 2026-12-30 171246.png>) · [Hoàn tất 500 sau khi chạy tiếp](<screenshots/Screenshot 2026-12-30 171546.png>) | [Preflight](logs/paced/preflight.json) · [Log lượt đầu](logs/paced/load.json) · [Từng lần gửi ban đầu](logs/paced/load-requests.jsonl) · [Đối soát 495 đơn](logs/paced/reconcile-partial.json) · [Năm lần gọi tiếp nối](logs/paced/resume-requests.jsonl) · [Đối soát tổng](logs/paced/reconcile-resumed.json) |
| Teardown và audit sau dọn dẹp, 01/01/2027 07:54:27 UTC | [Ảnh CloudShell](<screenshots/Screenshot 2027-01-01 145747.png>) | Bộ đếm EC2 đang chạy, NAT Gateway, Redis, RDS và EIP đều bằng 0. Audit ghi API, bốn Lambda và bucket đã vắng mặt. VPC còn chờ Lambda ENI giải phóng tại thời điểm chụp. |

Các log được xuất trực tiếp từ CloudShell. [Báo cáo SV2](../../../reports/week-4/sv2-test-results.md)
