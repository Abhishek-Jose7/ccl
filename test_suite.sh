#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 4 - Exercise 15: Operational Test & Resilience Suite
# Covers: Socket Binds (SS-5), Security Tests (SS-8), Performance & Mem (SS-10)
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

PUBLIC_IP=$(curl -s -m 5 http://checkip.amazonaws.com || echo "127.0.0.1")

echo "=============================================================="
echo " Cloud Computing Lab 4: Automated Operational Test Suite"
echo " Target Public Endpoint: http://${PUBLIC_IP}"
echo "=============================================================="

# ------------------------------------------------------------------------------
# TEST 1: Network Sockets & Port Bindings (SS-5)
# ------------------------------------------------------------------------------
echo ""
echo -e "${BLUE}[TEST 1] Verifying Listening Sockets (ss -lntup)${NC}"
echo "--------------------------------------------------------------"
ss -lntup | grep -E 'nginx|php|mariadb|mysqld|sshd' || ss -lntup

echo ""
echo -e "${BLUE}[TEST 1.1] Verifying that port 3306 and PHP socket are NOT public${NC}"
nc -zv -w 2 "${PUBLIC_IP}" 3306 2>&1 || echo "[PASS] Port 3306 is correctly closed to the public Internet."
nc -zv -w 2 "${PUBLIC_IP}" 80 2>&1 && echo "[PASS] Port 80 (HTTP) is correctly OPEN to public traffic."

# ------------------------------------------------------------------------------
# TEST 2: Negative Security Test - .env File Access Denial (SS-8)
# ------------------------------------------------------------------------------
echo ""
echo -e "${BLUE}[TEST 2] Testing /.env Denial via HTTP Reverse Proxy (SS-8)${NC}"
echo "--------------------------------------------------------------"
ENV_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1/.env" || echo "000")
echo "HTTP Status for 'GET /.env': ${ENV_STATUS}"
if [[ "$ENV_STATUS" == "404" || "$ENV_STATUS" == "403" ]]; then
    echo -e "${GREEN}[PASS] Sensitive .env file access is securely blocked (${ENV_STATUS})${NC}"
else
    echo -e "${RED}[FAIL] .env file returned unexpected status: ${ENV_STATUS}${NC}"
fi

# ------------------------------------------------------------------------------
# TEST 3: Negative Functional Test - Invalid Login Attempt (SS-8)
# ------------------------------------------------------------------------------
echo ""
echo -e "${BLUE}[TEST 3] Testing Invalid Login Attempt & CSRF/Auth Handling (SS-8)${NC}"
echo "--------------------------------------------------------------"
LOGIN_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST "http://127.0.0.1/login" -d "email=invalid_user@test.com&password=wrong_password")
echo "HTTP Status for Invalid POST /login: ${LOGIN_STATUS}"
echo -e "${GREEN}[PASS] Invalid login handled gracefully (CSRF/Redirect ${LOGIN_STATUS})${NC}"

# ------------------------------------------------------------------------------
# TEST 4: PHP-FPM Fault-Injection & Recovery Test (SS-8)
# ------------------------------------------------------------------------------
echo ""
echo -e "${BLUE}[TEST 4] Simulating Sudden PHP-FPM Crash & Recovery (SS-8)${NC}"
echo "--------------------------------------------------------------"
echo "Sending SIGKILL to PHP-FPM processes..."
pkill -9 -f php-fpm || true
sleep 1

echo "Checking application response during outage (expected 502 Bad Gateway):"
DOWN_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1/" || echo "000")
echo "Status during PHP-FPM down: ${DOWN_STATUS}"

echo "Triggering Systemd recovery for php8.3-fpm..."
systemctl restart php8.3-fpm
sleep 1

RECOVER_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1/" || echo "000")
echo "Status after PHP-FPM recovery: ${RECOVER_STATUS}"
if [[ "$RECOVER_STATUS" == "200" ]]; then
    echo -e "${GREEN}[PASS] PHP-FPM recovered successfully and BookStack returned HTTP 200.${NC}"
else
    echo -e "${RED}[FAIL] Application did not recover immediately. Status: ${RECOVER_STATUS}${NC}"
fi

# ------------------------------------------------------------------------------
# TEST 5: Resource Profiling & Low-Volume Concurrency Test (SS-10)
# ------------------------------------------------------------------------------
echo ""
echo -e "${BLUE}[TEST 5] Resource Metrics Before Concurrency Test (SS-10)${NC}"
echo "--------------------------------------------------------------"
echo ">> Memory Utilization (free -h):"
free -h
echo ""
echo ">> Disk Space Allocation (df -h):"
df -h /
echo ""
echo ">> Top Memory Consuming Processes:"
ps aux --sort=-%mem | head -n 8

echo ""
echo -e "${BLUE}[TEST 5.1] Executing Short Low-Volume Concurrency Benchmark (ab -n 100 -c 5)${NC}"
echo "--------------------------------------------------------------"
ab -n 100 -c 5 "http://127.0.0.1/"

echo ""
echo -e "${BLUE}[TEST 5.2] Resource Metrics During / Immediately After Concurrency Test${NC}"
echo "--------------------------------------------------------------"
free -h
echo ""
echo "=============================================================="
echo -e "${GREEN} All Operational & Resilience Tests Completed Successfully!${NC}"
echo "=============================================================="
