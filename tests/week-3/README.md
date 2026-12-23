# TC09 · 500 yêu cầu mua trên Learner Lab

Bản chuẩn bị ngày 23/12/2026 dựa trên [báo cáo tuần 2](../../docs/reports/week-2/group-report.md), [đặc tả ba bảng](../../docs/architecture/purchase-flow.md) và [tiêu chí TC09](../../docs/architecture/test-plan.md). Dùng Node.js 20 trở lên để phát tải. Dùng Python 3 và boto3 trên CloudShell có quyền đọc ba bảng để đối soát. Kết quả AWS của TC09 sẽ được ghi sau phiên chạy thực tế.

## Bàn giao trước giờ chạy

1. SV1 xác nhận Learner Lab `764619658840` tại `us-east-1`, URL API đã bàn giao và một event riêng `show-tc09-<suffix>` có đủ `T-001…T-100`. Dùng event mới cho mỗi lượt. Script seed tuần 2 có thể ghi đè event trùng ID, vì vậy xác nhận ID mới trước khi seed.
2. Ghi lại cấu hình throttle rate/burst ở stage và route, reserved concurrency của Purchase và Worker, trạng thái trigger FIFO và CloudWatch Dashboard/Alarms. Tuần 2 ghi nhận stage rate 5/burst 5 và Purchase reserved concurrency 2. Chốt tham số buổi chạy theo giới hạn của Lab. API Gateway có thể trả `429` khi chạm throttling. [HTTP API throttling](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-throttling.html)
3. Tách thông báo thử khỏi hộp thư demo trước khi chạy tải vì mỗi đơn `CONFIRMED` có thể kích hoạt SNS. Ghi số message của purchase queue và DLQ trước lượt chạy, nhất là nếu DLQ đã có message của TC05. Chỉ mở quyền gọi route cần thiết trong khung giờ hai bên thống nhất, rồi khôi phục `AWS_IAM`.

## Tạo kế hoạch trên máy SV2

Thay URL stage, event ID và run ID bằng thông số SV1 xác nhận. Lệnh dưới đây chỉ ghi kế hoạch, không gọi API.

```text
node tests/week-3/tc09-load.mjs --base-url https://l76kmii5u3.execute-api.us-east-1.amazonaws.com/week2 --event-id show-tc09-20261224-a --run-id 20261224-a --out work/tc09/plan-20261224-a.json
```

Kế hoạch có 500 request, 5 buyer và 5 idempotency key riêng cho mỗi vé. Script giới hạn đích ở API Learner Lab đã bàn giao và chỉ gửi một `POST /purchases` cho mỗi buyer, không retry. Số request đồng thời ở đây là số client trong đợt phát, còn số được AWS tiếp nhận phải lấy từ log và CloudWatch.

## Kiểm tra dữ liệu trên CloudShell

Chạy trước khi mở lượt tải. `freshFixture: true` xác nhận event đang mở, có đúng 100 vé khả dụng và chưa có order.

```bash
python3 tests/week-3/tc09-reconcile.py --event-id show-tc09-20261224-a --preflight --out work/tc09/preflight-20261224-a.json
```

## Chạy đúng một đợt và đối soát

Sau khi hai bên xác nhận preflight và giờ chạy, dùng lệnh trên máy SV2 với một đường dẫn kết quả mới.

```text
node tests/week-3/tc09-load.mjs --base-url https://l76kmii5u3.execute-api.us-east-1.amazonaws.com/week2 --event-id show-tc09-20261224-a --run-id 20261224-a --out work/tc09/load-20261224-a.json --execute
```

File JSON ghi thời điểm UTC, độ trải lúc phát và gán socket, mã HTTP từng request, `orderId`, mã request API nếu có, timeout và latency p50/p95/p99. Exit code 2 báo có request chưa nhận được `202` hoàn chỉnh với mã đơn. Giữ nguyên file kết quả khi có `429`, `5xx` hoặc timeout. Mỗi lần thử lại dùng event, run ID và tên file mới.

Chuyển file kết quả sang CloudShell và đợi queue xử lý xong. Lưu ảnh CloudWatch trong khoảng từ lúc gửi đến lúc xử lý xong, cùng số message hiển thị, đang xử lý và DLQ. Sau đó đọc Events, Tickets và Orders.

```bash
python3 tests/week-3/tc09-reconcile.py --event-id show-tc09-20261224-a --load-log work/tc09/load-20261224-a.json --out work/tc09/reconcile-20261224-a.json
```

Đối soát kiểm tra hai chiều `Tickets.orderId` và `Orders.orderId`, vé trùng trong các đơn `CONFIRMED`, `SOLD = CONFIRMED`, `initial = remaining + SOLD` và tồn không âm. Nó cũng liệt kê đơn chưa kết thúc và đơn có trong DynamoDB dù client không nhận `202`. Các lần đọc xuyên ba bảng chỉ có ý nghĩa kết luận khi không còn luồng ghi cho event. [DynamoDB Scan và tính nhất quán](https://docs.aws.amazon.com/amazondynamodb/latest/APIReference/API_Scan.html)

Đánh dấu TC09 đầy đủ khi 500 request đều được chấp nhận và khớp 500 order đã kết thúc, có đúng 100 `CONFIRMED`, 400 `TICKET_TAKEN` và tồn bằng 0. Nếu tải chỉ được nhận một phần, ghi riêng kết quả kiểm tra bất biến của phần đã xử lý và tổng số request thực tế được nhận. Lưu file JSON đã kiểm tra và ảnh vào [hồ sơ bằng chứng tuần 3](../../docs/evidence/week-3/README.md) cùng commit nguồn và cấu hình tại thời điểm chạy.
