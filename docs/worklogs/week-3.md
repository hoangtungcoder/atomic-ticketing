# Worklog Tuần 3 — High-load Event Ticketing System

**Giai đoạn** Tuần 3 (23–25/12/2026)

**Môi trường AWS** Learner Lab Account `764619658840`, Region `us-east-1`

**Hạn nộp** 15:00 ngày 25/12/2026 (giờ Việt Nam)

---

## 1. Sinh viên 1 — Bùi Nguyễn Nhật Duy (`24110178`, Trưởng nhóm)

| Buổi / Ngày | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| 23/12/2026 (Chiều) | 2 giờ | Rà soát phản hồi tuần 2, thống nhất kế hoạch với SV2 và chuẩn bị script CloudWatch, mẫu CloudFormation, kịch bản TC04/TC05 và đối soát DynamoDB. | [Báo cáo SV1](../reports/week-3/sv1-report.md), [commit b0b51fa](https://github.com/hoangtungcoder/atomic-ticketing/commit/b0b51fa). |
| 24/12/2026 (Sáng) | 3 giờ 30 phút | Dựng CloudWatch Dashboard và ba alarm, kiểm tra mẫu CloudFormation, chạy TC04 (worker thử lại sau lỗi tạm thời) và TC05 (message vượt ngưỡng retry vào DLQ). Đối soát ba bảng DynamoDB, kiểm tra cấu hình IAM và Cost Explorer. | TC04 và TC05 đạt. [Ảnh CloudWatch, DLQ và đối soát](../evidence/week-3/sv1/README.md). |
| 24/12/2026 (Chiều/tối) | 2 giờ 30 phút | Chuẩn bị dữ liệu và cấu hình AWS cho TC09 Run A và Run B. Đối soát Run A trên Orders, Tickets và Events. Bàn giao JSON và ảnh ghi nhận Learner Lab bị vô hiệu hóa sau Run B. | Run A đạt 4/4 điều kiện đối soát, ghi nhận 0 vé bán lố. [Ảnh và JSON bàn giao](../evidence/week-3/README.md), [commit 224fd46](https://github.com/hoangtungcoder/atomic-ticketing/commit/224fd46). |
| **Tổng thời lượng thực tế SV1** | **8 giờ** | | |

Nguồn thời lượng SV1 là [worklog chi tiết của SV1](week-3-sv1.md). Mục rà soát sáng 25/12 được ghi là dự kiến trong worklog đó.

---

## 2. Sinh viên 2 — Tống Hoàng Tùng (`24110374`)

| Buổi / Ngày | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| 23/12/2026 | 2 giờ 30 phút | Chuẩn bị TC09 từ API và cấu trúc DynamoDB tuần 2. Viết script phát 500 request đồng thời (100 vé, 5 người mua mỗi vé), ghi mã HTTP và độ trễ p50/p95/p99. Bổ sung kiểm tra dữ liệu đầu vào và đối soát theo `orderId`. | [Script và hướng dẫn TC09](../../tests/week-3/README.md), [commit 095330f](https://github.com/hoangtungcoder/atomic-ticketing/commit/095330f). |
| 24/12/2026 | 3 giờ 30 phút | SV2 chạy script TC09 cho Run A và Run B, mỗi lượt gửi 500 yêu cầu đồng thời trên một sự kiện riêng. SV2 lưu JSON gốc của hai lượt và đối chiếu số đơn Run A mà API tiếp nhận với kết quả DynamoDB do SV1 cung cấp. | Run A nhận 112/500 yêu cầu với HTTP `202` và đối soát đủ 112 đơn. Run B nhận 435/500 yêu cầu với HTTP `202`, chưa có dữ liệu đối soát vì Lab bị vô hiệu hóa. [Log tải và minh chứng](../evidence/week-3/README.md), [commit 08bae79](https://github.com/hoangtungcoder/atomic-ticketing/commit/08bae79). |
| 25/12/2026 | 2 giờ | Hoàn thiện Security Audit, đối chiếu minh chứng của hai nhánh và tổng hợp hồ sơ tuần 3. Ghi kế hoạch chuyển sang Learner Lab của SV2 trong tuần 4. | [Báo cáo nhóm](../reports/week-3/group-report.md), [Submission Summary](../reports/week-3/submission-summary.md), [commit ad116ea](https://github.com/hoangtungcoder/atomic-ticketing/commit/ad116ea). |
| **Tổng thời lượng thực tế SV2** | **8 giờ** | | |

Tống Hoàng Tùng xác nhận tổng thời lượng 8 giờ.

---

## Sử dụng AI

- **SV1** dùng Gemini hỗ trợ soạn bản nháp script và tài liệu. SV1 trực tiếp triển khai, chạy kiểm thử, đối soát DynamoDB và chụp bằng chứng trên Learner Lab. [Khai báo trong báo cáo SV1](../reports/week-3/sv1-report.md).
- **SV2** dùng ChatGPT Codex để hỗ trợ soạn script phát tải, logic đối soát và hướng dẫn. Ngày 24/12, SV2 chạy hai lượt TC09 với Codex hỗ trợ thực thi lệnh theo yêu cầu, lưu log gốc và tổng hợp số liệu. [Khai báo trong báo cáo nhóm](../reports/week-3/group-report.md).
