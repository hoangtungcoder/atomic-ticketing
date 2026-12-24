# Bàn giao dữ liệu & bằng chứng TC09 (Tuần 3) cho SV2 (`24110374`)

- **Người bàn giao**: SV1 — Bùi Nguyễn Nhật Duy (`24110178`)
- **Người nhận**: SV2 — Tống Hoàng Tùng (`24110374`)
- **AWS Environment**: Learner Lab Account `764619658840` | Region `us-east-1` (`N. Virginia`)
- **Ngày thực hiện**: `24/12/2026`
- **Commit #1 của SV1 (đã push)**: `b0b51fa` trên nhánh `origin/week3/sv1-monitoring-dlq` *(đủ 6 ảnh `w3_01` → `w3_06`: CloudWatch Dashboard, 3 Alarms, CloudFormation `validate-template`, TC04, TC05, SQS FIFO DLQ Console, đối soát 3 bảng TC04/TC05, kiểm tra bảo mật `AWS_IAM` & Cost Explorer `~$0.049`)*.

---

## 1. Danh mục file trong gói bàn giao (`Tuan3_ban_giao_sv2.zip`)

| File trong gói | Thời điểm (UTC) | Nội dung minh chứng |
| :--- | :---: | :--- |
| `ban-giao-sv2-week3-tc09.md` | `24/12/2026` | Tài liệu tổng hợp số liệu Run A, Run B, sự cố Vocareum guardrail & hướng dẫn chốt báo cáo Tuần 3. |
| `reconcile-20261224-a-summary.json` | `07:57:00Z` | Trích nguyên văn phần `summary`, `event`, `loadComparison` từ `tc09-reconcile.py` + SQS/DLQ sau Run A. |
| `evidence/w3_07_tc09_run_a_preflight.png` | `07:46:32Z` | Preflight Run A (`show-tc09-20261224-a`): chỉ mở tạm `POST /purchases = NONE`, 2 route `GET` khóa `AWS_IAM`, stage throttling `Burst=500 / Rate=200`, `SNS_TOPIC_ARN=""`, SQS trigger `Enabled`. |
| `evidence/w3_08_tc09_run_a_reconcile.png` | `07:56:59Z` | Đối soát 3 bảng DynamoDB sau Run A bằng cả `week3_reconcile.py` & `tc09-reconcile.py`: `initial=100, remaining=26, SOLD=74, CONFIRMED=74, TICKET_TAKEN=38, total=112`, **4/4 bất biến PASS (`mismatches=0`)**, `SQS=0`, `DLQ=1` (của TC05). |
| `evidence/w3_09_tc09_run_b_preflight.png` | `08:13:10Z` | Preflight Run B (`show-tc09-20261224-b`): `freshFixture=True` (`100` vé `AVAILABLE`, `0` order), `ticketing-sv2-purchase ReservedConcurrentExecutions=50`, `Worker=3`, `SNS_TOPIC_ARN=""`, `Trigger=Enabled`, `Throttling Burst=600 / Rate=500`, `POST /purchases=NONE`, `GET=AWS_IAM`. |
| `evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png` | `08:38Z` | Bằng chứng thực tế CloudShell bị chặn bởi explicit-deny policy `arn:aws:iam::764619658840:policy/voc-cancel-cred` ngay sau Run B. |
| `evidence/w3_11_learner_lab_deactivated_zero_cost.png` | `08:41Z` | Bằng chứng giao diện AWS Academy Learner Lab: **`Used $0 of $50`** (không hết ngân sách), `00:00`, thông báo `AWS account deactivated at 2026-12-24T00:30:27-08:00` (`08:30:27Z` = `15:30:27` giờ VN). |

---

## 2. Bảng tổng hợp so sánh TC09 — Run A vs. Run B

| Chỉ số | Run A (`show-tc09-20261224-a`) | Run B (`show-tc09-20261224-b`) |
| :--- | :--- | :--- |
| **Thời điểm bắn tải (UTC)** | `07:48:59 – 07:49:12Z` (`14:48:59 – 14:49:12` VN) | `08:24:29.542 – 08:24:34.158Z` (`15:24:29 – 15:24:34` VN) |
| **Cấu hình Lambda Concurrency** | `Purchase=2, Worker=3, Query=2, Avail=2` (tổng `9/10`) | `Purchase=50, Worker=3, Query=2, Avail=2` (tổng `57/1000` trên API `get-account-settings`) |
| **Cấu hình API Gateway Stage `week2`** | `POST /purchases = NONE` (2 route `GET = AWS_IAM`), `Burst=500 / Rate=200` | `POST /purchases = NONE` (2 route `GET = AWS_IAM`), `Burst=600 / Rate=500` |
| **SNS Email trên Worker** | Đã tạm tắt (`SNS_TOPIC_ARN=""`) | Đã tạm tắt (`SNS_TOPIC_ARN=""`) |
| **Tổng request gửi (`tc09-load.mjs`)** | `500` (`100` vé × `5` buyer, không retry) | `500` (`100` vé × `5` buyer, không retry) |
| **HTTP `202` hợp lệ (có `orderId`)** | **`112` (`22.4%`)** | **`435` (`87.0%`)** *(tăng 3.88×)* |
| **HTTP `503`** | `388` | `65` *(giảm 5.97×)* |
| **HTTP `429` / Timeout** | `0 / 0` | `0 / 0` |
| **Độ trễ `p50 / p95 / p99` toàn lượt** | `9.81s / 11.34s / 11.50s` | **`3.90s / 4.17s / 4.23s`** *(nhanh hơn ~2.5×)* |
| **Đối soát 3 bảng DynamoDB (`Orders/Tickets/Events`)** | **ĐÃ ĐỐI SOÁT — 4/4 BẤT BIẾN PASS (`mismatches=0`)**<br>• `initial=100, remaining=26, SOLD=74`<br>• `Orders=112` (`CONFIRMED=74`, `TICKET_TAKEN=38`, `unsettled=0`)<br>• `problems=[]`, `duplicateConfirmedTicketIds=[]`, `ordersWithoutHttp202=[]` (**0 đơn ma từ 388 lỗi `503`**)<br>• `SQS purchase.fifo = 0/0`, `DLQ = 1` *(chỉ còn message TC05 sáng 24/12)* | **CHƯA ĐỐI SOÁT ĐƯỢC TRÊN DYNAMODB** vì Vocareum tự động deactivate tài khoản lúc `08:30:27Z` (`voc-cancel-cred`), đúng 6 phút sau khi Run B kết thúc (xem Mục 3). |

### Output nguyên văn `week3_reconcile.py` & SQS/DLQ sau Run A (`07:56:59Z`)
```text
=== SQS / DLQ POST-RUN A | UTC: 2026-12-24T07:56:57Z ===
ticketing-purchase.fifo -> {
    "ApproximateNumberOfMessages": "0",
    "ApproximateNumberOfMessagesNotVisible": "0"
}
ticketing-purchase-dlq.fifo -> {
    "ApproximateNumberOfMessages": "1",
    "ApproximateNumberOfMessagesNotVisible": "0"
}
=== SV1 week3_reconcile.py ===
=== Reconciliation Report | UTC: 2026-12-24T07:56:59.881190+00:00 ===
EventId          : show-tc09-20261224-a (status=OPEN)
Inventory        : initial=100, remaining=26
Tickets          : total=100, SOLD=74, AVAILABLE=26
Orders by status : {'TICKET_TAKEN': 38, 'CONFIRMED': 74} (total=112)
SQS / DLQ depth  : purchase.fifo=0, purchase-dlq.fifo=1
Invariant 1 (SOLD == CONFIRMED)              : PASS
Invariant 2 (distinct ticketId == CONFIRMED) : PASS
Invariant 3 (initial == remaining + SOLD)    : PASS
Invariant 4 (Tickets.orderId == Orders)      : PASS (mismatches=0)
[PASS] ALL 4 INVARIANTS VERIFIED — ZERO OVERSELLING!
```

---

## 3. Ghi nhận sự cố thực tế Vocareum Guardrail sau Run B (đưa vào mục Troubleshooting & Bài học Tuần 3)

- **Diễn biến**:
  - Trước Run B, `aws lambda get-account-settings` trả về `ConcurrentExecutions=1000` (`Unreserved=991`) và AWS CLI chấp nhận lệnh `put-function-concurrency --reserved-concurrent-executions 50` lúc `08:13:10Z`.
  - Lúc `08:24:29–08:24:34Z`, Run B bắn 500 request đồng thời và tiếp nhận `435` request trong ~4 giây.
  - Đúng 6 phút sau (`08:30:27Z` = `2026-12-24T00:30:27-08:00` = `15:30:27` giờ VN), hệ thống guardrail nền của Vocareum AWS Academy Learner Lab tự động gắn policy **`arn:aws:iam::764619658840:policy/voc-cancel-cred`** và đặt trạng thái **`AWS account deactivated`** (bấm `Start Lab` không khởi động lại được).
- **Xác minh không vượt ngân sách**:
  - Ảnh Learner Lab (`w3_11_learner_lab_deactivated_zero_cost.png`) xác nhận **`Used $0 of $50`**.
  - Ảnh Cost Explorer sáng `24/12` (`w3_03_reconcile_security_cost.png` trong Commit #1 `b0b51fa`) xác nhận tổng chi phí cả tháng 12 chỉ **`~$0.049`** (`0` EC2, `0` NAT Gateway, `0` ElastiCache, `0` RDS).
- **Ý nghĩa kỹ thuật & Kết luận trung thực**:
  - **Không thể** chạy bước đối soát DynamoDB cho Run B, không thể chụp thêm CloudWatch Dashboard sau Run B và không thể chạy lệnh tay khóa lại `POST /purchases` về `AWS_IAM` (nhưng chính policy `voc-cancel-cred` / trạng thái deactivated của Vocareum đã khóa toàn bộ tài khoản AWS).
  - Sự cố xác thực bằng thực nghiệm khuyến nghị Tuần 1 của nhóm: dù API AWS báo `1000`, môi trường AWS Academy Learner Lab áp dụng **guardrail nền nghiêm ngặt ở ngưỡng 10 concurrent Lambda** — vượt ngưỡng này trong bài tải đồng thời sẽ kích hoạt khóa tài khoản tự động.
  - **Hướng xử lý cho Tuần 4**: SV1 sẽ gửi email báo GVHD (`phunghx@hcmute.edu.vn`) kèm ảnh `Used $0 of $50` để nhờ hỗ trợ mở lại/cấp lại Learner Lab `[197937]` (và toàn bộ hạ tầng Tuần 1–3 đã có script tự động hóa nên dựng lại trong ~5 phút nếu cần).

---

## 4. Gợi ý cấu trúc để SV2 tự push lên nhánh `week3/sv2-loadtest-security` & tổng hợp báo cáo Tuần 3

1. **Đường dẫn gợi ý tránh xung đột khi merge với SV1 (`week3/sv1-monitoring-dlq`)**:
   - SV1 giữ các file trong: `docs/evidence/week-3/sv1/`, `docs/reports/week-3/sv1-report.md`, `docs/worklogs/week-3-sv1.md`, `infra/week-3/`, `src/ticket_worker/lambda_function.py`, `tests/week-3/week3_test_tc04_tc05.py`, `tests/week-3/week3_reconcile.py`.
   - SV2 có thể đặt file tải & đối soát vào `docs/evidence/week-3/sv2/` (gồm `load-20261224-a.json`, `load-20261224-b.json`, `reconcile-20261224-a-summary.json`, và các ảnh `w3_07` → `w3_11` nếu muốn gắn trực tiếp vào báo cáo SV2/nhóm), đồng thời cập nhật `docs/evidence/week-3/README.md`, `docs/reports/week-3/group-report.md` (hoặc `sv2-report.md`) và `docs/worklogs/week-3.md`.
2. **Nhắc lại 3 lưu ý chấm bài của thầy Phụng trước hạn `15:00` ngày `25/12/2026`**:
   - Nộp **100% Markdown trực tiếp** vào khung báo cáo trên `projects-fit.hcmute.edu.vn`, **KHÔNG đính kèm file** `.docx`/`.pdf`/`.zip` (quy tắc R4).
   - Mọi ảnh PNG và JSON minh chứng đều để trong `docs/evidence/week-3/` trên GitHub và dẫn link rõ ràng trong báo cáo.
   - Mục **Khai báo sử dụng AI** tách rõ **phần AI hỗ trợ tạo khung** vs. **phần sinh viên tự thực hiện, chỉnh sửa & xác minh thực tế** (khớp giữa form web và nội dung báo cáo).
