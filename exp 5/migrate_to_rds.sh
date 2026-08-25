#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 5: Assignment 1 - Automated RDS MariaDB Migration Script
# Institution: Fr. Conceicao Rodrigues College of Engineering (CRCE)
# ==============================================================================

set -euo pipefail

echo "=============================================================="
echo " Starting Automated Migration to Amazon RDS MariaDB"
echo " (Lab 5 - Assignment 1)"
echo "=============================================================="

# Prompt for RDS endpoint if not passed as argument
if [ -z "${1:-}" ]; then
    read -p "Enter your Amazon RDS Endpoint DNS (e.g. bookstack-db.c12345.us-east-1.rds.amazonaws.com): " RDS_ENDPOINT
else
    RDS_ENDPOINT="$1"
fi

RDS_USER="${2:-admin}"
RDS_PASS="${3:-SecureLab5Passw0rd!}"
RDS_DB="bookstack"

echo "[1/4] Dumping local Lab 4 MariaDB database with utf8mb4 encoding..."
mariadb-dump \
    --single-transaction \
    --quick \
    --default-character-set=utf8mb4 \
    "${RDS_DB}" > /tmp/lab4_to_rds_dump.sql

echo "[2/4] Testing connectivity and importing dataset into Amazon RDS..."
mariadb \
    -h "${RDS_ENDPOINT}" \
    -u "${RDS_USER}" \
    -p"${RDS_PASS}" \
    "${RDS_DB}" < /tmp/lab4_to_rds_dump.sql

echo "[3/4] Updating BookStack .env configuration to use Amazon RDS..."
sed -i "s|DB_HOST=.*|DB_HOST=${RDS_ENDPOINT}|g" /var/www/bookstack/.env
sed -i "s|DB_USERNAME=.*|DB_USERNAME=${RDS_USER}|g" /var/www/bookstack/.env
sed -i "s|DB_PASSWORD=.*|DB_PASSWORD=${RDS_PASS}|g" /var/www/bookstack/.env

echo "[4/4] Clearing Laravel cache and restarting PHP-FPM service..."
cd /var/www/bookstack
sudo -u www-data php artisan config:clear
sudo -u www-data php artisan cache:clear
systemctl restart php*-fpm

rm -f /tmp/lab4_to_rds_dump.sql

echo "=============================================================="
echo " SUCCESS: BookStack is now running on Amazon RDS MariaDB!"
echo " Public Application URL: http://$(curl -s http://checkip.amazonaws.com)"
echo "=============================================================="
