# Worklog Tuần 4 (Phần SV1) — Bùi Nguyễn Nhật Duy (`24110178`)

**Hạn nộp BC Tuần 4**: `15:00` Thứ Sáu `01/01/2027` (giờ Việt Nam)  
**Mục tiêu Tuần 4**: Dựng lại hạ tầng trên Learner Lab của SV2 (`<= 10` concurrency), đóng số liệu đối soát TC09, tối ưu chi phí & dọn dẹp tài nguyên, hoàn thiện Báo cáo tổng kết và Video Demo (`<= 10 phút`).

| Ngày / Buổi | Thời lượng | Công việc đã thực hiện | Commit / Bằng chứng |
| :--- | :---: | :--- | :--- |
| `29/12/2026` (Tối — Phiên 1) | 2.5 giờ | Kiểm tra phản hồi `Đã duyệt` Tuần 3 của GVHD (thầy Huỳnh Xuân Phụng) và xác nhận email thầy đồng ý dùng tài khoản Learner Lab khác cho Tuần 4. Xây dựng bộ script tái dựng hạ tầng động (không hardcode Account ID cũ, khóa cứng tổng Lambda concurrency `<= 10`): `week4_bootstrap_all.sh`, `week4_tc09_window.sh`, `week4_cleanup_and_cost.sh` và `infra/week-4/README.md`; kiểm tra cú pháp `bash -n`, rà soát chéo 4 Lambda & phát hiện 2 chỗ hardcode cũ trong `tests/week-3/`; soạn & gửi email phối hợp kế hoạch Tuần 4 cho Tùng (`24110374`). | Commit #1 (`29/12`, `9f61471`, nhánh `week4/sv1-iac-cost-cleanup`): [`infra/week-4/`](../../infra/week-4/README.md). |
| `30/12/2026` (Sáng — Phiên 2) | 2.0 giờ | Biên soạn báo cáo tối ưu chi phí & quy trình dọn dẹp tài nguyên (`cost-optimization-and-cleanup.md`), kịch bản & storyboard Video Demo `<= 10 phút` kèm 5 quy tắc an toàn chống khóa Learner Lab (`week-4-demo-script.md`). | Commit #2 (`30/12`, nhánh `week4/sv1-iac-cost-cleanup`): [`cost-optimization-and-cleanup.md`](../reports/week-4/cost-optimization-and-cleanup.md), [`week-4-demo-script.md`](../demo/week-4-demo-script.md). |
| `30/12/2026` (Chiều/Tối, dự kiến) | 2.0 giờ | Phối hợp cùng Tùng kiểm chứng dựng lại hạ tầng trên Learner Lab SV2, đối chiếu kết quả TC09 mới + ảnh CloudWatch Dashboard sau bài tải, điền số liệu Cost Explorer cuối đợt của tài khoản SV2 vào báo cáo tối ưu chi phí. | Commit #3 (`30/12`). |
| `31/12/2026` *(dự kiến)* | 2.0 giờ | Quay/ghép Video Demo (`<= 10 phút`) cùng Tùng, hoàn thiện Báo cáo tổng kết Tuần 4 + `submission-summary.md` (có mục Khai báo AI ngắn trong body), cập nhật `README.md` và merge sạch vào `main` trước hạn `15:00` ngày `01/01/2027`. | Commit #4 / Merge PR (`31/12`). |
| **Tổng dự kiến SV1** | **8.5 giờ** | *(Đã hoàn thành thực tế 4.5 giờ tính đến sáng `30/12`)* | |
