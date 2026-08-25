# Lab 5 Database Readiness Sheet — RDS MariaDB / MySQL Migration

This document specifies the migration plan and configuration readiness for transitioning BookStack from the local Lab 4 MariaDB instance to a managed **Amazon RDS MariaDB / MySQL** instance in Lab 5.

---

### 1. Database Connection Mapping
| Parameter Key | Lab 4 Local Value | Lab 5 Amazon RDS Target Value | Description |
| :--- | :--- | :--- | :--- |
| **`DB_CONNECTION`** | `mysql` | `mysql` | PDO driver (MySQL/MariaDB) |
| **`DB_HOST`** | `127.0.0.1` | `bookstack-db.cxxxxxxxx.us-east-1.rds.amazonaws.com` | RDS Endpoint DNS |
| **`DB_PORT`** | `3306` | `3306` | Standard MariaDB/MySQL port |
| **`DB_DATABASE`** | `bookstack` | `bookstack` | Target schema name |
| **`DB_USERNAME`** | `bookstack_user` | `bookstack_admin` | Master / app RDS user |
| **`DB_PASSWORD`** | `[Lab4_Local_Pass]` | `[RDS_Master_Password]` | Secure database password |

---

### 2. RDS Parameter Group & Encoding Requirements
To prevent Unicode and emoji corruption in book documentation, the RDS Parameter Group must be configured with:
- **`character_set_server`**: `utf8mb4`
- **`character_set_database`**: `utf8mb4`
- **`collation_server`**: `utf8mb4_unicode_ci`
- **`collation_connection`**: `utf8mb4_unicode_ci`

---

### 3. Security Group Architecture (EC2-SG-to-RDS-SG Rule)

```mermaid
graph LR
    EC2["EC2 Instance (BookStack App)\nSecurity Group: sg-ec2-bookstack\n(Inbound: 22, 80)"]
    RDS["Amazon RDS MariaDB Instance\nSecurity Group: sg-rds-mariadb\n(Publicly Accessible: No)"]
    
    EC2 -->|"TCP Port 3306\nSource: sg-ec2-bookstack"| RDS
```

#### Security Group Configuration Rules:
1. **EC2 Security Group (`sg-ec2-bookstack`)**:
   - Inbound: Port 22 (SSH from My IP), Port 80 (HTTP from `0.0.0.0/0`).
   - Outbound: All traffic (`0.0.0.0/0`).
2. **RDS Security Group (`sg-rds-mariadb`)**:
   - Inbound Rule:
     - **Type**: `MySQL/Aurora` (or `Custom TCP`)
     - **Protocol**: `TCP`
     - **Port Range**: `3306`
     - **Source**: `sg-ec2-bookstack` (Security Group ID reference — NOT an IP address or `0.0.0.0/0`).
   - Public Accessibility: `No` (Instance lives inside private/database subnets).

---

### 4. Step-by-Step Migration Execution Sequence

#### Step 1: Create Application-Consistent Dump of Lab 4 Data
On the EC2 instance, export the complete Lab 4 dataset:
```bash
sudo mariadb-dump \
    -u root \
    --single-transaction \
    --quick \
    --default-character-set=utf8mb4 \
    bookstack > /var/backups/lab4_migration_dump.sql
```

#### Step 2: Test Network Connectivity to RDS from EC2
```bash
# Verify TCP connectivity to RDS port 3306
nc -zv -w 3 bookstack-db.cxxxxxxxx.us-east-1.rds.amazonaws.com 3306
```

#### Step 3: Import Lab 4 Dataset into Amazon RDS
```bash
mariadb \
    -h bookstack-db.cxxxxxxxx.us-east-1.rds.amazonaws.com \
    -u bookstack_admin \
    -p \
    --default-character-set=utf8mb4 \
    bookstack < /var/backups/lab4_migration_dump.sql
```

#### Step 4: Update BookStack `.env` Configuration
Edit `/var/www/bookstack/.env`:
```ini
DB_HOST=bookstack-db.cxxxxxxxx.us-east-1.rds.amazonaws.com
DB_PORT=3306
DB_DATABASE=bookstack
DB_USERNAME=bookstack_admin
DB_PASSWORD=YourRDSMasterPasswordHere
```

#### Step 5: Clear Laravel Cache & Reload Application
```bash
cd /var/www/bookstack
sudo -u www-data php artisan config:clear
sudo -u www-data php artisan cache:clear
sudo systemctl restart php8.3-fpm
```

---

### 5. Migration Validation Queries
Run these queries against the RDS instance to confirm complete data parity:
```sql
-- 1. Check table counts match Lab 4 exactly
SELECT 'books' AS Table_Name, COUNT(*) AS Row_Count FROM books
UNION ALL
SELECT 'chapters', COUNT(*) FROM chapters
UNION ALL
SELECT 'pages', COUNT(*) FROM pages
UNION ALL
SELECT 'bookshelves', COUNT(*) FROM bookshelves
UNION ALL
SELECT 'users', COUNT(*) FROM users
UNION ALL
SELECT 'roles', COUNT(*) FROM roles;

-- 2. Verify UTF-8 character encoding on created page content
SELECT id, name, LEFT(text, 50) FROM pages LIMIT 5;
```

---

### 6. Rollback Plan
If RDS connectivity fails or latency is unacceptable:
1. Revert `.env` `DB_HOST` to `127.0.0.1`, `DB_USERNAME` to `bookstack_user`, and local password.
2. Run `sudo -u www-data php /var/www/bookstack/artisan config:clear`.
3. Restart PHP-FPM: `sudo systemctl restart php8.3-fpm`.
4. The local MariaDB instance immediately resumes serving traffic with zero data loss.
