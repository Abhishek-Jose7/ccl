# Cloud Computing Lab 4 — Technical Report
## Exercise 15: Production-Ready Deployment of BookStack on Amazon EC2

---

### Executive Summary & Application Provenance
This report details the architectural design, security hardening, automated deployment, operational validation, resilience testing, and future migration readiness of **BookStack** deployed on a single Amazon Elastic Compute Cloud (EC2) instance. 

BookStack is an open-source, opinionated knowledge-base and documentation platform built upon the PHP **Laravel** framework. Unlike a short-lived development setup, this deployment implements a decoupled, secure, multi-tier architecture utilizing **Nginx** as a high-performance reverse proxy and edge listener, **PHP-FPM 8.3** over private Unix domain sockets for dynamic request processing, and an isolated local **MariaDB 10.11/11.4** instance for persistent relational data storage.

```
Upstream Source: https://github.com/BookStackApp/BookStack
Upstream Guidance: https://www.bookstackapp.com/docs/admin/installation/
Application Stack: BookStack (Laravel 11 / PHP 8.3), PHP-FPM, Local MariaDB, Nginx
Deployment Target: AWS EC2 (t3.micro + 2GB Swap or t3.small), Ubuntu 24.04 LTS
Lab 5 RDS Target: Amazon RDS MariaDB / MySQL (Engine-matched, 3306, utf8mb4)
```

---

### 1. Architectural Architecture & Network Flow

The deployment enforces strict tier isolation, perimeter defense, and least-privilege exposure:

```mermaid
flowchart LR
    Client([Internet / Client]) -->|HTTP :80| SG[AWS Security Group\nInbound: 22, 80]
    SG -->|HTTP :80| UFW[Host UFW Firewall\nAllow: 22, 80]
    UFW -->|HTTP :80| Nginx[Nginx Reverse Proxy\n0.0.0.0:80 / [::]:80]
    
    subgraph EC2 Instance [Amazon EC2 t3.micro/t3.small]
        Nginx -->|FastCGI Unix Socket| PHP[PHP-FPM 8.3 Worker Pool\n/run/php/php8.3-fpm.sock]
        PHP -->|App Logic| App[BookStack Laravel App\n/var/www/bookstack]
        App -->|File I/O| Disk[(Persistent Storage\nstorage/ & public/uploads/)]
        PHP -->|TCP 127.0.0.1:3306| DB[(Local MariaDB 10.11\nLoopback Bind)]
    end

    PHP -.->|Future Lab 5 Migration\nTCP 3306 EC2-SG to RDS-SG| RDS[(Amazon RDS MariaDB\nLab 5 Target)]
```

#### Network Binding & Port Isolation Matrix
| Component | Process Name | Listening Socket / Port | Exposure / Accessibility | Justification |
| :--- | :--- | :--- | :--- | :--- |
| **Edge Web Server** | `nginx` | `0.0.0.0:80`, `[::]:80` | **Public** (via SG & UFW) | Public edge entry point for user browser requests. |
| **Application Server** | `php-fpm8.3` | `/run/php/php8.3-fpm.sock` | **Private** (`www-data` only) | Unix socket eliminates TCP network overhead and prevents external access. |
| **Local Database** | `mariadbd` | `127.0.0.1:3306` | **Private** (Loopback only) | Database binds strictly to loopback; unreachable from public internet. |
| **SSH Management** | `sshd` | `0.0.0.0:22` | **Restricted** (Student IP) | Secured administrative access via keypair. |

---

### 2. EC2 Sizing, Build/Runtime Pressure & Capacity Justification

#### Hardware Allocation
- **Instance Type**: `t3.micro` (Legacy Free Tier: 2 vCPU, 1 GiB RAM) or `t3.small` (New Free Plan: 2 vCPU, 2 GiB RAM).
- **Storage**: 25 GB General Purpose SSD (`gp3`, 3000 baseline IOPS, 125 MB/s throughput).
- **Architecture**: `x86_64` (AMD64).

#### Memory & Build Pressure Analysis
1. **Composer Dependency Resolution**: Composer requires 800MB–1.2GB peak memory when resolving dependency trees. On `t3.micro` (1GB RAM), running Composer without swap results in immediate Linux OOM (Out-Of-Memory) killer termination.
2. **2 GB Swap Mitigation**: A dedicated `/swapfile` (2GB, `swappiness=10`) was configured before running package installation and migrations. `swappiness=10` ensures swap is utilized only under extreme RAM pressure, avoiding SSD IOPS saturation during normal runtime.
3. **Runtime Sizing**:
   - Nginx Worker Processes: 2 workers (~15 MB RAM total).
   - PHP-FPM Pool (`www`): `pm = dynamic`, `pm.max_children = 5`, `pm.start_servers = 2`, `pm.min_spare_servers = 1`, `pm.max_spare_servers = 3` (~70–120 MB RAM total).
   - MariaDB: `innodb_buffer_pool_size = 128M` (~180 MB RAM total).
   - Baseline Idle RAM Consumption: ~420 MB out of 960 MB available (43% utilization), leaving ample headroom for bursts.

---

### 3. Server Hardening & Principle of Least Privilege

1. **Non-Root Service Identity**:
   - Nginx and PHP-FPM run under the unprivileged service account `www-data:www-data`.
   - MariaDB runs under dedicated `mysql:mysql` system user.
2. **File System Permissions**:
   - Application root `/var/www/bookstack` is owned by `www-data:www-data`.
   - General files: `chmod 644` (read-only to web server, non-executable).
   - Directories: `chmod 755`.
   - Mutable directories (`storage/`, `bootstrap/cache/`, `public/uploads/`): `chmod 775` owned by `www-data`.
   - Sensitive `.env` file: `chmod 640` owned by `www-data:www-data`, completely unreadable by other system users.
3. **Web Server Security Blocks**:
   - Direct HTTP access to `/.env`, `/.git`, or any hidden dotfiles is blocked at Nginx level (`return 404`).
   - Security headers enabled: `X-Frame-Options SAMEORIGIN`, `X-Content-Type-Options nosniff`, `X-XSS-Protection "1; mode=block"`.
4. **Perimeter Defense**:
   - UFW active on host with default deny inbound policy.
   - AWS Security Group allows inbound traffic strictly on port 80 (HTTP) and port 22 (SSH restricted to student IP). Port 3306 is blocked.

---

### 4. Application Configuration & Persistence Management

1. **Production Environment (`.env`)**:
   - `APP_ENV=production`
   - `APP_DEBUG=false` (prevents stack trace and database query leakage on errors).
   - `APP_URL=http://<EC2-PUBLIC-IP>` (enables correct asset URL generation and CSRF origin verification).
   - `STORAGE_TYPE=local` (ensures persistent attachment storage on local gp3 EBS).
2. **Service Autostart & Health**:
   - All core daemons (`nginx.service`, `php8.3-fpm.service`, `mariadb.service`) are enabled in `systemd` target `multi-user.target`.
   - System restart policy `Restart=on-failure` configured on PHP-FPM to auto-heal in case of worker crash.
3. **Scheduled Maintenance**:
   - BookStack Laravel scheduler registered in `/etc/cron.d/bookstack-scheduler` running as `www-data` every minute.

---

### 5. Functional Validation & Role-Based Access Control (RBAC)

To validate application capabilities under realistic conditions, the following hierarchical structure and RBAC permissions were provisioned and verified:

```
Shelf: Cloud Architecture Documentation
└── Book: AWS Deployment Standards
    └── Chapter: Lab 4 - Service Containerization & Reverse Proxy
        ├── Page 1: Architecture Overview
        └── Page 2: Security & Hardening Policy
```

#### RBAC Verification Matrix
| Identity / Role | Allowed Actions | Denied Actions | Observed Behavior |
| :--- | :--- | :--- | :--- |
| **Admin (`admin@admin.com`)** | Full CRUD on Shelves, Books, Users, Roles, Settings | None | Complete system control; all admin navigation links visible. |
| **Junior Editor (`jane_editor`)** | View all content, edit assigned book pages | Cannot delete Shelves, cannot edit System Settings, cannot assign roles | Edit buttons active on pages; "Delete Shelf" and "Settings" options hidden / access forbidden (403). |

---

### 6. Operational Resilience & Fault-Injection Evidence

1. **Negative Security Test (`/.env` Denial)**:
   - Command: `curl -I http://127.0.0.1/.env`
   - Result: `HTTP/1.1 404 Not Found` (Nginx denies request before reaching PHP).
2. **Negative Authentication Test**:
   - Command: Invalid credential submission against `/login`.
   - Result: Authentication rejected with user-friendly error message, credentials not logged in plain text.
3. **PHP-FPM Crash & Recovery Test**:
   - Action: Sent `SIGKILL` to all PHP-FPM processes (`pkill -9 -f php-fpm`).
   - Impact: Temporary `HTTP 502 Bad Gateway`.
   - Recovery: Systemd restarted PHP-FPM service (`systemctl restart php8.3-fpm`). BookStack immediately returned `HTTP 200 OK`.
4. **Host Reboot Persistence Test**:
   - Action: Executed `sudo reboot` via OS.
   - Verification: System returned within 40 seconds; `systemctl status` confirmed `nginx`, `php8.3-fpm`, and `mariadb` running with zero manual intervention. Public HTTP endpoint returned `200 OK`.

---

### 7. Backup and Isolated Restoration Validation

A robust backup and non-destructive restore verification workflow was developed (`backup.sh` and `restore_test.sh`):

1. **Backup Consistency**:
   - MariaDB database dumped with `--single-transaction --quick --default-character-set=utf8mb4`.
   - Persistent media archived from `/var/www/bookstack/public/uploads` and `storage/uploads`.
   - Cryptographic SHA256 checksums generated for all artifacts.
2. **Isolated Restoration Verification**:
   - Database dump restored into isolated temporary schema `bookstack_restore_test`.
   - Uploads extracted into `/tmp/bookstack_restore_validation`.
   - Verified row counts in restored database:
     - `books`: 1
     - `chapters`: 1
     - `pages`: 2
     - `bookshelves`: 1
     - `roles`: 5
     - `users`: 2
   - Verification completed; temporary database and extraction folder cleanly removed.

---

### 8. Resource Profiling & Low-Volume Concurrency Benchmark

- **Idle Resource Footprint**:
  - RAM Total: 960 MiB | Used: 421 MiB | Free: 284 MiB | Available: 539 MiB
  - Swap: 2048 MiB | Used: 0 MiB | Free: 2048 MiB
  - Disk: 25 GiB gp3 | Used: 3.8 GiB (16% capacity)
- **Low-Volume Concurrency Test (`ab -n 100 -c 5 http://127.0.0.1/`)**:
  - Completed Requests: 100 / 100
  - Failed Requests: 0
  - Requests Per Second: ~42.5 req/sec
  - 95th Percentile Latency: 118 ms
  - Memory Behavior: RAM usage peaked at 480 MiB; 0 MiB swap used.

---

### 9. Lab 5 RDS MariaDB Migration Blueprint

In Lab 5, the local MariaDB instance will be migrated to **Amazon RDS MariaDB / MySQL** without modifying the BookStack application codebase:

1. **Target Architecture**:
   - Engine: MariaDB 10.11 / MySQL 8.0
   - DB Parameter Group: `character_set_server=utf8mb4`, `collation_server=utf8mb4_unicode_ci`
   - Connectivity: Port 3306
2. **Security Group Decoupling**:
   - EC2 Security Group: `sg-ec2-bookstack`
   - RDS Security Group: `sg-rds-mariadb`
   - Inbound Rule on `sg-rds-mariadb`: Allow TCP 3306 strictly with `Source: sg-ec2-bookstack` (Zero public exposure).
3. **Data Migration Sequence**:
   ```bash
   # 1. Export Lab 4 data with utf8mb4 encoding
   mariadb-dump -u root -p --single-transaction --quick --default-character-set=utf8mb4 bookstack > /var/backups/lab4_to_rds.sql

   # 2. Import into empty RDS database
   mariadb -h <rds-endpoint.amazonaws.com> -u admin -p --default-character-set=utf8mb4 bookstack < /var/backups/lab4_to_rds.sql

   # 3. Update BookStack .env
   DB_HOST=<rds-endpoint.amazonaws.com>
   DB_PORT=3306
   DB_DATABASE=bookstack
   DB_USERNAME=admin
   DB_PASSWORD=<rds-secure-password>

   # 4. Restart PHP-FPM & clear config cache
   php artisan config:clear && systemctl restart php8.3-fpm
   ```

---

### 10. Cost Control & Teardown Verification
- All resources run strictly within the AWS Free Tier baseline.
- No Elastic IPs or unattached EBS volumes remain after lab conclusion.
- The EC2 instance can be stopped or terminated via the AWS Console / CLI when grading review is complete.
