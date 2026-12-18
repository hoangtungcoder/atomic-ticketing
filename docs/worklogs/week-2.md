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

| Ngày | Thời lượng ước tính | Công việc đã thực hiện | Kết quả và bằng chứng |
| :--- | :--- | :--- | :--- |
| 17/12/2026 | 2 giờ 30 phút | Viết Purchase Lambda và Order Query Lambda. Chuẩn bị script CloudShell để SV1 triển khai hai hàm và nối ba route HTTP API. | [Purchase Lambda](../../src/purchase_lambda/lambda_function.py), [Order Query Lambda](../../src/order_query_lambda/lambda_function.py), [script triển khai](../../infra/week2/week2_deploy_sv2_cloudshell.sh). |
| 17/12/2026 | 1 giờ 15 phút | Phối hợp bàn giao stage `week2`. SV1 chạy script trong Learner Lab, bật lại trigger SQS và kiểm tra dữ liệu thử trước khi SV2 gửi request. | [Báo cáo bàn giao và 3 ảnh AWS](../evidence/week-2/deployment/bao_cao_deploy_sv2.md). |
| 17–18/12/2026 | 2 giờ | Chuẩn bị collection, environment và script tạo lại dữ liệu thử cho luồng mua, tranh vé, hết vé, cache và SNS. | [Bộ Postman](../../tests/postman/README.md), [hướng dẫn chuẩn bị dữ liệu thử](../../infra/week2/week2_reset_seed_postman.md). |
| 18/12/2026 | 2 giờ 30 phút | Chạy Postman Desktop trên dữ liệu SV1 bàn giao. Lấy mã đơn của folder 01 cho ca SNS. Lưu một ảnh mỗi request và ghi lại lần chạy lại 05.1. | [Báo cáo Postman và 19 ảnh](../evidence/week-2/postman-report.md). Đủ 19 request, 67 assertion đạt sau khi chạy lại 05.1. |

**Tổng thời lượng ước tính của SV2: 8 giờ 15 phút.** Thời lượng được ước tính theo khối lượng công việc đã ghi trong bảng. TC04 (retry của worker), TC05 (redrive vào DLQ) và báo cáo Postman CLI đầy đủ vẫn chờ bằng chứng riêng.

SV2 dùng ChatGPT Codex để hỗ trợ soạn mã và script, chuẩn bị collection, thao tác Postman, lưu ảnh và tổng hợp báo cáo. Báo cáo bàn giao ghi phần SV1 triển khai trên Learner Lab. Báo cáo Postman ghi kết quả quan sát qua API Gateway.
