# Danh sách ảnh bằng chứng Tuần 1 (SV1 - 24110178)

Danh mục 11 nội dung bằng chứng tuần 1 của SV1 (`24110178`). File `docs/reports/sv1_week1_report.docx` nhúng 9 ảnh; một số ảnh ghép nhiều nội dung console/CLI. Các tên bên dưới là nhãn trong danh mục, không phải 11 file PNG riêng trong repository.

| Nhãn minh chứng | Nội dung ảnh |
| :--- | :--- |
| `01_console_home_cost.png` | AWS Console Home hiển thị Account ID `7646-1965-8840`, Region `us-east-1`, Current month `$0.00`. |
| `02_sts_caller_identity.png` | CloudShell: `date; aws sts get-caller-identity --region us-east-1`. |
| `03_labrole_policies.png` | CloudShell: `LabRole` & `ListAttachedRolePolicies`. |
| `04_labinstanceprofile_lambda_quota.png` | CloudShell: `LabInstanceProfile` & `aws lambda get-account-settings` (`ConcurrentExecutions: 1000`). |
| `05_elasticache_node_types.png` | ElastiCache `Create cache` hiển thị `Production / Dev/Test / Demo (cache.t4g.micro)`. |
| `06_cli_create_vpc_subnets_rt.png` | CloudShell: Tạo VPC, IGW, 4 Subnets, 2 Route Tables với tags. |
| `07_cli_create_ddb_endpoint.png` | CloudShell: Tạo DynamoDB VPC Gateway Endpoint `vpce-09dcbe1027a321108`. |
| `08_cli_create_security_groups.png` | CloudShell: Tạo `ticketing-lambda-sg`, `ticketing-cache-sg` & rule TCP `6379`. |
| `09_cli_describe_subnets_sgs.png` | CloudShell: Bảng `DescribeSubnets` & `DescribeSecurityGroups` kèm `date`. |
| `10_vpc_resource_map.png` | VPC Console: `Resource map` của `ticketing-vpc` (`vpc-02a03b85e332059d9`). |
| `11_cli_tags_and_cleanup.png` | CloudShell: `GetResources` (11/11 tài nguyên gắn tag `HighLoadTicketing`) & kiểm tra 0 EC2/NAT/ElastiCache. |
