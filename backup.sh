#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 4 - Exercise 15: BookStack Backup Automation Script
# Backs up MariaDB database and BookStack uploads/storage with SHA256 checksums
# ==============================================================================

set -euo pipefail

BACKUP_DIR="/var/backups/bookstack"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
DB_NAME="bookstack"
DB_USER="root"
APP_DIR="/var/www/bookstack"

# Create backup directory
mkdir -p "${BACKUP_DIR}"
chmod 700 "${BACKUP_DIR}"

echo "=============================================================="
echo " Starting Application-Consistent Backup: BookStack (Lab 4)"
echo " Timestamp: ${TIMESTAMP}"
echo "=============================================================="

DB_BACKUP_FILE="${BACKUP_DIR}/bookstack_db_${TIMESTAMP}.sql.gz"
UPLOADS_BACKUP_FILE="${BACKUP_DIR}/bookstack_uploads_${TIMESTAMP}.tar.gz"
ENV_BACKUP_FILE="${BACKUP_DIR}/bookstack_env_${TIMESTAMP}.env.bak"
BUNDLE_ARCHIVE="${BACKUP_DIR}/bookstack_full_backup_${TIMESTAMP}.tar.gz"
CHECKSUM_FILE="${BACKUP_DIR}/bookstack_backup_${TIMESTAMP}.sha256"

# 1. Database Backup (utf8mb4, single-transaction for consistency)
echo "[1/4] Dumping MariaDB database '${DB_NAME}'..."
mariadb-dump \
    --single-transaction \
    --quick \
    --default-character-set=utf8mb4 \
    "${DB_NAME}" | gzip -9 > "${DB_BACKUP_FILE}"

# 2. Application Uploads & Storage Backup
echo "[2/4] Archiving BookStack uploaded media and attachments..."
tar -czf "${UPLOADS_BACKUP_FILE}" \
    -C "${APP_DIR}" \
    public/uploads \
    storage/uploads

# 3. Environment & Configuration Backup
echo "[3/4] Backing up .env configuration..."
cp "${APP_DIR}/.env" "${ENV_BACKUP_FILE}"

# 4. Generate SHA256 Checksums
echo "[4/4] Generating cryptographic SHA256 integrity checksums..."
cd "${BACKUP_DIR}"
sha256sum "bookstack_db_${TIMESTAMP}.sql.gz" "bookstack_uploads_${TIMESTAMP}.tar.gz" "bookstack_env_${TIMESTAMP}.env.bak" > "${CHECKSUM_FILE}"

echo "=============================================================="
echo " Backup Completed Successfully!"
echo "=============================================================="
echo " Database Dump : ${DB_BACKUP_FILE} ($(du -h "${DB_BACKUP_FILE}" | cut -f1))"
echo " Uploads Archive: ${UPLOADS_BACKUP_FILE} ($(du -h "${UPLOADS_BACKUP_FILE}" | cut -f1))"
echo " Config Backup : ${ENV_BACKUP_FILE}"
echo " Checksum File : ${CHECKSUM_FILE}"
echo "--------------------------------------------------------------"
echo " Integrity Checksum Verification:"
cat "${CHECKSUM_FILE}"
echo "=============================================================="
