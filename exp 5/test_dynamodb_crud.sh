#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 5: Assignment 2 - Automated DynamoDB CLI CRUD Verification
# Demonstrates 5 Datatypes: String (S), Number (N), Boolean (BOOL), List (L), Map (M)
# ==============================================================================

set -euo pipefail

TABLE_NAME="CloudCourseCatalog"
REGION="${AWS_REGION:-us-east-1}"

echo "=============================================================="
echo " Starting Automated DynamoDB CRUD & 5-Datatype Verification"
echo " Target Table: ${TABLE_NAME} (Region: ${REGION})"
echo "=============================================================="

# 1. CREATE [C] (Demonstrating all 5 Datatypes)
echo ""
echo "[1/4] CREATE (PutItem): Inserting item with 5 distinct datatypes..."
aws dynamodb put-item \
    --region "${REGION}" \
    --table-name "${TABLE_NAME}" \
    --item '{
        "id": {"S": "CLI-TEST-101"},
        "category": {"S": "Cloud Architecture"},
        "title": {"S": "Serverless & Microservices on AWS"},
        "credits": {"N": "5"},
        "isActive": {"BOOL": true},
        "tags": {"L": [{"S": "AWS"}, {"S": "DynamoDB"}, {"S": "Serverless"}, {"S": "NoSQL"}]},
        "metadata": {"M": {
            "department": {"S": "Computer Engineering"},
            "semester": {"N": "5"},
            "college": {"S": "CRCE Mumbai"}
        }},
        "createdAt": {"S": "2026-08-25T01:00:00Z"}
    }'
echo ">> Item inserted successfully."

# 2. READ [R] (GetItem)
echo ""
echo "[2/4] READ (GetItem): Querying inserted record from DynamoDB..."
aws dynamodb get-item \
    --region "${REGION}" \
    --table-name "${TABLE_NAME}" \
    --key '{"id": {"S": "CLI-TEST-101"}, "category": {"S": "Cloud Architecture"}}' \
    --output json

# 3. UPDATE [U] (UpdateItem)
echo ""
echo "[3/4] UPDATE (UpdateItem): Updating credits from 5 to 6..."
aws dynamodb update-item \
    --region "${REGION}" \
    --table-name "${TABLE_NAME}" \
    --key '{"id": {"S": "CLI-TEST-101"}, "category": {"S": "Cloud Architecture"}}' \
    --update-expression "SET credits = :c, isUpdated = :u" \
    --expression-attribute-values '{":c": {"N": "6"}, ":u": {"BOOL": true}}' \
    --return-values ALL_NEW \
    --output json

# 4. DELETE [D] (DeleteItem)
echo ""
echo "[4/4] DELETE (DeleteItem): Deleting test record..."
aws dynamodb delete-item \
    --region "${REGION}" \
    --table-name "${TABLE_NAME}" \
    --key '{"id": {"S": "CLI-TEST-101"}, "category": {"S": "Cloud Architecture"}}'
echo ">> Item deleted successfully."

echo ""
echo "=============================================================="
echo " ALL CRUD OPERATIONS & 5-DATATYPE PROOF COMPLETED!"
echo "=============================================================="
