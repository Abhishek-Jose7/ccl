#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 4 - Exercise 15: Backup Restoration & Integrity Test
# Restores backup into an isolated test database and test directory for SS-11 proof
# Compatible with BookStack v26 Unified Entities Schema
# ==============================================================================

set -euo pipefail

BACKUP_DIR="/var/backups/bookstack"
TEST_DB="bookstack_restore_test"
TEST_RESTORE_DIR="/tmp/bookstack_restore_validation"

echo "=============================================================="
echo " Starting Isolated Backup Restoration & Verification Test"
echo " (Requirement 14 & Screenshot SS-11 Validation)"
echo "=============================================================="

# Find latest backup files
LATEST_DB_BACKUP=$(ls -t "${BACKUP_DIR}"/bookstack_db_*.sql.gz 2>/dev/null | head -n 1 || true)
LATEST_UPLOADS_BACKUP=$(ls -t "${BACKUP_DIR}"/bookstack_uploads_*.tar.gz 2>/dev/null | head -n 1 || true)
LATEST_CHECKSUM_FILE=$(ls -t "${BACKUP_DIR}"/bookstack_backup_*.sha256 2>/dev/null | head -n 1 || true)

if [[ -z "${LATEST_DB_BACKUP}" || -z "${LATEST_UPLOADS_BACKUP}" ]]; then
    echo "[ERROR] No backup files found in ${BACKUP_DIR}. Please run backup first."
    exit 1
fi

echo "[1/4] Verifying SHA256 Checksums of latest backup..."
cd "${BACKUP_DIR}"
sha256sum --check "${LATEST_CHECKSUM_FILE}"

echo "[2/4] Creating isolated temporary database '${TEST_DB}'..."
mariadb -u root -e "DROP DATABASE IF EXISTS \`${TEST_DB}\`; CREATE DATABASE \`${TEST_DB}\` DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

echo "[3/4] Restoring SQL dump into isolated test database..."
gunzip -c "${LATEST_DB_BACKUP}" | mariadb -u root "${TEST_DB}"

echo "[4/4] Extracting uploads archive to temporary location ${TEST_RESTORE_DIR}..."
rm -rf "${TEST_RESTORE_DIR}"
mkdir -p "${TEST_RESTORE_DIR}"
tar -xzf "${LATEST_UPLOADS_BACKUP}" -C "${TEST_RESTORE_DIR}"

echo ""
echo "=============================================================="
echo " RESTORATION DATA INTEGRITY VERIFICATION RESULTS"
echo "=============================================================="

echo ">> Core System Tables from '${TEST_DB}':"
mariadb -u root "${TEST_DB}" -e "
SELECT table_name AS Table_Name, table_rows AS Approx_Row_Count 
FROM information_schema.tables 
WHERE table_schema = '${TEST_DB}' 
  AND table_name IN ('entities', 'users', 'roles', 'settings', 'migrations', 'activities');
"

echo ""
echo ">> BookStack Entities Breakdown (Shelves, Books, Chapters, Pages):"
mariadb -u root "${TEST_DB}" -e "
SELECT type AS Entity_Type, COUNT(*) AS Total_Count 
FROM entities 
GROUP BY type;
"

echo ""
echo ">> Representative Records Sample (Restored Entities):"
mariadb -u root "${TEST_DB}" -e "
SELECT id, type, name, slug, created_at FROM entities ORDER BY id ASC LIMIT 6;
"

echo ""
echo ">> Restored Uploads & Assets Sample:"
ls -la "${TEST_RESTORE_DIR}/public/uploads" || ls -la "${TEST_RESTORE_DIR}"

echo ""
echo "=============================================================="
echo " Cleaning up isolated test artifacts..."
mariadb -u root -e "DROP DATABASE \`${TEST_DB}\`;"
rm -rf "${TEST_RESTORE_DIR}"
echo "[SUCCESS] Temporary database '${TEST_DB}' dropped."
echo "[SUCCESS] Temporary extraction directory '${TEST_RESTORE_DIR}' removed."
echo "=============================================================="
echo " Backup and Restore Validation PASSED cleanly with 100% integrity!"
echo "=============================================================="
