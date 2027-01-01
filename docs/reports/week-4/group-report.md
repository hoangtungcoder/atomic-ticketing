# Báo cáo tổng kết tuần 4 & toàn dự án · High-load event ticketing system

**Nhóm Capstone**: Bùi Nguyễn Nhật Duy (`24110178`, SV1) và Tống Hoàng Tùng (`24110374`, SV2)  
**Môn học**: Điện toán đám mây (`CLCO332779_26_1_01`) · **GVHD**: Huỳnh Xuân Phụng  
**Môi trường AWS**:
- Tuần 1–3: AWS Academy Learner Lab SV1 (`764619658840`, `us-east-1`)
- Tuần 4: AWS Academy Learner Lab SV2 (`504699785828`, `us-east-1`, stage `week4`, dựng lại theo chấp thuận của GVHD sau sự cố Vocareum cuối Tuần 3)

---

## 1. Tổng quan kiến trúc và tiến độ 4 tuần

Hệ thống giải quyết bài toán **chống bán trùng vé (zero overselling)** khi nhiều người dùng cùng đặt mua trong thời gian ngắn bằng kiến trúc **Serverless + Event-Driven** tối ưu chi phí `$0 idle`:

- **Luồng ghi bất đồng bộ (chống overselling)**: `Client -> API Gateway (HTTP API, AWS_IAM) -> Purchase Lambda -> SQS FIFO (MessageGroupId = eventId#ticketId, ContentBasedDeduplication) -> Ticket Worker Lambda -> DynamoDB TransactWriteItems (3 bảng Events / Tickets / Orders) -> SNS Email`.
- **Luồng đọc tồn kho**: `Client -> API Gateway -> Availability Lambda (VPC Private Subnet) -> ElastiCache Redis (khi bật) / fallback DynamoDB qua VPC Gateway Endpoint ($0/giờ)`.
- **Tài liệu thiết kế**: [Sơ đồ kiến trúc logic](../../architecture/logical.svg) · [Sơ đồ mạng VPC](../../architecture/network.svg) · [Đặc tả luồng mua](../../architecture/purchase-flow.md) · [Thiết kế mạng VPC](../../architecture/vpc_network_design.md) · [Kế hoạch kiểm thử](../../architecture/test-plan.md).

| Tuần | Trọng tâm | Trạng thái | Hồ sơ chi tiết |
| :---: | :--- | :---: | :--- |
| **1** | Thiết kế kiến trúc, dựng VPC (2 Public + 2 Private Subnet, DynamoDB Gateway Endpoint, không NAT Gateway) và S3 bảo mật | Đã duyệt | [Báo cáo tuần 1](../week-1/group-report.md) |
| **2** | Dựng 3 bảng DynamoDB, SQS FIFO + DLQ, SNS, 4 Lambda, API Gateway, ElastiCache Redis tạm; kiểm thử TC01–TC03, TC06–TC08, TC10 | Đã duyệt | [Báo cáo tuần 2](../week-2/group-report.md) |
| **3** | CloudWatch Dashboard + 3 Alarms, CloudFormation `validate-template`, kiểm thử TC04 (retry), TC05 (DLQ) và TC09 (Run A `112/500`, Run B `435/500` trước sự cố Vocareum) | Đã duyệt | [Báo cáo tuần 3](../week-3/group-report.md) |
| **4** | Tái dựng hạ tầng tự động trên Learner Lab SV2 (`504699785828`, `9/10` concurrency), đóng số liệu đối soát TC09 (`500/500` có điều tiết + ca 3 người tranh 1 vé), tối ưu chi phí, dọn dẹp và quay Video Demo (`<= 10 phút`) | Đang hoàn tất | Tài liệu này |

---

## 2. Tái dựng hạ tầng Tuần 4 trên Learner Lab SV2 (`504699785828`)

Để khắc phục hoàn toàn rủi ro khóa tài khoản Vocareum (`voc-cancel-cred`) đã gặp ở Tuần 3 khi nâng concurrency lên 50, SV1 xây dựng bộ script tái dựng tự động tại [`infra/week-4/`](../../../infra/week-4/README.md):

- [`week4_bootstrap_all.sh`](../../../infra/week-4/week4_bootstrap_all.sh): tự nhận diện `Account ID` động (không hardcode tài khoản cũ), dùng duy nhất `LabRole`, **khóa cứng tổng Lambda Reserved Concurrency `<= 10`** (mặc định **`9/10`**: `Purchase=4, Worker=3, OrderQuery=1, Availability=1`), mặc định khóa cả 3 route API Gateway về `AWS_IAM`, và không tạo tài nguyên tính phí theo giờ.
- [`week4_tc09_window.sh`](../../../infra/week-4/week4_tc09_window.sh): hỗ trợ mở/đóng cửa sổ kiểm thử TC09 (tạm tắt/khôi phục `SNS_TOPIC_ARN` bằng JSON chuẩn, khóa ngay API về `AWS_IAM` và chạy đối soát 3 bảng).
- [`week4_cleanup_and_cost.sh`](../../../infra/week-4/week4_cleanup_and_cost.sh): kiểm toán tài nguyên tính giờ, xuất bảng AWS Cost Explorer (`--audit`) và dọn sạch hạ tầng theo thứ tự phụ thuộc ngược (`--teardown --confirm-teardown`).

Ngày `30/12/2026`, SV2 đã chạy `week4_bootstrap_all.sh` thành công trên Account **`504699785828`** (`us-east-1`, stage `week4`), xác minh mức đặt trước `9/10` và chạy trọn vẹn các ca kiểm thử mà không gặp lỗi hạ tầng hay cảnh báo Vocareum ([Ảnh LabRole & bootstrap](../../evidence/week-4/sv2/README.md)).

---

## 3. Tổng hợp kết quả kiểm thử toàn hệ thống (TC01–TC10)

### 3.1. Các ca chức năng, độ bền và bộ nhớ đệm (Tuần 2 & Tuần 3)

| Mã kiểm thử | Mục tiêu kiểm chứng | Kết quả | Minh chứng |
| :--- | :--- | :---: | :--- |
| **TC01** | Luồng mua chuẩn (`POST /purchases` -> `202` -> Worker -> `CONFIRMED`, trừ tồn kho) | Đạt | [Báo cáo tuần 2](../week-2/group-report.md) |
| **TC02** | Idempotency lặp lại cùng key + cùng payload -> trả lại đúng `orderId` cũ, không tạo đơn trùng | Đạt | [Báo cáo Postman tuần 2](../week-2/sv2-postman-report.md) |
| **TC03** | Idempotency cùng key nhưng đổi `ticketId` -> trả `409 Conflict` | Đạt | [Báo cáo Postman tuần 2](../week-2/sv2-postman-report.md) |
| **TC04** | Worker lỗi tạm thời lần nhận 1 -> SQS FIFO tự retry lần 2 -> `CONFIRMED`, không trừ tồn kho 2 lần | Đạt | [CloudWatch Logs TC04/TC05](../../evidence/week-3/sv1/w3_02_tc04_tc05_cloudwatch_logs.png) |
| **TC05** | Worker lỗi 3 lần liên tiếp -> SQS đẩy message sang `ticketing-purchase-dlq.fifo`, tồn kho giữ nguyên | Đạt | [SQS DLQ Console](../../evidence/week-3/sv1/w3_05_sqs_dlq_message_console.png) |
| **TC06** | Mua vé không tồn tại / đã bán -> từ chối hợp lệ (`TICKET_TAKEN`), không làm âm tồn kho | Đạt | [Báo cáo tuần 2](../week-2/group-report.md) |
| **TC07** | Đọc tồn kho qua ElastiCache Redis (`cache.t3.micro`) và tự động fallback về DynamoDB Gateway Endpoint sau khi xóa Redis | Đạt | [Ảnh Redis & fallback](../../evidence/week-2/sv1/w2_08_tc07_redis_deleted_fallback.png) |
| **TC08** | Gửi email xác nhận qua SNS sau khi giao dịch thành công (`notificationStatus = SENT`) | Đạt | [Ảnh email SNS](../../evidence/week-2/sv1/w2_06_tc08_sns_email_received.png) |
| **Monitoring & IaC** | `HighLoadTicketing-Dashboard`, 3 CloudWatch Alarms (`DLQ-NotEmpty`, `Worker-Errors`, `Worker-Throttles`), CloudFormation `validate-template` hợp lệ | Đạt | [Dashboard](../../evidence/week-3/sv1/w3_04_cw_dashboard_console.png) · [Alarms](../../evidence/week-3/sv1/w3_06_cw_alarms_console.png) |

### 3.2. Kiểm thử chống bán trùng và chịu tải Tuần 4 trên Account `504699785828`

Toàn bộ log gốc JSON và ảnh chụp màn hình được lưu tại [`docs/evidence/week-4/sv2/`](../../evidence/week-4/sv2/README.md) và biên bản chi tiết tại [`sv2-test-results.md`](sv2-test-results.md):

| Ca kiểm thử | Cấu hình & môi trường | Kết quả tiếp nhận HTTP | Kết quả đối soát 3 bảng DynamoDB | Đánh giá |
| :--- | :--- | :--- | :--- | :---: |
| **3 người tranh 1 vé (Tuần 4)** | Event `show-w4-race-ee6afd0a7314` (`1` vé `T-001`), 3 yêu cầu cách nhau **`0,38 ms`** (`09:47:56 UTC`), `AWS_IAM`, `9/10` | **3/3** HTTP `202` (3 mã đơn riêng vào SQS FIFO) | **`1 CONFIRMED`**, **`2 TICKET_TAKEN`**, **`1` vé `SOLD`**, tồn cuối **`0`**, **`0` bán trùng** | **Đạt** |
| **TC09 có điều tiết (Tuần 4)** | Event `show-tc09-w4-paced-20261230-095450-0892a3` (`100` vé, `500` yêu cầu, `5` buyer/vé), tốc độ `1 req/s`, tối đa `2` in-flight, ký `AWS_IAM`, `9/10` | Lượt đầu: `496` gọi (`495`× `202`, `1`× `403`, `0` `429`/`5xx`; `p50/p95/p99 = 70,19 / 96,84 / 852,05 ms`). Chạy tiếp `5` gọi (retry `403` + `4` yêu cầu còn lại) -> `5`× `202`. **Tổng `501` gọi -> `500/500` mã đơn riêng** | Đối soát cuối `10:15:00 UTC`: **`100 CONFIRMED`**, **`400 TICKET_TAKEN`**, **`100` vé `SOLD`**, tồn cuối **`0`**, **`0` bán trùng**, SQS FIFO & DLQ đều trống (`0`) | **Đạt (500/500)** |
| **TC09 đồng thời — Tuần 3 Run A** *(giữ đối chiếu)* | Account `764619658840`, `500` yêu cầu đồng thời, Purchase `2`, `Burst=500/Rate=200` | **`112/500`** HTTP `202`, `388`× `503` (`p50=9,81s`) | Khớp **`112/112`** đơn: **`74 CONFIRMED`**, **`38 TICKET_TAKEN`**, còn `26` vé, **`0` bán trùng** | Đối soát sạch `112/112` |
| **TC09 đồng thời — Tuần 4 (2 lượt)** | Account `504699785828`, `500` yêu cầu đồng thời, `9/10` concurrency (Purchase `4`) | Mỗi lượt: **`4/500`** HTTP `202`, `134/150`× `429`, `362/346`× `5xx` (`274` lần throttle Purchase Lambda, `0` lỗi thực thi) | Mỗi lượt khớp **`4/4`** đơn, `4` vé `SOLD`, còn `96` vé, **`0` bán trùng** | Ghi nhận giới hạn burst của Lab |

**Nhận xét kỹ thuật về hai chế độ TC09:**
- **Tính đúng đắn nguyên tử (Zero Overselling)**: Ở cả ca tranh vé sát nhau `0,38 ms`, ca Tuần 3 Run A (`112/112`), 2 lượt đồng thời Tuần 4 (`4/4`) và ca TC09 có điều tiết (`500/500`), **không có bất kỳ vé nào bị bán trùng hoặc lệch tồn kho**; SQS FIFO xếp hàng theo `MessageGroupId = eventId#ticketId` kết hợp `TransactWriteItems` của DynamoDB bảo toàn toàn vẹn 4/4 bất biến.
- **Giới hạn tiếp nhận tức thời trong Learner Lab**: Khi 500 yêu cầu dồn vào cùng 1 thời điểm dưới trần `9/10` concurrent Lambda của môi trường Lab, lớp API Gateway và Lambda chủ động throttle (`429` / `5xx`) để tự bảo vệ tài khoản thay vì gây lỗi dữ liệu. Khi điều tiết lưu lượng phù hợp năng lực hàng đợi (`1 req/s` ở ca có điều tiết), toàn bộ **500/500 yêu cầu** được tiếp nhận và đối soát sạch hoàn toàn.

---

## 4. Tối ưu chi phí, bảo mật và dọn dẹp tài nguyên

Chi tiết chiến lược tiết kiệm chi phí `$0 idle`, bảng Cost Explorer và quy trình dọn dẹp được trình bày tại [`cost-optimization-and-cleanup.md`](cost-optimization-and-cleanup.md):

- **Không dùng tài nguyên tính phí 24/7**: Thay NAT Gateway (`~$32.40/tháng`) bằng **DynamoDB VPC Gateway Endpoint (`$0`)**; dùng **DynamoDB On-Demand (`PAY_PER_REQUEST`)**; chạy ElastiCache Redis tạm cho TC07 rồi xóa ngay (nhờ fallback về DynamoDB); đặt `Ticket Worker` ngoài VPC để tránh phí Interface Endpoints.
- **Chi phí thực tế Tuần 1–3 (`764619658840`)**: Tổng lũy kế từ AWS Cost Explorer chỉ **`~$0.0492`** (ElastiCache test tạm `$0.0480`, CloudWatch `$0.00096`, DynamoDB `$0.000147`, API Gateway `$0.000062`, S3 `$0.000057`; giao diện Learner Lab hiển thị `Used $0 of $50`).
- **Chi phí & dọn dẹp Tuần 4 (`504699785828`)**: `[CHỜ SV2 — cập nhật tổng USD Cost Explorer và ảnh xác nhận EC2=0 / NAT_GW=0 / REDIS=0 / RDS=0 / EIP=0 sau khi chạy week4_cleanup_and_cost.sh --teardown --confirm-teardown]`.
- **Bảo mật**: Toàn bộ 3 route API Gateway khóa `AWS_IAM` khi không mở cửa sổ test (lần kiểm tra cuối trên `504699785828` xác nhận 3/3 route ở `AWS_IAM`, SNS đã khôi phục, 2 queue trống); S3 bật `Block All Public Access = ON` và mã hóa `SSE-S3`; dùng duy nhất `LabRole` và không commit thông tin nhạy cảm lên Git.

---

## 5. Video Demo (`<= 10 phút`)

- **Kịch bản & quy tắc an toàn khi quay**: [`docs/demo/week-4-demo-script.md`](../../demo/week-4-demo-script.md) (mục tiêu `8p30–9p00`, chia 2 phần: SV1 trình bày kiến trúc, IaC, Monitoring, TC04/TC05 & chi phí; SV2 trình diễn thực tế trên Account `504699785828`).
- **Link Video Demo**: `[CHỜ LINK VIDEO DEMO — YouTube Unlisted hoặc Google Drive công khai, thời lượng <= 10 phút]`.

---

## 6. Phân công, nhật ký thực hiện và khai báo AI

| Thành viên | Thời lượng Tuần 4 | Công việc chính | Minh chứng |
| :--- | :---: | :--- | :--- |
| **SV1 · Bùi Nguyễn Nhật Duy (`24110178`)** | **8.5 giờ thực tế** | Xây dựng bộ script tái dựng & dọn dẹp `infra/week-4/` (`<= 10` concurrency), báo cáo tối ưu chi phí, kịch bản demo, rà soát kết quả kiểm thử nhánh SV2, quay Phần 1 Video Demo và tổng hợp báo cáo tổng kết. | [Worklog SV1](../../worklogs/week-4-sv1.md) · [Chi phí & dọn dẹp](cost-optimization-and-cleanup.md) · [Kịch bản Demo](../../demo/week-4-demo-script.md) |
| **SV2 · Tống Hoàng Tùng (`24110374`)** | `[CHỜ SV2 — đã ghi nhận 3 giờ ngày 30/12, đang bổ sung phần Demo & dọn dẹp để đạt >= 8 giờ]` | Dựng lại hạ tầng trên Account `504699785828`, thực hiện ca 3 người tranh 1 vé, TC09 có điều tiết (`500/500`), TC09 đồng thời (2 lượt), lưu log JSON & 17 ảnh minh chứng, quay Phần 2 Video Demo và dọn dẹp tài nguyên cuối đợt. | [Worklog SV2](../../worklogs/week-4-sv2.md) · [Kết quả kiểm thử SV2](sv2-test-results.md) · [Danh mục ảnh & log SV2](../../evidence/week-4/sv2/README.md) |

### Khai báo sử dụng AI

Sinh viên 1 dùng Gemini để cung cấp script dựng lại bộ khung hạ tầng dựa trên cấu hình và thông số như đã triển khai trên lab sinh viên 1 trước đó; sau đó tự kiểm tra cú pháp, rà soát các hàm Lambda và script tuần trước, đối chiếu toàn bộ log và ảnh minh chứng trên nhánh của Sinh viên 2, tự quay Phần 1 video demo và hoàn thiện báo cáo tổng kết. Sinh viên 2 dùng Codex để hỗ trợ chuẩn bị script kiểm thử trên CloudShell và đối chiếu log; sau đó trực tiếp mở Learner Lab `504699785828`, dựng lại hệ thống, chạy các phiên kiểm thử tải, chụp ảnh minh chứng theo từng mốc, `[CHỜ SV2: quay Phần 2 video demo, dọn dẹp tài nguyên và xuất Cost Explorer]`. Mọi số liệu trong báo cáo đều trích trực tiếp từ file JSON gốc và ảnh chụp màn hình trên AWS.
