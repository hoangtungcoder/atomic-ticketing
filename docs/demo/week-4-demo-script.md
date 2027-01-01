# Kịch bản & Storyboard Video Demo (`<= 10 phút`) — High-Load Event Ticketing System

Khi quay Phần 2, dùng quy trình mới giữ ba route `AWS_IAM` và chạy TC09 có điều tiết. [Hướng dẫn demo live của SV2](week-4-sv2-recording-guide.md)

- **Yêu cầu đề tài**: Video demo dài **tối đa 10 phút** (`General requirements: a demo video of at most 10 minutes`).
- **Mục tiêu thời lượng quay**: **`8 phút 30 giây – 9 phút 00 giây`** (chừa dư ít nhất 1 phút an toàn, không chạm trần 10 phút).
- **Nhóm thực hiện**: Bùi Nguyễn Nhật Duy (`24110178`, SV1) & Tống Hoàng Tùng (`24110374`, SV2).
- **Chất lượng quay đề xuất**: `1080p`, `30fps`, zoom chữ terminal/console đủ lớn (`110%–125%`) để thấy rõ **Account ID**, **Region (`us-east-1`)** và **timestamp UTC**.

---

## 1. Nguyên tắc an toàn bắt buộc (chống khóa tài khoản Learner Lab `voc-cancel-cred`)

> [!IMPORTANT]
> Rút kinh nghiệm trực tiếp từ sự cố Tuần 3 (tài khoản SV1 bị Vocareum deactivate sau Run B khi nâng `Purchase = 50`), nhóm áp dụng cứng **5 quy tắc an toàn** trong suốt phiên chạy & quay Demo Tuần 4 trên tài khoản SV2:
> 1. **Tuyệt đối giữ tổng Lambda Reserved Concurrency `<= 9/10`** (`Purchase=4, Worker=3, OrderQuery=1, Availability=1`), **KHÔNG BAO GIỜ** nâng quá `10`.
> 2. **Chỉ chạy TC09 ĐÚNG 1 LẦN DUY NHẤT và bấm quay màn hình ngay trong lượt chạy thật đó** — không chạy lặp nhiều đợt 500 request liên tiếp trong cùng phiên chỉ để quay lại video.
> 3. **Giữ API Gateway throttling ở mức vừa phải (`Burst=100, Rate=50`)**, chỉ mở duy nhất route `POST /purchases` trong đúng `2–3 phút` chạy tải rồi chạy `week4_tc09_window.sh --close` khóa ngay về **`AWS_IAM` (`5/5`)**.
> 4. **Không cần chạy lại TC04/TC05 nặng hay treo Redis lâu**: phần TC04/TC05 có thể thuyết minh trực tiếp trên CloudWatch Logs & ảnh SQS FIFO DLQ đã xác minh ở Tuần 3; không khởi chạy EC2/NAT Gateway/RDS (`$0` tài nguyên tính giờ).
> 5. **Quay các phần đọc/kiến trúc (`Cảnh 1, 2`) tách riêng hoặc trước khi chạy tải**, lưu file quay ngay trên máy local trước khi chuyển cảnh tiếp theo để dù có sự cố mạng vẫn không mất cảnh quay.

---

## 2. Checklist chuẩn bị trước khi bấm quay (5 phút)

- [ ] Mở sẵn 5 tab trình duyệt theo thứ tự:
  1. GitHub repo `atomic-ticketing` (mở sẵn sơ đồ `docs/architecture/logical.svg` & `network.svg`).
  2. AWS CloudShell trên Learner Lab mới (`us-east-1`), đã chạy sẵn `week4_bootstrap_all.sh` và có 1 event thử còn sạch.
  3. AWS Console → **DynamoDB** (3 bảng `ticketing-events`, `ticketing-tickets`, `ticketing-orders`).
  4. AWS Console → **CloudWatch Dashboard (`HighLoadTicketing-Dashboard`)** & **Alarms**.
  5. AWS Console → **SQS** (`ticketing-purchase.fifo` & `ticketing-purchase-dlq.fifo`).
- [ ] Mở sẵn Postman Desktop (hoặc terminal chạy `tc09-load.mjs`) trên máy SV2.
- [ ] Bấm đồng hồ bấm giờ trên điện thoại để canh đúng từng mốc phút bên dưới.

---

## 3. Bảng phân cảnh chi tiết (`00:00 → 08:45`)

| Phân đoạn | Thời lượng | Phụ trách | Màn hình hiển thị | Nội dung thuyết minh & Thao tác chính |
| :--- | :---: | :---: | :--- | :--- |
| **Cảnh 1 — Giới thiệu & Kiến trúc** | `00:00 – 01:30` *(1p30)* | **SV1 (Duy)** | Sơ đồ [`logical.svg`](../architecture/logical.svg) & [`network.svg`](../architecture/network.svg) | • Giới thiệu tên đề tài, 2 thành viên và bài toán cốt lõi: **chống overselling (bán lố vé)** khi hàng trăm người mua cùng lúc.<br>• Chỉ nhanh luồng 6 dịch vụ: `API Gateway -> Purchase Lambda -> SQS FIFO -> Ticket Worker -> DynamoDB TransactWriteItems -> SNS`, và nhánh đọc `Availability Lambda (Private Subnet) -> ElastiCache / DynamoDB Gateway Endpoint ($0)`.<br>• Nêu điểm nhấn thiết kế cho Learner Lab: dùng `LabRole`, khóa tổng Reserved Concurrency **`9/10 <= 10`**, không dùng NAT Gateway. |
| **Cảnh 2 — Hạ tầng IaC, Monitoring & TC04/TC05** | `01:30 – 03:30` *(2p00)* | **SV1 (Duy)** | CloudShell + CloudWatch Console + SQS DLQ Console | • Giới thiệu bộ script tái dựng tự động `infra/week-4/week4_bootstrap_all.sh` (đọc động Account ID, không hardcode) và mẫu CloudFormation `week3_cloudformation_core.yaml`.<br>• Mở **CloudWatch Dashboard (`HighLoadTicketing-Dashboard`)** và **3 Alarms** (`DLQ-NotEmpty`, `Worker-Errors`, `Worker-Throttles`).<br>• Trình bày ngắn kết quả kiểm thử lỗi có kiểm soát: **TC04** (lỗi tạm thời lần 1 → SQS tự retry lần 2 `CONFIRMED`, không trừ tồn kho 2 lần) và **TC05** (lỗi 3 lần → đẩy sang `ticketing-purchase-dlq.fifo`, tồn kho giữ nguyên — chỉ trực tiếp message trong SQS DLQ Console / ảnh `w3_02`, `w3_05`). |
| **Cảnh 3 — Demo Live API & Idempotency** | `03:30 – 05:00` *(1p30)* | **SV2 (Tùng)** | Postman / Terminal + DynamoDB Console | • Gọi `GET /events/{eventId}/availability` kiểm tra tồn kho ban đầu.<br>• Gọi `POST /purchases` kèm `Idempotency-Key` → nhận `202 Accepted` + `orderId`.<br>• Gọi lại **cùng `Idempotency-Key` và cùng payload** (TC02) → trả lại đúng `orderId` cũ, không tạo đơn mới.<br>• Gọi **cùng `Idempotency-Key` nhưng đổi `ticketId`** (TC03) → trả `409 Conflict`.<br>• Gọi `GET /purchases/{orderId}` → trạng thái `CONFIRMED` và `notificationStatus = SENT` (nhắc ảnh email SNS thực nhận ở TC08). |
| **Cảnh 4 — Demo Tải TC09 (1 lượt duy nhất, `9/10` an toàn) & Đối soát 3 bảng** | `05:00 – 07:15` *(2p15)* | **SV2 (Tùng)** + **SV1 (Duy)** | Terminal `tc09-load.mjs` → CloudShell `reconcile` → CloudWatch Dashboard | • Mở cửa sổ TC09 bằng `week4_tc09_window.sh --open` (xác nhận tổng concurrency **`9/10 <= 10`**, chỉ mở duy nhất `POST /purchases`, `Burst=100/Rate=50`, tạm tắt SNS email).<br>• SV2 chạy **đúng 1 lượt duy nhất** phát tải **500 requests cho 100 vé** (`5 buyer / vé`, mỗi request 1 `Idempotency-Key` riêng) → ghi hình ngay trong lượt chạy thật để lấy cả bằng chứng lẫn video, hiển thị thống kê HTTP `202` / `503` / `429` và độ trễ `p50/p95/p99`.<br>• Chạy ngay `week4_tc09_window.sh --close` (khóa ngay `POST /purchases` về `AWS_IAM` + chạy đối soát 3 bảng) và `tc09-reconcile.py` → chứng minh **4/4 bất biến PASS (`mismatches = 0`, `SOLD == CONFIRMED`, `initial == remaining + SOLD`, 0 bán lố, 0 đơn ma)**.<br>• Chuyển qua **CloudWatch Dashboard** bấm Refresh thấy ngay spike Invocations, Duration và DynamoDB WCU của lượt tải vừa chạy. |
| **Cảnh 5 — Bảo mật, Tối ưu Chi phí, Dọn dẹp & Kết luận** | `07:15 – 08:45` *(1p30)* | **SV1 (Duy)** | CloudShell `week4_cleanup_and_cost.sh --audit` + Bảng chi phí | • Xác nhận cả 3 route API Gateway đã khóa lại **`AWS_IAM`**, S3 `Block All Public Access = ON`.<br>• Chạy `week4_cleanup_and_cost.sh --audit`: hiển thị **`EC2=0 | NAT_GW=0 | REDIS=0 | RDS=0 | EIP=0`** và bảng **AWS Cost Explorer** (Tuần 1–3 chỉ `~$0.049`, Tuần 4 trên Lab mới gần `$0`).<br>• Nêu nhanh bài học thực tế về guardrail 10 concurrent Lambda của Learner Lab ở Tuần 3 và cách khắc phục bằng khóa trần `<= 10` ở Tuần 4.<br>• Cảm ơn thầy và kết thúc video trước mốc `09:00`. |

---

## 4. Lưu ý hậu kỳ & Nộp link Video Demo
- Có thể quay 2 phần riêng (SV1 quay Cảnh 1, 2, 5; SV2 quay Cảnh 3, 4) rồi ghép gọn bằng CapCut/Clipchamp (tăng tốc nhẹ `1.5x` các đoạn chờ lệnh AWS nếu cần để giữ tổng độ dài dưới `9 phút`).
- Xuất file `.mp4`, tải lên **YouTube (Unlisted / Không công khai)** hoặc **Google Drive (Ai có đường liên kết đều xem được)** — **tuyệt đối không commit file `.mp4` vào GitHub và không đính kèm lên `projects-fit.hcmute.edu.vn`**.
- Gắn link Video Demo vào `README.md`, `docs/reports/week-4/group-report.md` và phần body báo cáo Tuần 4.
