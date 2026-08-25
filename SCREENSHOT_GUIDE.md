# Complete Step-by-Step Screenshot & Lab Submission Manual
## Exercise 15: BookStack Deployment on Amazon EC2 (Lab 4)

This manual provides exact terminal commands, AWS Management Console steps, visual verification checklists, and instructions for capturing all **13 required screenshots (SS-1 through SS-13)**.

---

### Master Submission Checklist
| Screenshot ID | Topic / Requirement | Key Command or Console View |
| :--- | :--- | :--- |
| **SS-1** | EC2 Launch Configuration | AWS Console > EC2 Instances > Instance details (AMI, Type, Architecture, gp3 disk) |
| **SS-2** | Running Instance & Security Group | AWS Console > Security Groups > Inbound rules (Port 22 restricted, Port 80 public) |
| **SS-3** | Runtime & Application Provenance | Terminal: `git describe`, `php -v`, `mariadb -V`, `composer --version` |
| **SS-4** | Service Identity & File Permissions | Terminal: `ls -ld /var/www/bookstack`, `ls -l /var/www/bookstack/.env`, `id www-data` |
| **SS-5** | Socket Binds & Firewall Proof | Terminal: `ss -lntup`, `nc -zv <PUBLIC_IP> 3306` (closed) & `80` (open) |
| **SS-6** | Edge Nginx Configuration | Terminal: `cat /etc/nginx/sites-available/bookstack` + `sudo nginx -t` |
| **SS-7** | Public App & RBAC Functional Proof | Browser: BookStack UI showing Shelf, Book, Chapter, Pages, and Role Restrictions |
| **SS-8** | Operational & Negative Test Proof | Terminal: `curl -I http://127.0.0.1/.env` (404/403), Invalid Login, PHP-FPM Recovery |
| **SS-9** | Post-Reboot Service Persistence | Terminal: `uptime`, `sudo systemctl status nginx php8.3-fpm mariadb`, journal logs |
| **SS-10** | Resource Profiling & Concurrency Test | Terminal: `free -h`, `df -h`, `ab -n 100 -c 5 http://127.0.0.1/` |
| **SS-11** | Backup Integrity & Isolated Restore | Terminal: Output of `sudo bash backup.sh` & `sudo bash restore_test.sh` |
| **SS-12** | Lab 5 RDS Readiness & SG Mock-up | Diagram / Architecture + Inbound SG rule (`Source: sg-ec2-bookstack`) |
| **SS-13** | Cost Control & Teardown Evidence | AWS Console: Instance State `Stopped` or `Terminated`, no unattached EBS |

---

## Detailed Step-by-Step Instructions for Each Screenshot

---

### 📷 SS-1: EC2 Launch Summary
**Goal:** Prove eligible instance sizing (`t3.micro` with swap or `t3.small`), Ubuntu 24.04/22.04 LTS AMI, `x86_64` architecture, and 20–30 GB `gp3` root volume.

**Instructions:**
1. Open the **AWS Management Console** > **EC2** > **Instances**.
2. Select your running BookStack instance.
3. Click on the **Details** tab and expand **Storage**.
4. Capture a clear screenshot showing:
   - **Instance type:** `t3.micro` or `t3.small`
   - **AMI ID / Platform:** `Ubuntu 24.04 LTS` (or 22.04 LTS)
   - **Architecture:** `x86_64`
   - **Storage:** `25 GiB gp3` attached at `/dev/sda1` (or `/dev/xvda`).

---

### 📷 SS-2: Running Instance + Security Group Inbound Rules
**Goal:** Demonstrate the running instance state and that network exposure is strictly limited to HTTP (Port 80) and SSH (Port 22 restricted). Port 3306 or other internal ports must NOT be present in inbound rules.

**Instructions:**
1. In the EC2 Console, select the instance and click on the **Security** tab.
2. Click on the active **Security Group ID** (e.g., `sg-0abc1234...`).
3. Under **Inbound rules**, ensure the following rules are visible:
   - `HTTP` | `TCP` | `80` | `0.0.0.0/0` (and `::/0`)
   - `SSH` | `TCP` | `22` | `<Your-IP>/32` (or restricted subnet)
4. Capture the screenshot showing the rules table.

---

### 📷 SS-3: Current Application Release & Runtime Versions
**Goal:** Prove current supported release provenance (no obsolete or deprecated packages).

**Terminal Commands to Run:**
```bash
echo "=== 1. OS Version ===" && lsb_release -a
echo "=== 2. BookStack Git Release Tag ===" && cd /var/www/bookstack && git describe --tags && git log -1 --oneline
echo "=== 3. PHP & PHP-FPM Version ===" && php -v && php-fpm8.3 -v | head -n 1
echo "=== 4. MariaDB Version ===" && mariadb --version
echo "=== 5. Composer Version ===" && composer --version
echo "=== 6. Nginx Version ===" && nginx -v
```

**What to Capture:**
The single terminal window displaying clean version outputs for all components.

---

### 📷 SS-4: Service Account, File Ownership & Redacted Secret Permissions
**Goal:** Prove least-privilege file ownership (`www-data:www-data`), directory/file permissions, and restricted `.env` permissions (`640` or `600`).

**Terminal Commands to Run:**
```bash
echo "=== Service Identity ==="
id www-data

echo "=== Application Directory Ownership & Permissions ==="
ls -ld /var/www/bookstack
ls -ld /var/www/bookstack/storage
ls -ld /var/www/bookstack/public/uploads

echo "=== Secret Configuration (.env) Permissions ==="
ls -la /var/www/bookstack/.env
stat -c "File: %n | Permissions: %a (%A) | Owner: %U:%G" /var/www/bookstack/.env
```

**What to Capture:**
Terminal output confirming `www-data` ownership, `775` on storage/uploads, and `-rw-r-----` (`640`) on `.env`.

---

### 📷 SS-5: Listening Sockets & Port Isolation Proof
**Goal:** Show active listening sockets (`ss -lntup`) and verify that internal sockets (PHP-FPM socket or port 3306) are not reachable externally.

**Terminal Commands to Run:**
```bash
echo "=== Active Listening Sockets ==="
sudo ss -lntup

echo "=== External Network Reachability Test ==="
PUBLIC_IP=$(curl -s http://checkip.amazonaws.com)
echo "Testing Public Port 80 (Should be OPEN):"
nc -zv -w 2 "${PUBLIC_IP}" 80

echo "Testing Public Port 3306 (Should be REFUSED / TIMEOUT):"
nc -zv -w 2 "${PUBLIC_IP}" 3306 || echo "[VERIFIED] Port 3306 is BLOCKED from external network."
```

**What to Capture:**
Terminal output showing `nginx` on `:80`, `mariadbd` on `127.0.0.1:3306`, PHP-FPM on socket, and the `nc` test confirming port 3306 is closed to the outside world.

---

### 📷 SS-6: Edge Nginx Reverse Proxy Configuration & Syntax Check
**Goal:** Prove reverse proxy setup, security denial rules (`/.env`), and clean syntax test.

**Terminal Commands to Run:**
```bash
echo "=== Nginx Site Configuration ==="
cat /etc/nginx/sites-available/bookstack

echo "=== Nginx Syntax Validation ==="
sudo nginx -t
```

**What to Capture:**
The Nginx configuration file showing the `location ~ /\. { deny all; return 404; }` block, fastcgi socket pass, and `syntax is ok / test is successful`.

---

### 📷 SS-7: Public Application UI & Functional RBAC Proof
**Goal:** Demonstrate the working public web interface with realistic content and role-based editing restrictions.

**Step-by-Step Instructions:**
1. Populate the test entities:
   ```bash
   sudo bash /ccl/seed_test_data.sh
   ```
2. Open your web browser and navigate to `http://<EC2-PUBLIC-IP>`.
3. Log in with `admin@admin.com` / `password`.
4. Capture a split screenshot or multi-tab view showing:
   - **View 1 (Admin View):** The Shelf **"Cloud Architecture Documentation"**, containing the Book **"AWS Deployment Standards"**, Chapter **"Lab 4 - Service Containerization & Reverse Proxy"**, and Page **"Architecture Overview"**.
   - **View 2 (RBAC / Junior Editor View):** Log in as `jane_editor` / `Password123!` in an incognito window: Show that while viewing and editing the assigned page is allowed, options to **Delete Shelf** or access **Settings** are completely hidden or access-denied.

---

### 📷 SS-8: Negative & Operational Resilience Test Evidence
**Goal:** Prove that security denial, invalid authentication handling, and PHP-FPM crash recovery all function as expected.

**Terminal Commands to Run:**
```bash
# Run the automated test suite
sudo bash /ccl/test_suite.sh
```

**What to Capture:**
The terminal section showing:
1. `GET /.env` returning `HTTP 404` or `403`.
2. Invalid login test handled cleanly.
3. PHP-FPM SIGKILL simulated outage, restart, and immediate recovery back to `HTTP 200 OK`.

---

### 📷 SS-9: Post-Reboot Service Persistence Evidence
**Goal:** Reboot the instance and prove that Nginx, PHP-FPM, MariaDB, and cron automatically return to `active (running)` state without manual intervention.

**Terminal Commands to Run:**
1. Reboot the instance:
   ```bash
   sudo reboot
   ```
2. Wait 30–45 seconds, reconnect via SSH, and run:
   ```bash
   echo "=== System Uptime & Boot Time ==="
   uptime -p && uptime -s

   echo "=== Core Services Status After Reboot ==="
   sudo systemctl status nginx php8.3-fpm mariadb --no-pager

   echo "=== Immediate Functional Health Check ==="
   curl -I http://127.0.0.1/
   ```

**What to Capture:**
Terminal displaying uptime of under 2 minutes, all three services with green `active (running)` status, and `HTTP/1.1 200 OK`.

---

### 📷 SS-10: Resource Profiling & Low-Volume Concurrency Benchmark
**Goal:** Profile memory/disk utilization and run a safe low-volume concurrency test without breaching Free Tier limits.

**Terminal Commands to Run:**
```bash
echo "=== Memory & Swap Baseline ==="
free -h

echo "=== Disk Space (gp3 Volume) ==="
df -h /

echo "=== Low-Volume Concurrency Test (ab -n 100 -c 5) ==="
ab -n 100 -c 5 http://127.0.0.1/

echo "=== Memory State After Benchmark ==="
free -h
```

**What to Capture:**
Terminal showing `free -h` (idle RAM ~420MB), `df -h` (~3.8GB used on 25GB disk), and ApacheBenchmark results with 100% completed requests and 0 failures.

---

### 📷 SS-11: Application-Consistent Backup & Isolated Restore Proof
**Goal:** Prove that the database and uploads were backed up with SHA256 checksums, and that restoring into an isolated temporary schema validates row counts and file integrity.

**Terminal Commands to Run:**
```bash
# 1. Generate fresh application backup
sudo bash /ccl/backup.sh

# 2. Run isolated restore verification test
sudo bash /ccl/restore_test.sh
```

**What to Capture:**
Terminal output from `restore_test.sh` showing:
- SHA256 checksum verification `OK`.
- Database Table Row Counts matching (`books: 1`, `pages: 2`, `users: 2`, etc.).
- Restored uploads directory listing.
- Automatic cleanup of the test database.

---

### 📷 SS-12: Lab 5 RDS MariaDB Readiness & Security Group Architecture
**Goal:** Present the Lab 5 configuration mapping and the EC2-to-RDS Security Group authorization architecture.

**How to Present / Capture:**
1. Display the architecture diagram ([LAB5_READINESS.md](file:///c:/ccl/LAB5_READINESS.md)).
2. Show the parameter mapping table (Endpoint, Port 3306, `utf8mb4`, User, Database).
3. If creating a mock-up in AWS Console: Open **EC2 > Security Groups > Create / Edit Inbound Rules**, showing:
   - **Type:** `MySQL/Aurora (3306)`
   - **Source:** `Custom` > `sg-xxxxxx` (Your EC2 BookStack Security Group ID).

---

### 📷 SS-13: Cost Control & Teardown Evidence
**Goal:** Prove that no unattached paid EBS volumes, Elastic IPs, or idle compute resources were left running after lab evaluation.

**Instructions:**
1. In the **AWS Management Console** > **EC2 Instances**, click **Instance State** > **Stop Instance** (or **Terminate Instance** if finished with the course).
2. Navigate to **Elastic IPs** and confirm 0 allocated IPs.
3. Capture the AWS Console screen showing:
   - Instance State: `Stopped` (or `Terminated`).
   - Clean resource dashboard with zero orphaned billable resources.
