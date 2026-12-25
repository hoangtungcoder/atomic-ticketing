# Báo cáo nhóm tuần 3 · High-load event ticketing system

Nhóm Capstone gồm Bùi Nguyễn Nhật Duy (24110178, SV1) và Tống Hoàng Tùng (24110374, SV2). Các lượt kiểm thử trong tuần 23–25/12/2026 chạy trên AWS Academy Learner Lab `764619658840`, Region `us-east-1`.

TC04 và TC05 đạt theo bằng chứng của SV1. TC09 có hai lượt, mỗi lượt 500 yêu cầu. Run A đối soát được 112 đơn đã tiếp nhận và không phát hiện bán trùng. Run B tiếp nhận 435 lượt, chưa đạt mục tiêu 500/500 và chưa đối soát được do Vocareum vô hiệu hóa tài khoản sau lượt tải. [Danh mục bằng chứng](../../evidence/week-3/README.md)

## Phân công và kết quả kiểm thử

| Thành viên | Công việc | Minh chứng |
|---|---|---|
| SV1 · Bùi Nguyễn Nhật Duy | Cấu hình Dashboard và ba alarm. Validate mẫu CloudFormation, kiểm thử Worker retry và DLQ. Chuẩn bị hai event TC09, đối soát Run A và ghi nhận sự cố Lab. | [Báo cáo SV1](sv1-report.md) · [Worklog SV1](../../worklogs/week-3-sv1.md) |
| SV2 · Tống Hoàng Tùng · 8 giờ thực tế | Chuẩn bị script phát tải và đối soát, phối hợp chạy Run A và B, lưu HTTP log gốc, đối chiếu bản bàn giao và tổng hợp Security Audit. | [Hướng dẫn và mã TC09](../../../tests/week-3/README.md) · [Worklog SV2](../../worklogs/week-3.md) |

| Hạng mục | Kết quả |
|---|---|
| TC04 · Worker retry | Lần nhận 1 lỗi có kiểm soát. Lần nhận 2 xác nhận đúng đơn `ord-tc04-38aa04`. Vé chuyển `SOLD`, tồn từ 1 về 0 và đối soát đạt 4/4 bất biến. [CloudWatch Logs](../../evidence/week-3/sv1/w3_02_tc04_tc05_cloudwatch_logs.png) |
| TC05 · FIFO DLQ | Worker lỗi ở ba lần nhận. SQS chuyển message của `ord-tc05-be44d9` sang FIFO DLQ. Đơn còn `PENDING`, vé còn khả dụng và tồn vẫn bằng 1. [Message DLQ](../../evidence/week-3/sv1/w3_05_sqs_dlq_message_console.png) |
| Monitoring | SV1 tạo `HighLoadTicketing-Dashboard` và ba alarm theo dõi DLQ có message, Worker Errors và Worker Throttles. Dashboard đã chụp ở phiên TC04/TC05. [Dashboard](../../evidence/week-3/sv1/w3_04_cw_dashboard_console.png) · [Ba alarm](../../evidence/week-3/sv1/w3_06_cw_alarms_console.png) |
| Automation / IaC | CloudFormation `validate-template` trả hợp lệ cho mẫu core services. Bằng chứng xác nhận bước validate. Việc triển khai stack trên tài khoản tuần 4 còn ở kế hoạch. [Mẫu CloudFormation](../../../infra/week-3/week3_cloudformation_core.yaml) · [Ảnh validate](../../evidence/week-3/sv1/w3_01_monitoring_cfn_worker_update.png) |

## TC09 và đối soát DynamoDB

Hai lượt dùng hai event thử mới. Mỗi event có 100 vé `T-001…T-100`, với năm buyer và năm khóa riêng trên mỗi vé. Số lượt tiếp nhận được tính từ HTTP `202` có mã đơn hợp lệ.

| Chỉ số | Run A | Run B |
|---|---:|---:|
| Lượt thử gửi | 500 | 500 |
| HTTP 202 có mã đơn | 112 (22,4%) | 435 (87,0%) |
| HTTP 503 | 388 | 65 |
| HTTP 429 / timeout | 0 / 0 | 0 / 0 |
| p50 / p95 / p99, giây | 9,81 / 11,34 / 11,50 | 3,90 / 4,17 / 4,23 |
| Purchase reserved concurrency | 2 | 50 |
| Stage burst / rate | 500 / 200 | 600 / 500 |

Run A khớp cả 112 mã đơn từ phản hồi `202`. Có 74 vé `SOLD` khớp 74 đơn `CONFIRMED`, 38 đơn `TICKET_TAKEN` và tồn cuối 26. Kết quả đối chiếu hai chiều `orderId` không có sai lệch. Không tìm thấy đơn từ các lượt `503`. Purchase queue về 0, DLQ còn một message từ TC05. [Ảnh đối soát Run A](../../evidence/week-3/sv2/tc09/evidence/w3_08_tc09_run_a_reconcile.png) · [JSON tóm tắt](../../evidence/week-3/sv2/tc09/reconcile-20261224-a-summary.json)

Run B có tỷ lệ tiếp nhận cao hơn khi cả reserved concurrency của Purchase và throttling của stage cùng thay đổi. Log tải chưa xác định nguyên nhân các lỗi `503` hoặc tác động riêng của từng thay đổi cấu hình. Chưa có dữ liệu ba bảng để kết luận số vé đã bán hay kiểm tra bán trùng cho Run B. [JSON Run A](../../evidence/week-3/sv2/tc09/load-20261224-a.json) · [JSON Run B](../../evidence/week-3/sv2/tc09/load-20261224-b.json)

## Security Audit và sự cố Vocareum

| Thời điểm | Điều đã xác nhận | Bằng chứng |
|---|---|---|
| Phiên sáng 24/12 | Cả ba route ở chế độ `AWS_IAM`. | [Ảnh kiểm tra bảo mật phiên sáng](../../evidence/week-3/sv1/w3_03_reconcile_security_cost.png) |
| Preflight TC09 | Chỉ `POST /purchases` mở tạm ở chế độ `NONE`. Hai route GET giữ `AWS_IAM`. Worker tạm tắt SNS email trong lượt tải. | [Preflight Run A](../../evidence/week-3/sv2/tc09/evidence/w3_07_tc09_run_a_preflight.png) · [Preflight Run B](../../evidence/week-3/sv2/tc09/evidence/w3_09_tc09_run_b_preflight.png) |
| Sau Run B | Giao diện Learner Lab báo `AWS account deactivated` lúc **08:30:27 UTC** ngày 24/12. CloudShell từ chối quyền tạo môi trường. SV1 ghi nhận `voc-cancel-cred` trong bản bàn giao. | [Ảnh CloudShell bị từ chối](../../evidence/week-3/sv2/tc09/evidence/w3_10_vocareum_guardrail_voc_cancel_cred.png) · [Ảnh tài khoản bị vô hiệu hóa](../../evidence/week-3/sv2/tc09/evidence/w3_11_learner_lab_deactivated_zero_cost.png) |

Hai ảnh cuối là bằng chứng về sự cố truy cập và lý do nhóm chưa thu được ảnh CloudWatch hoặc đối soát DynamoDB sau Run B. Ngưỡng cụ thể kích hoạt việc khóa tài khoản chưa được xác minh. Nhóm chưa kiểm chứng được việc hạ Purchase concurrency về 2, bật lại SNS hoặc trả route POST về `AWS_IAM` trên tài khoản SV1.

## Bàn giao sang tuần 4

Tài khoản Learner Lab của SV1 đã bị vô hiệu hóa, nên nhóm sẽ chuyển sang **Learner Lab của SV2** ở tuần 4 theo quyền được cấp cho nhóm. Trước khi dựng lại, nhóm xác nhận Account ID, Region và giới hạn của Lab mới. Nhóm sẽ rà các ID và tên tài nguyên đang gắn với tài khoản cũ, rồi dựng lại hạ tầng bằng script và mẫu IaC với cấu hình tải nằm trong giới hạn được xác nhận. Kết quả Run B trên tài khoản cũ vẫn được lưu riêng. Lượt kiểm thử mới sẽ dùng dữ liệu thử mới, thu cả HTTP log, CloudWatch và đối soát ba bảng.

## Khai báo AI và nhật ký thực hiện

Sinh viên 1 dùng Gemini để tạo khung script và mẫu IaC, sau đó tự triển khai, kiểm tra trên AWS, sửa lỗi cấu hình JSON của SNS và giới hạn route mở tạm cho TC09. Sinh viên 2 dùng Codex để hỗ trợ viết script kiểm thử, sau đó tự rà soát, chạy hai lượt tải theo thông số bàn giao, lưu log gốc và tổng hợp báo cáo. Các số liệu HTTP lấy từ log gốc, còn số liệu bán vé Run A lấy từ kết quả đối soát chạy trên CloudShell. [Khai báo chi tiết SV1](sv1-report.md) · [Worklog SV2](../../worklogs/week-3.md)
