#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 4 - Exercise 15: BookStack Turnkey Deployment Script
# Target Stack: Current BookStack (Laravel), PHP-FPM 8.3, Local MariaDB, Nginx
# Compatible OS: Ubuntu 24.04 LTS / Ubuntu 22.04 LTS (AMD64 / ARM64)
# Target EC2: t3.micro (with 2GB Swap) or t3.small
# ==============================================================================

set -euo pipefail

# Visual formatting
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Check root privileges
if [[ $EUID -ne 0 ]]; then
   log_error "This script must be run as root (use: sudo bash deploy.sh)"
   exit 1
fi

echo "=============================================================="
echo " Starting Automated Production Deployment for BookStack (Lab 4)"
echo " Stack: PHP 8.3-FPM + MariaDB + Nginx + Hardened UFW"
echo "=============================================================="

# ------------------------------------------------------------------------------
# STEP 1: Detect Public/Private IP & Environment Setup
# ------------------------------------------------------------------------------
log_info "Step 1: Detecting network environment..."
PUBLIC_IP=$(curl -s -m 5 http://checkip.amazonaws.com || curl -s -m 5 https://ifconfig.me || echo "127.0.0.1")
PRIVATE_IP=$(hostname -I | awk '{print $1}')
log_info "Detected Public IP: ${PUBLIC_IP}"
log_info "Detected Private IP: ${PRIVATE_IP}"

# Set Hostname and Timezone
timedatectl set-timezone UTC
hostnamectl set-hostname bookstack-prod

# ------------------------------------------------------------------------------
# STEP 2: Configure 2GB Swapfile (Essential for t3.micro / Composer memory)
# ------------------------------------------------------------------------------
log_info "Step 2: Checking and configuring Swap memory..."
if ! grep -q '/swapfile' /etc/fstab; then
    log_info "Creating 2GB swapfile at /swapfile..."
    fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
    sysctl vm.swappiness=10
    echo 'vm.swappiness=10' >> /etc/sysctl.d/99-swappiness.conf
    log_success "2GB Swap configured and enabled."
else
    log_info "Swap is already configured."
fi

# ------------------------------------------------------------------------------
# STEP 3: System Update & Package Installation
# ------------------------------------------------------------------------------
log_info "Step 3: Updating APT repositories and installing dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get upgrade -y

log_info "Installing Git, Unzip, Curl, Composer, Nginx, MariaDB, UFW, ApacheBench..."
apt-get install -y \
    curl \
    git \
    unzip \
    ufw \
    apache2-utils \
    nginx \
    mariadb-server \
    mariadb-client \
    composer \
    php \
    php-fpm \
    php-cli \
    php-common \
    php-mysql \
    php-curl \
    php-mbstring \
    php-xml \
    php-gd \
    php-zip \
    php-tokenizer \
    php-bcmath \
    php-intl \
    php-ldap

# Detect installed PHP-FPM service name & socket
PHP_SERVICE=$(systemctl list-unit-files | grep -oE 'php[0-9.]*-fpm\.service' | head -n 1 || echo "php-fpm.service")
systemctl enable "${PHP_SERVICE}"
systemctl start "${PHP_SERVICE}"

# ------------------------------------------------------------------------------
# STEP 4: Local MariaDB Database Configuration (Lab 4)
# ------------------------------------------------------------------------------
log_info "Step 4: Initializing and securing local MariaDB database..."
systemctl enable mariadb
systemctl start mariadb

DB_NAME="bookstack"
DB_USER="bookstack_user"
DB_PASS="SecureLab4Passw0rd!"

log_info "Creating database '${DB_NAME}' with utf8mb4 collation..."
mariadb -u root <<EOF
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
EOF

log_success "Local MariaDB database and user provisioned."

# ------------------------------------------------------------------------------
# STEP 5: Clone Upstream BookStack & Install Dependencies
# ------------------------------------------------------------------------------
APP_DIR="/var/www/bookstack"
log_info "Step 5: Deploying BookStack repository to ${APP_DIR}..."

if [ -d "${APP_DIR}" ]; then
    log_warn "${APP_DIR} already exists. Backing up existing version..."
    mv "${APP_DIR}" "${APP_DIR}_backup_$(date +%s)"
fi

log_info "Cloning latest release branch from upstream GitHub..."
git clone https://github.com/BookStackApp/BookStack.git --branch release --single-branch "${APP_DIR}"

cd "${APP_DIR}"

log_info "Installing production PHP dependencies via Composer..."
COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev --prefer-dist --no-interaction --optimize-autoloader

# ------------------------------------------------------------------------------
# STEP 6: Environment Configuration (.env)
# ------------------------------------------------------------------------------
log_info "Step 6: Configuring BookStack application environment (.env)..."
cp .env.example .env

# Configure environment variables
sed -i "s|APP_URL=.*|APP_URL=http://${PUBLIC_IP}|g" .env
sed -i "s|APP_DEBUG=.*|APP_DEBUG=false|g" .env
sed -i "s|APP_ENV=.*|APP_ENV=production|g" .env
sed -i "s|DB_HOST=.*|DB_HOST=127.0.0.1|g" .env
sed -i "s|DB_PORT=.*|DB_PORT=3306|g" .env
sed -i "s|DB_DATABASE=.*|DB_DATABASE=${DB_NAME}|g" .env
sed -i "s|DB_USERNAME=.*|DB_USERNAME=${DB_USER}|g" .env
sed -i "s|DB_PASSWORD=.*|DB_PASSWORD=${DB_PASS}|g" .env

# Generate Application Encryption Key
log_info "Generating Laravel application key..."
php artisan key:generate --force --no-interaction

# Run Database Migrations
log_info "Executing database migrations..."
php artisan migrate --force --no-interaction

# Optimize Laravel cache
php artisan config:cache
php artisan route:cache
php artisan view:cache

# ------------------------------------------------------------------------------
# STEP 7: File Permissions & Least Privilege Hardening
# ------------------------------------------------------------------------------
log_info "Step 7: Applying least-privilege permissions and file ownership..."
chown -R www-data:www-data "${APP_DIR}"
find "${APP_DIR}" -type f -exec chmod 644 {} \;
find "${APP_DIR}" -type d -exec chmod 755 {} \;

# Grant writable permissions strictly to storage, cache, and uploads
chmod -R 775 "${APP_DIR}/storage"
chmod -R 775 "${APP_DIR}/bootstrap/cache"
chmod -R 775 "${APP_DIR}/public/uploads"

# Restrict .env to www-data readability only (600/640)
chmod 640 "${APP_DIR}/.env"
chown www-data:www-data "${APP_DIR}/.env"

# ------------------------------------------------------------------------------
# STEP 8: Configure Nginx Reverse Proxy
# ------------------------------------------------------------------------------
log_info "Step 8: Configuring Nginx reverse proxy with security hardening..."

PHP_SOCK=$(find /run/php -name "php*-fpm.sock" 2>/dev/null | head -n 1 || echo "/run/php/php-fpm.sock")
log_info "Detected PHP-FPM Socket at: ${PHP_SOCK}"

NGINX_CONF="/etc/nginx/sites-available/bookstack"
cat << EOF > "${NGINX_CONF}"
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/bookstack/public;
    index index.php index.html;

    client_max_body_size 64M;

    # Security Headers
    add_header X-Frame-Options "SAMEORIGIN" always;
    add_header X-Content-Type-Options "nosniff" always;
    add_header X-XSS-Protection "1; mode=block" always;
    add_header Referrer-Policy "strict-origin-when-cross-origin" always;

    # Logging
    access_log /var/log/nginx/bookstack_access.log;
    error_log /var/log/nginx/bookstack_error.log warn;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    # Pass PHP scripts to PHP-FPM Unix Socket
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:${PHP_SOCK};
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        include fastcgi_params;
        fastcgi_read_timeout 180;
    }

    # CRITICAL: Deny direct access to .env and hidden/sensitive files
    location ~ /\. {
        deny all;
        access_log off;
        log_not_found off;
        return 404;
    }

    # Deny access to git repository artifacts
    location ~ /\.git {
        deny all;
        return 404;
    }

    # Static file caching
    location ~* \.(jpg|jpeg|gif|png|css|js|ico|xml|svg|woff|woff2|ttf|eot)$ {
        expires 30d;
        add_header Cache-Control "public, no-transform";
        access_log off;
    }
}
EOF

# Enable BookStack site and disable default site
ln -sf "${NGINX_CONF}" /etc/nginx/sites-enabled/bookstack
rm -f /etc/nginx/sites-enabled/default

# Test Nginx configuration
nginx -t

# ------------------------------------------------------------------------------
# STEP 9: Configure Systemd Background Scheduler & Service Management
# ------------------------------------------------------------------------------
log_info "Step 9: Setting up Laravel scheduler cron and service persistence..."

# Cron for BookStack schedule
CRON_JOB="* * * * * www-data php /var/www/bookstack/artisan schedule:run >> /dev/null 2>&1"
echo "${CRON_JOB}" > /etc/cron.d/bookstack-scheduler
chmod 644 /etc/cron.d/bookstack-scheduler

# Enable all core services for auto-boot
systemctl enable nginx
systemctl enable php8.3-fpm
systemctl enable mariadb
systemctl restart nginx
systemctl restart php8.3-fpm
systemctl restart mariadb

# ------------------------------------------------------------------------------
# STEP 10: Host Firewall Configuration (UFW)
# ------------------------------------------------------------------------------
log_info "Step 10: Configuring UFW host firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp comment 'SSH Management'
ufw allow 80/tcp comment 'HTTP Public Web Listener'
ufw allow 443/tcp comment 'HTTPS Public Web Listener'
echo "y" | ufw enable || true
ufw status verbose

# ------------------------------------------------------------------------------
# Final Verification Summary
# ------------------------------------------------------------------------------
echo ""
echo "=============================================================="
log_success "BookStack Deployment Completed Successfully!"
echo "=============================================================="
echo " Public Application URL : http://${PUBLIC_IP}"
echo " Default Admin Email    : admin@admin.com"
echo " Default Admin Password : password"
echo " Web Server DocumentRoot: ${APP_DIR}/public"
echo " PHP-FPM Socket         : /run/php/php8.3-fpm.sock"
echo " Local MariaDB Listener : 127.0.0.1:3306 (Internal Only)"
echo " Firewall Status        : Port 80 & 22 OPEN; 3306/Socket BLOCKED"
echo "=============================================================="
echo " Next Steps for Lab 4 Submission:"
echo " 1. Run 'sudo bash test_suite.sh' to execute negative & resilience tests."
echo " 2. Run 'sudo bash seed_test_data.sh' to populate shelves, books, roles."
echo " 3. Run 'sudo bash backup.sh' to generate Lab 4 backup evidence."
echo " 4. Run 'sudo bash restore_test.sh' to validate backup restoration."
echo "=============================================================="
