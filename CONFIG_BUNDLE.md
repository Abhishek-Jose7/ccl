# Redacted Configuration Bundle — Exercise 15: BookStack (Lab 4)

This document contains sanitized, production-hardened configuration files for the BookStack deployment. All secrets, passwords, and sensitive keys have been replaced with standard placeholders.

---

### 1. Nginx Reverse Proxy Configuration
**File Location:** `/etc/nginx/sites-available/bookstack`
```nginx
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/bookstack/public;
    index index.php index.html;

    # Maximum file attachment upload size
    client_max_body_size 64M;

    # Security Headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Logging Paths
    access_log /var/log/nginx/bookstack_access.log;
    error_log /var/log/nginx/bookstack_error.log warn;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    # Pass dynamic PHP scripts to PHP-FPM FastCGI Unix Socket
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php8.3-fpm.sock;
        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;
        include fastcgi_params;
        fastcgi_read_timeout 180;
    }

    # CRITICAL SECURITY RULE: Deny direct access to .env and all hidden files
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
        return 404;
    }

    # Deny direct access to git metadata
    location ~ /\.git {
        deny all;
        return 404;
    }

    # Cache static assets
    location ~* \.(jpg|jpeg|gif|png|css|js|ico|xml|svg|woff|woff2|ttf|eot)$ {
        expires 30d;
        add_header Cache-Control "public, no-transform";
        access_log off;
    }
}
```

---

### 2. PHP-FPM Pool Configuration (Tuned for t3.micro/t3.small)
**File Location:** `/etc/php/8.3/fpm/pool.d/www.conf` (Key Directives)
```ini
[www]
user = www-data
group = www-data
listen = /run/php/php8.3-fpm.sock
listen.owner = www-data
listen.group = www-data
listen.mode = 0660

pm = dynamic
pm.max_children = 5
pm.start_servers = 2
pm.min_spare_servers = 1
pm.max_spare_servers = 3
pm.max_requests = 500

request_terminate_timeout = 180s
chdir = /
```

---

### 3. BookStack Environment Configuration Template (Redacted)
**File Location:** `/var/www/bookstack/.env`
```ini
# Application Environment Settings
APP_NAME=BookStack
APP_ENV=production
APP_DEBUG=false
APP_KEY=[REDACTED_BASE64_32_BYTE_KEY]
APP_URL=http://[REDACTED_PUBLIC_IP_OR_HOSTNAME]

# Logging Configuration
LOG_CHANNEL=single
LOG_LEVEL=info

# Database Connection (Lab 4 Local MariaDB)
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=bookstack
DB_USERNAME=bookstack_user
DB_PASSWORD=[REDACTED_SECURE_PASSWORD]

# File Storage Configuration
STORAGE_TYPE=local
STORAGE_IMAGE_TYPE=local
STORAGE_ATTACHMENT_TYPE=local

# Cache & Session Handlers
CACHE_DRIVER=file
SESSION_DRIVER=file
QUEUE_CONNECTION=sync

# Mail Configuration (Optional / Local)
MAIL_MAILER=log
```

---

### 4. UFW Host Firewall Configuration
**Command:** `sudo ufw status verbose`
```text
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW IN    Anywhere (Restricted in AWS SG)
80/tcp                     ALLOW IN    Anywhere
443/tcp                    ALLOW IN    Anywhere
22/tcp (v6)                ALLOW IN    Anywhere (v6)
80/tcp (v6)                ALLOW IN    Anywhere (v6)
443/tcp (v6)               ALLOW IN    Anywhere (v6)
```

---

### 5. Scheduled Maintenance Job (Cron)
**File Location:** `/etc/cron.d/bookstack-scheduler`
```cron
# Execute BookStack Laravel scheduler every minute as www-data
* * * * * www-data php /var/www/bookstack/artisan schedule:run >> /dev/null 2>&1
```

---

### 6. Systemd Service Status & Overrides
**PHP-FPM Auto-Restart Configuration** (`/etc/systemd/system/php8.3-fpm.service.d/override.conf`):
```ini
[Service]
Restart=on-failure
RestartSec=3s
```
