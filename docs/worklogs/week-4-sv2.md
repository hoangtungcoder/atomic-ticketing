# Worklog Tuần 4 — Tống Hoàng Tùng (`24110374`, SV2)

**Giai đoạn** Tuần 4, phiên đã ghi nhận ngày 30/12/2026

**Môi trường AWS** Learner Lab Account `504699785828`, Region `us-east-1`, stage `week4`

| Buổi / Ngày | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| 30/12/2026 (Chiều) | — | Mở Learner Lab của SV2, kiểm tra `LabRole` và quota. Chuẩn bị công cụ TC09 cho API và account mới. Dựng stage `week4` bằng script SV1, xác minh reserved concurrency 9/10. | [Ảnh Lab và bootstrap](../evidence/week-4/sv2/README.md) |
| 30/12/2026 (Chiều) | — | Chạy TC09 với 500 request đồng thời trên hai sự kiện riêng. Khóa lại API, đối soát DynamoDB, kiểm tra SQS và đọc metric Purchase Lambda. | Mỗi lượt nhận 4/500 yêu cầu và khớp đủ 4 đơn. [Log tải đồng thời và CloudWatch](../evidence/week-4/sv2/README.md) |
| 30/12/2026 (Chiều) | — | Chạy ca ba người tranh một vé với API giữ `AWS_IAM`. Chạy tải có điều tiết 1 yêu cầu/giây, kiểm tra phản hồi `403`, gửi tiếp các yêu cầu chưa nhận và đối soát lần cuối. | Ca tranh vé có 1 đơn xác nhận và 2 đơn bị từ chối. Lượt điều tiết đủ 500 đơn sau 501 lần gọi HTTP. [Kết quả AWS](../reports/week-4/sv2-test-results.md) |
| 30/12/2026 (Chiều) | — | Chụp ảnh theo từng mốc. Tổng hợp log gốc, lưu script đã thực thi và rà số liệu với báo cáo. | [Danh mục ảnh và log](../evidence/week-4/sv2/README.md) · [Bản sao script CloudShell](../../tests/week-4/cloudshell/) |
| **Tổng thực tế SV2 đã ghi nhận** | **3 giờ** | Phiên ngày 30/12/2026. Còn 5 giờ để đạt mốc 8 giờ của tuần. | |

SV2 trực tiếp mở Lab, thực hiện bootstrap và chụp các ảnh preflight, tải và đối soát theo từng mốc. Codex hỗ trợ chuẩn bị công cụ, thực thi các ca bổ sung trên CloudShell, đối chiếu số liệu và soạn tài liệu. SV2 xác nhận 3 giờ thực tế cho cả phiên ngày 30/12. Dấu — thể hiện thời lượng được ghi chung cho phiên.
