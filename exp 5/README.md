# Cloud Computing Lab 5: Multi-Database Cloud Architectures
**Institution:** Fr. Conceicao Rodrigues College of Engineering (CRCE), Mumbai  
**Department:** Computer Engineering | T.E. Semester V (2026-2027)  

---

## 📌 Repository Overview

This repository contains the complete implementation, deployment automation, security configurations, and verification artifacts for **Lab 5 (Assignments 1 & 2)**:

1. **Assignment 1:** Deployment of **Amazon RDS (MariaDB/MySQL)** and migration of the Lab 4 BookStack documentation application from local MariaDB to managed AWS RDS with full CRUD validation and strict Security Group isolation.
2. **Assignment 2:** Implementation of the **Opposite Database Paradigm: AWS DynamoDB (NoSQL)** featuring full CRUD operations, 5 rich attribute datatypes (`String`, `Number`, `Boolean`, `List`, `Map`), and credential-less IAM Role authorization.

---

## 📂 Project Structure

```
exp 5/
├── README.md                 # Master project documentation & GitHub guide
├── STEP_BY_STEP_GUIDE.md     # Beginner-friendly step-by-step tutorial (AWS Console + EC2)
├── REPORT_ASSIGNMENT_1.md    # 1-2 page formal report for Assignment 1 (RDS MariaDB)
├── REPORT_ASSIGNMENT_2.md    # 1-2 page formal report for Assignment 2 (DynamoDB NoSQL)
├── migrate_to_rds.sh         # Turnkey automated database dump, import & BookStack cutover script
├── deploy_dynamo_app.sh      # Turnkey installer & systemd/PM2 runner for DynamoDB Node.js App
└── test_dynamodb_crud.sh     # Automated CLI CRUD & 5-datatype verification test suite
```

---

## 🚀 Quick Execution Guide

### Assignment 1: Migrate EC2 BookStack to Amazon RDS
1. Provision **Amazon RDS MariaDB** (`bookstack-db`) in AWS Console.
2. Configure **Inbound Rule** on RDS Security Group: Allow TCP 3306 **ONLY** from `sg-0edfd794aa1c79c95` (EC2 Security Group).
3. On your EC2 terminal, run:
   ```bash
   sudo bash migrate_to_rds.sh
   ```
4. Access `http://<EC2-PUBLIC-IP>` and perform CRUD (Create Book/Page, Read, Update, Delete).

---

### Assignment 2: Deploy DynamoDB NoSQL CRUD Application
1. Attach IAM Role **`EC2-DynamoDB-Role`** (`AmazonDynamoDBFullAccess`) to your EC2 instance.
2. Create DynamoDB table **`CloudCourseCatalog`** (Partition Key: `id` [S], Sort Key: `category` [S]).
3. On your EC2 terminal, run:
   ```bash
   sudo bash deploy_dynamo_app.sh
   ```
4. Access the web dashboard at `http://<EC2-PUBLIC-IP>:3000` to interact with all **5 DynamoDB Datatypes** and perform live CRUD.

---

## 🛡️ Security Posture
- **Zero Hardcoded Credentials:** DynamoDB operations rely purely on IAM instance profiles (AWS STS).
- **Perimeter Defense:** Port 3306 on RDS is blocked from `0.0.0.0/0` and restricted via Security Group references.
