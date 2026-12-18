# Bằng chứng hình ảnh Tuần 1 (`Account 764619658840` — `us-east-1`)

Toàn bộ **12 ảnh bằng chứng PNG** (9 ảnh VPC/IAM/CLI của SV1 + 3 ảnh S3) đã được lưu trực tiếp trong thư mục `docs/evidence/week-1/` (không dùng file Word `.docx` đính kèm).

## 1. Bằng chứng Hạ tầng VPC, IAM & Chi phí — SV1 (`24110178`, ngày 06/12/2026)

| File ảnh | Nội dung minh chứng |
| :--- | :--- |
| [sv1_vpc_01.png](sv1/sv1_vpc_01.png) | AWS Console Home (`Account ID 7646-1965-8840`, `us-east-1`, chi phí `$0.00`) & CloudShell `sts get-caller-identity`. |
| [sv1_vpc_02.png](sv1/sv1_vpc_02.png) | CloudShell xác minh `LabRole` & `ListAttachedRolePolicies`. |
| [sv1_vpc_03.png](sv1/sv1_vpc_03.png) | CloudShell xác minh `LabInstanceProfile` & `lambda get-account-settings` (`ConcurrentExecutions: 1000`, giới hạn Learner Lab: `10`). |
| [sv1_vpc_04.png](sv1/sv1_vpc_04.png) | ElastiCache `Create cache` khảo sát tùy chọn Redis OSS (`Demo cache.t4g.micro`, chưa tạo cluster để giữ `$0`). |
| [sv1_vpc_05.png](sv1/sv1_vpc_05.png) | CloudShell tạo VPC `vpc-02a03b85e332059d9` (`10.20.0.0/16`), IGW, 4 Subnets (2 Public / 2 Private trên 2 AZ), 2 Route Tables kèm tags. |
| [sv1_vpc_06.png](sv1/sv1_vpc_06.png) | CloudShell tạo DynamoDB VPC Gateway Endpoint `vpce-09dcbe1027a321108` (`$0`) và gắn vào Route Tables. |
| [sv1_vpc_07.png](sv1/sv1_vpc_07.png) | CloudShell tạo Security Groups (`ticketing-lambda-sg`, `ticketing-cache-sg`) & rule Inbound TCP `6379`. |
| [sv1_vpc_08.png](sv1/sv1_vpc_08.png) | VPC Console `Resource map` của `ticketing-vpc` & bảng `DescribeSubnets`, `DescribeSecurityGroups`. |
| [sv1_vpc_09.png](sv1/sv1_vpc_09.png) | CloudShell `resourcegroupstaggingapi get-resources` (11/11 tài nguyên gắn tag `Project=HighLoadTicketing`) & kiểm tra 0 EC2/NAT/ElastiCache (`$0.00`). |

## 2. Bằng chứng S3 Bucket nền tảng (`atomic-ticketing-764619658840-us-east-1`, ngày 10/12/2026)

| File ảnh | Nội dung minh chứng |
| :--- | :--- |
| [s3_01.png](sv2/s3_01.png) | CloudShell chạy `infra/week-1/week1_setup_s3.sh` xác minh Account `764619658840`, `us-east-1`, tags `Project=HighLoadTicketing`, `Owner=24110178`, Block Public Access & `SSE-S3`. |
| [s3_02.png](sv2/s3_02.png) | S3 Console tab **Properties**: bucket `atomic-ticketing-764619658840-us-east-1`, `us-east-1`, thời gian tạo, Tags & Default encryption `SSE-S3`. |
| [s3_03.png](sv2/s3_03.png) | S3 Console tab **Permissions**: xác nhận **Block all public access: On**. |
