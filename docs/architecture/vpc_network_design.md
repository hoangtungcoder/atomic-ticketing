# Thiết kế Mạng VPC & Phương án IAM — Tuần 1 (SV1 - 24110178)

**AWS Account ID**: `764619658840` | **Region**: `us-east-1` | **Tags**: `Project=HighLoadTicketing`, `Owner=24110178`

## 1. Sơ đồ mạng VPC (`ticketing-vpc` — `vpc-02a03b85e332059d9`)

```mermaid
flowchart TB
    Internet(("Internet")) --> IGW["ticketing-igw\n(igw-00e93eabad2f7d7e4)"]

    subgraph VPC["ticketing-vpc (10.20.0.0/16 | vpc-02a03b85e332059d9)"]
        subgraph AZ1["Availability Zone: us-east-1a"]
            PUB_A["ticketing-public-a\n10.20.1.0/24\n(subnet-0621d39b2c5234e98)"]
            PRI_A["ticketing-private-a\n10.20.11.0/24\n(subnet-0adc34d5410e28953)"]
        end

        subgraph AZ2["Availability Zone: us-east-1b"]
            PUB_B["ticketing-public-b\n10.20.2.0/24\n(subnet-0652b2621de047ec3)"]
            PRI_B["ticketing-private-b\n10.20.12.0/24\n(subnet-0256c3be559190118)"]
        end

        RT_PUB["ticketing-public-rt\n(rtb-0d0297688fc4a9436)\n0.0.0.0/0 -> IGW"]
        RT_PRI["ticketing-private-rt\n(rtb-0a55f456afeecd8ba)\nLocal + DDB Endpoint"]
        DDB_EP["ticketing-ddb-endpoint\n(vpce-09dcbe1027a321108)\nGateway Endpoint ($0)"]

        SG_L["ticketing-lambda-sg\n(sg-073451f232d9d795f)"]
        SG_C["ticketing-cache-sg\n(sg-03ad2af5a001a5fc6)\nInbound: TCP 6379 từ Lambda SG"]
    end

    DDB[("Amazon DynamoDB\n(Conditional Writes)")]

    IGW --- RT_PUB
    RT_PUB --- PUB_A
    RT_PUB --- PUB_B
    RT_PRI --- PRI_A
    RT_PRI --- PRI_B
    RT_PUB --- DDB_EP
    RT_PRI --- DDB_EP
    DDB_EP --> DDB
    SG_L -->|"TCP 6379 (Redis)"| SG_C
```

## 2. Phương án IAM & Giới hạn Learner Lab
- **IAM Role**: Không tự tạo IAM user/role mới; toàn bộ Lambda functions sử dụng sẵn **`LabRole`** (`arn:aws:iam::764619658840:role/LabRole`), EC2 test tải (nếu có) dùng **`LabInstanceProfile`**.
- **Lambda Concurrency**: API trả về `1000`, nhưng Learner Lab giới hạn tối đa **10 concurrent Lambda execution environments** -> ở Tuần 2 cấu hình **Reserved Concurrency <= 10** kết hợp **SQS FIFO** để hấp thụ 500 concurrent requests.
- **Chi phí mạng**: Không dùng NAT Gateway (tránh phí theo giờ), dùng **DynamoDB VPC Gateway Endpoint** (`$0/giờ`) cho Lambda trong Private Subnet truy cập DynamoDB.
