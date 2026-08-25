# BookStack Operations & Incident Runbook (Lab 4)
**Target Stack:** Nginx (Edge) + PHP 8.3-FPM (App) + MariaDB (Database) | Ubuntu 24.04 LTS

---

### 1. Key Paths & Artifact Locations
| Component | Location on File System | Purpose |
| :--- | :--- | :--- |
| **Application Root** | `/var/www/bookstack` | Cloned BookStack production repository |
| **Document Root** | `/var/www/bookstack/public` | Web root served by Nginx (`index.php`) |
| **Config File** | `/var/www/bookstack/.env` | Environment, DB credentials, APP_KEY (`chmod 640`) |
| **Uploads & Media** | `/var/www/bookstack/public/uploads` & `storage/uploads` | Persistent uploaded user files & attachments |
| **Nginx Config** | `/etc/nginx/sites-available/bookstack` | Reverse proxy, FastCGI pass, security rules |
| **PHP-FPM Socket** | `/run/php/php8.3-fpm.sock` | FastCGI IPC Unix domain socket |
| **Nginx Logs** | `/var/log/nginx/bookstack_access.log`, `bookstack_error.log` | Edge HTTP access and error logs |
| **Laravel Logs** | `/var/www/bookstack/storage/logs/laravel.log` | Application runtime exception & debug log |
| **Backup Archive** | `/var/backups/bookstack/` | Gzipped DB dumps, upload tarballs & SHA256 checksums |

---

### 2. Service Management Commands
```bash
# Check status of all stack components
sudo systemctl status nginx php8.3-fpm mariadb

# Restart entire application stack
sudo systemctl restart php8.3-fpm nginx mariadb

# Reload Nginx configuration without downtime
sudo nginx -t && sudo systemctl reload nginx

# Check PHP-FPM service status & worker pool
sudo systemctl status php8.3-fpm

# Check MariaDB database status
sudo systemctl status mariadb
```

---

### 3. Operational & Health Validation Commands
```bash
# 1. Internal socket binding check
sudo ss -lntup | grep -E 'nginx|php|mariadb'

# 2. Local HTTP endpoint response check
curl -I http://127.0.0.1/

# 3. Security denial test (.env blocking)
curl -I http://127.0.0.1/.env

# 4. Check memory and swap utilization
free -h

# 5. Check disk utilization on EBS root volume
df -h /

# 6. Tail live Nginx error and Laravel logs
sudo tail -f /var/log/nginx/bookstack_error.log /var/www/bookstack/storage/logs/laravel.log
```

---

### 4. Backup & Restoration Procedures
```bash
# Execute automated application-consistent backup
sudo bash /ccl/backup.sh
# (Outputs .sql.gz, .tar.gz, and .sha256 in /var/backups/bookstack/)

# Run isolated backup restoration verification
sudo bash /ccl/restore_test.sh

# Manual emergency database dump
sudo mariadb-dump --single-transaction --quick --default-character-set=utf8mb4 bookstack | gzip -9 > /var/backups/bookstack/manual_db_$(date +%s).sql.gz

# Manual emergency database restore
gunzip -c /var/backups/bookstack/manual_db_*.sql.gz | sudo mariadb -u root bookstack
```

---

### 5. Troubleshooting & Incident Recovery Matrix
| Symptom / Failure | Root Cause | Immediate Action |
| :--- | :--- | :--- |
| **`HTTP 502 Bad Gateway`** | PHP-FPM process crashed or socket inaccessible | Run `sudo systemctl restart php8.3-fpm` and check permissions on `/run/php/php8.3-fpm.sock`. |
| **`HTTP 500 Internal Server Error`** | App key missing, DB connection refused, or cache mismatch | Check `/var/www/bookstack/storage/logs/laravel.log`, run `sudo -u www-data php /var/www/bookstack/artisan config:clear`. |
| **Out-Of-Memory (OOM) during Composer** | RAM exhaustion on `t3.micro` without Swap | Ensure swap is active: `sudo swapon /swapfile` and check `free -h`. |
| **Database Connection Refused** | MariaDB down or wrong credentials in `.env` | Run `sudo systemctl restart mariadb` and verify `DB_HOST=127.0.0.1` and credentials in `/var/www/bookstack/.env`. |
| **Permissions Error on Uploads** | `storage/` or `public/uploads` ownership corrupted | Run `sudo chown -R www-data:www-data /var/www/bookstack && sudo chmod -R 775 /var/www/bookstack/storage /var/www/bookstack/public/uploads`. |
