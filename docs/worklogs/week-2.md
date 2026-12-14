# Worklog Tuần 2 — High-load Event Ticketing System

**Giai đoạn**: Tuần 2 (`12/12/2026 – 18/12/2026`)  
**Môi trường AWS**: Learner Lab Account `764619658840`, Region `us-east-1`, Tags `Project=HighLoadTicketing`, `Owner=24110178`

---

## 1. Sinh viên 1 — Bùi Nguyễn Nhật Duy (`24110178`, Trưởng nhóm)

| Buổi / Ngày | Thời lượng | Công việc đã thực hiện | Kết quả / Bằng chứng |
| :--- | :---: | :--- | :--- |
| 14/12/2026 (Sáng) | 2.0 giờ | Viết bộ script hạ tầng Tuần 2 (`week2_setup_core.sh`, `week2_setup_redis.sh`, `week2_cleanup_redis.sh`, `week2_seed_data.py`, `week2_deploy_sv1_lambdas.sh`) tuân thủ `LabRole` và tags chuẩn. | Script hoàn chỉnh trong `infra/`. |
| 14/12/2026 (Chiều) | 2.5 giờ | Viết code Python thuần (`boto3` + raw TCP RESP socket) cho `ticket_worker` (`TransactWriteItems` + SNS chống gửi lặp) và `availability` (Cache-Aside Redis + DynamoDB fallback), cùng script test `tests/week2_test_sv1_components.py`. | Code trong `src/ticket_worker/`, `src/availability/`, `tests/`. |
| 14/12/2026 (Tối) | 2.5 giờ | Triển khai thực tế trên AWS Learner Lab (`764619658840`, `us-east-1`): 3 bảng DynamoDB, SQS FIFO + DLQ (`maxReceiveCount=3`), SNS Standard (xác nhận email), ElastiCache Redis OSS (`cache.t4g.micro`), 2 hàm Lambda (`Reserved=3` & `Reserved=2`). | Ảnh `w2_01` → `w2_04` trong `docs/evidence/week-2/`. |
| 14/12/2026 (Tối) | 1.5 giờ | Chạy test thành phần **TC10**, **TC08**, **TC07** (Pass 100%), xóa cụm ElastiCache Redis kiểm tra 0 EC2/NAT/Redis chạy ngầm, test lại TC07 fallback (`dynamodb_fallback`), chuẩn hóa 8 ảnh PNG và push nhánh `week2/sv1-core-services`. | Ảnh `w2_05` → `w2_08` trong `docs/evidence/week-2/`. |
| **Tổng SV1** | **8.5 giờ** | | |

---

## 2. Sinh viên 2 — Tống Hoàng Tùng (`24110374`)

*(SV2 cập nhật chi tiết giờ làm phần `purchase_lambda`, `order_query_lambda`, `API Gateway` và script test `TC01–TC06` trên nhánh của SV2 trước khi merge vào `main`.)*
