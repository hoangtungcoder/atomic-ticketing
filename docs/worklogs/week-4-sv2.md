# Worklog Tuần 4 — Tống Hoàng Tùng (`24110374`, SV2)

**Giai đoạn** Tuần 4, từ 30/12/2026 đến 01/01/2027

**Môi trường AWS** Learner Lab Account `504699785828`, Region `us-east-1`, stage `week4`

| Buổi / Ngày | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| 30/12/2026 (Chiều) | — | Mở Learner Lab của SV2, kiểm tra `LabRole` và quota. Chuẩn bị công cụ TC09 cho API và account mới. Dựng stage `week4` bằng script SV1, xác minh reserved concurrency 9/10. | [Ảnh Lab và bootstrap](../evidence/week-4/sv2/README.md) |
| 30/12/2026 (Chiều) | — | Chạy TC09 với 500 request đồng thời trên hai sự kiện riêng. Khóa lại API, đối soát DynamoDB, kiểm tra SQS và đọc metric Purchase Lambda. | Mỗi lượt nhận 4/500 yêu cầu và khớp đủ 4 đơn. [Log tải đồng thời và CloudWatch](../evidence/week-4/sv2/README.md) |
| 30/12/2026 (Chiều) | — | Chạy ca ba người tranh một vé với API giữ `AWS_IAM`. Chạy tải có điều tiết 1 yêu cầu/giây, kiểm tra phản hồi `403`, gửi tiếp các yêu cầu chưa nhận và đối soát lần cuối. | Ca tranh vé có 1 đơn xác nhận và 2 đơn bị từ chối. Lượt điều tiết đủ 500 đơn sau 501 lần gọi HTTP. [Kết quả AWS](../reports/week-4/sv2-test-results.md) |
| 30/12/2026 (Chiều) | — | Chụp ảnh theo từng mốc. Tổng hợp log gốc, lưu script đã thực thi và rà số liệu với báo cáo. | [Danh mục ảnh và log](../evidence/week-4/sv2/README.md) · [Bản sao script CloudShell](../../tests/week-4/cloudshell/) |
| 31/12/2026 | 2 giờ | Chạy thử và kiểm tra các bước chuẩn bị cho phần demo Tuần 4. | Thời lượng SV2 xác nhận. |
| 01/01/2027 | 3 giờ | Thực hành chạy lại ca tranh vé trên CloudShell, kiểm tra output, rà các bước đối soát, chạy teardown và chụp audit sau dọn dẹp. | Thời lượng SV2 xác nhận. [Hướng dẫn chạy và dò lỗi](../demo/week-4-sv2-recording-guide.md) · [Ảnh teardown và audit](<../evidence/week-4/sv2/screenshots/Screenshot 2027-01-01 145747.png>) |
| **Tổng thực tế SV2** | **8 giờ** | **3 giờ** ngày 30/12, **2 giờ** ngày 31/12 và **3 giờ** ngày 01/01. | |

SV2 trực tiếp mở Lab, thực hiện bootstrap, chạy thử, kiểm tra kết quả và chụp các ảnh preflight, tải và đối soát theo từng mốc. Codex hỗ trợ viết script kiểm thử. Các lượt chạy bổ sung có Codex hỗ trợ thực thi được ghi trong biên bản kiểm thử và hướng dẫn demo. Tổng 8 giờ là thời lượng làm việc SV2 xác nhận. Bốn dòng ngày 30/12 dùng chung 3 giờ cho cả phiên. [Biên bản kiểm thử](../reports/week-4/sv2-test-results.md)
