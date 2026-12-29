# Hạ tầng Tuần 4 — Dựng lại trên Learner Lab mới, TC09 an toàn & Dọn dẹp tài nguyên

Bộ script trong `infra/week-4/` giải quyết trực tiếp 3 yêu cầu Tuần 4 từ GVHD (Huỳnh Xuân Phụng):
1. **Dựng lại toàn bộ hệ thống trên Learner Lab mới (của SV2 — `24110374`)** bằng 1 lệnh duy nhất, **không hardcode Account ID cũ (`764619658840`)**.
2. **Bảo vệ tuyệt đối Learner Lab mới**: khóa cứng tổng Lambda Reserved Concurrency **`<= 10`** (mặc định **`9/10`**: `Purchase=4, Worker=3, OrderQuery=1, Availability=1`) — script tự động từ chối chạy nếu tổng vượt `10` để không lặp lại sự cố `voc-cancel-cred`.
3. **Đóng lỗ hổng TC09 + Dọn dẹp & Báo cáo chi phí cuối đợt**: mở tạm duy nhất `POST /purchases`, tự động tắt/khôi phục `SNS_TOPIC_ARN` bằng cú pháp JSON chuẩn, đối soát 3 bảng DynamoDB, khóa lại `AWS_IAM`, kiểm tra `0` tài nguyên tính phí theo giờ và xuất bảng AWS Cost Explorer.

---

## Thứ tự chạy trên AWS CloudShell (Learner Lab của SV2)

### Bước 1 — Clone repo & dựng toàn bộ hạ tầng (`$0` idle)
```bash
git clone https://github.com/hoangtungcoder/atomic-ticketing.git
cd atomic-ticketing
# Chuyển sang nhánh làm việc hoặc main sau khi merge
sed -i 's/\r$//' infra/week-4/*.sh && chmod +x infra/week-4/*.sh

bash infra/week-4/week4_bootstrap_all.sh --owner 24110374 --email 24110374@student.hcmute.edu.vn --stage week4
```
- **Chụp ảnh bằng chứng #1**: Kết quả bootstrap hiển thị `Account ID` mới, `Region: us-east-1`, `VPC/VPCE`, `S3 Bucket`, `API Endpoint` (`Auth=AWS_IAM`) và tổng concurrency `9/10`.
- Kiểm tra hộp thư email vừa đăng ký và bấm **Confirm subscription** cho SNS `ticketing-confirmations`.

### Bước 2 — Mở cửa sổ TC09 an toàn (`<= 10` concurrency)
```bash
bash infra/week-4/week4_tc09_window.sh --open show-tc09-w4-a --stage week4 --burst 100 --rate 50
```
- **Lưu ý quan trọng cho bộ test Tuần 3 của SV2**:
  - `tests/week-3/tc09-load.mjs` (dòng 11) đang hardcode `labHost = "l76kmii5u3.execute-api.us-east-1.amazonaws.com"`.
  - `tests/week-3/tc09-reconcile.py` (dòng 12) đang hardcode `ACCOUNT = "764619658840"`.
  - Trên tài khoản SV2 sẽ có **`Account ID` và `ApiId` mới**, nên SV2 cần tham số hóa/cập nhật 2 giá trị này (hoặc tạo bản `tests/week-4/`) trước khi chạy! (`tests/week-3/week3_reconcile.py` không hardcode Account ID nên chạy trực tiếp được luôn.)
- **Khuyến nghị tốc độ phát tải an toàn**: Với `Purchase=4` (`9/10` tổng), không vượt ngưỡng Vocareum và vẫn đảm bảo đối soát 100% 3 bảng (`Orders/Tickets/Events`) + chụp **CloudWatch Dashboard** ngay sau khi queue xả về `0`.

### Bước 3 — Đối soát 3 bảng, chụp CloudWatch & khóa ngay về `AWS_IAM`
```bash
bash infra/week-4/week4_tc09_window.sh --close show-tc09-w4-a --stage week4
```
- Chạy thêm `tests/week-3/tc09-reconcile.py --event-id show-tc09-w4-a --load-log <file-json> --out <reconcile-json>` để đối chiếu hai chiều theo `orderId`.
- Mở AWS Console → **CloudWatch → Dashboards → `HighLoadTicketing-Dashboard`** chụp ảnh spike sau bài tải TC09 (hiển thị rõ Account ID mới, Region `us-east-1`, thời gian UTC).

### Bước 4 — Kiểm toán bảo mật, chi phí & Dọn dẹp tài nguyên cuối đợt
- **Kiểm toán chỉ đọc** (chạy bất cứ lúc nào sau mỗi phiên):
  ```bash
  bash infra/week-4/week4_cleanup_and_cost.sh --audit
  ```
- **Dọn sạch toàn bộ tài nguyên** *(chỉ chạy sau khi đã quay xong Video Demo <= 10 phút và chụp đủ ảnh)*:
  ```bash
  bash infra/week-4/week4_cleanup_and_cost.sh --teardown --confirm-teardown
  ```
- **Chụp ảnh bằng chứng cuối**: `EC2=0 | NAT_GW=0 | REDIS=0 | RDS=0 | EIP=0`, tất cả tài nguyên đã dọn sạch và bảng **AWS Cost Explorer** cuối đợt. Nhớ bấm **End Lab** (không bấm Reset).
