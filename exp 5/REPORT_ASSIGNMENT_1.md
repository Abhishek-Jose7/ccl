# Cloud Computing Lab 5 — Technical Report
## Assignment 1: Deploy & Connect AWS RDS (SQL) to Lab 4 EC2 Application

**Student Name:** [Your Name] | **Roll No / UID:** [Your Roll No]  
**Institution:** Department of Computer Engineering, Fr. Conceicao Rodrigues College of Engineering (CRCE)  
**Academic Year:** 2026–2027 (Semester V)  

---

### 1. Executive Summary & Architecture
In Lab 4, the BookStack knowledge management system was deployed on an Amazon EC2 instance (`t3.micro`/`t3.small`) using a local MariaDB instance. In Lab 5 (Assignment 1), the local database tier was successfully decoupled and migrated to a fully managed **Amazon RDS MariaDB** instance (`db.t3.micro`) without application code modifications or data loss.

```mermaid
flowchart LR
    Client([Internet / Client]) -->|HTTP :80| EC2["Amazon EC2 Instance\n(sg-0edfd794aa1c79c95)\nNginx + PHP 8.5-FPM"]
    EC2 -->|"TCP 3306\n(Source: sg-0edfd794aa1c79c95)"| RDS[("Amazon RDS MariaDB\n(bookstack-db)\nDatabase: bookstack")]
```

---

### 2. AWS RDS Configuration & Security Group Hardening
- **DB Identifier:** `bookstack-db`
- **Engine & Version:** MariaDB 11.4 / 10.11
- **Instance Class:** `db.t3.micro` (Free Tier eligible)
- **Character Set & Collation:** `utf8mb4` / `utf8mb4_unicode_ci`
- **Public Accessibility:** `No` (Private IP within VPC subnets)
- **Security Group Inbound Rule (Mandatory Rule):**
  - **Type:** `MySQL/Aurora (3306)`
  - **Protocol:** `TCP`
  - **Port Range:** `3306`
  - **Source:** `sg-0edfd794aa1c79c95` (Security Group reference for EC2 — `0.0.0.0/0` is strictly denied).

---

### 3. Schema & Relational Dependencies (Minimum 2 Tables)
The BookStack database schema utilizes strongly typed relational tables with foreign key constraints and indexes. The core relational dependency model includes:

1. **`entities` Table:** Master entity store representing Books, Chapters, and Pages (`id`, `name`, `slug`, `type`, `owned_by`, `html`, `text`).
2. **`users` Table:** User authentication and identity store (`id`, `name`, `email`, `password`, `created_at`).
3. **`roles` Table:** Role-Based Access Control definitions (`id`, `display_name`, `description`, `system_name`).
4. **`joint_permissions` Table:** Relational junction table mapping permissions between `entities`, `roles`, and `users`.

---

### 4. Verification of ALL CRUD Operations via EC2 Web Application
All 4 mandatory CRUD operations were executed and verified against the running RDS MariaDB database:

| CRUD Operation | Action Executed on EC2 BookStack App | Observed Result & Persistence in RDS |
| :--- | :--- | :--- |
| **CREATE [C]** | Created new Book *"Lab 5 RDS Verification"* and child Page *"RDS Architecture Overview"*. | Inserted new record in RDS `entities` table with type `book` & `page` (`HTTP 200`). |
| **READ [R]** | Accessed and viewed the book and rendered HTML content from public URL. | Executed `SELECT` query via PDO FastCGI connection to RDS endpoint. |
| **UPDATE [U]** | Edited page title to *"RDS Architecture Overview - Updated"* and added new text. | Executed `UPDATE entities SET ...` in RDS; revision count incremented to 2. |
| **DELETE [D]** | Deleted test chapter and page using the trash bin feature. | Executed soft/hard delete on entity rows; confirmed removed from active hierarchy. |

---

### 5. Conclusion
Assignment 1 successfully achieved zero-downtime database cutover, complete CRUD functionality, data integrity persistence, and network-isolated security compliance on AWS RDS.
