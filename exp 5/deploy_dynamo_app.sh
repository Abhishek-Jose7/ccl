#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 5: Assignment 2 - Deploy DynamoDB NoSQL CRUD Application
# Institution: Fr. Conceicao Rodrigues College of Engineering (CRCE)
# ==============================================================================

set -euo pipefail

echo "=============================================================="
echo " Deploying Assignment 2: DynamoDB NoSQL CRUD Web Application"
echo " (5 Datatypes: String, Number, Boolean, List, Map)"
echo "=============================================================="

# 1. Install Node.js 20.x if not installed
if ! command -v node &> /dev/null; then
    echo "Installing Node.js 20.x..."
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
    apt-get install -y nodejs
fi

APP_DIR="/var/www/dynamodb-app"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}"
cd "${APP_DIR}"

# 2. Initialize Node project and install AWS SDK v3
echo "Installing Node.js dependencies (@aws-sdk/client-dynamodb, express)..."
npm init -y
npm install @aws-sdk/client-dynamodb @aws-sdk/util-dynamodb express body-parser

# 3. Create Express & DynamoDB Server Application
cat << 'EOSERVER' > server.js
const express = require('express');
const bodyParser = require('body-parser');
const { DynamoDBClient, PutItemCommand, GetItemCommand, UpdateItemCommand, DeleteItemCommand, ScanCommand } = require('@aws-sdk/client-dynamodb');
const { marshall, unmarshall } = require('@aws-sdk/util-dynamodb');

const app = express();
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));

const REGION = process.env.AWS_REGION || 'us-east-1';
const TABLE_NAME = 'CloudCourseCatalog';
const ddb = new DynamoDBClient({ region: REGION });

// Dashboard Route (READ / SCAN)
app.get('/', async (req, res) => {
    try {
        const data = await ddb.send(new ScanCommand({ TableName: TABLE_NAME }));
        const items = data.Items ? data.Items.map(item => unmarshall(item)) : [];
        res.send(`
<!DOCTYPE html>
<html>
<head>
    <title>Lab 5 - Assignment 2: DynamoDB NoSQL CRUD</title>
    <style>
        body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background: #0f172a; color: #f8fafc; margin: 0; padding: 24px; }
        .container { max-width: 1050px; margin: 0 auto; }
        h1 { color: #38bdf8; border-bottom: 2px solid #334155; padding-bottom: 12px; }
        .card { background: #1e293b; border-radius: 8px; padding: 20px; margin-bottom: 24px; border: 1px solid #334155; }
        .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
        input, select, textarea { width: 100%; padding: 10px; margin: 6px 0; background: #0f172a; border: 1px solid #475569; color: #fff; border-radius: 4px; box-sizing: border-box; }
        button { background: #0284c7; color: white; border: none; padding: 10px 18px; border-radius: 4px; cursor: pointer; font-weight: bold; margin-top: 8px; }
        button:hover { background: #0369a1; }
        .btn-delete { background: #dc2626; }
        .btn-delete:hover { background: #b91c1c; }
        table { width: 100%; border-collapse: collapse; margin-top: 16px; }
        th, td { border: 1px solid #334155; padding: 12px; text-align: left; }
        th { background: #334155; color: #38bdf8; }
        pre { background: #0f172a; padding: 10px; border-radius: 4px; overflow-x: auto; color: #a5f3fc; }
        .badge { display: inline-block; padding: 3px 8px; border-radius: 4px; font-size: 12px; font-weight: bold; background: #0369a1; margin-right: 4px; }
    </style>
</head>
<body>
<div class="container">
    <h1>⚡ Lab 5 (Assignment 2): AWS DynamoDB NoSQL Dashboard</h1>
    <p>Connected via <strong>EC2 IAM Role</strong> (Zero Hardcoded Keys) | Demonstrating <strong>ALL CRUD</strong> &amp; <strong>5 DynamoDB Datatypes</strong>.</p>
    
    <div class="card">
        <h3>➕ 1. CREATE New Item (5 Datatypes)</h3>
        <form method="POST" action="/create">
            <div class="grid">
                <div>
                    <label>ID (String [S] - Partition Key):</label>
                    <input type="text" name="id" value="COURSE-501" required>
                </div>
                <div>
                    <label>Category (String [S] - Sort Key):</label>
                    <input type="text" name="category" value="Cloud Computing" required>
                </div>
            </div>
            <div class="grid">
                <div>
                    <label>Course Title (String [S]):</label>
                    <input type="text" name="title" value="Advanced Cloud Architecture" required>
                </div>
                <div>
                    <label>Credits / Enrollment (Number [N]):</label>
                    <input type="number" name="credits" value="4" required>
                </div>
            </div>
            <div class="grid">
                <div>
                    <label>Is Active / Published (Boolean [BOOL]):</label>
                    <select name="isActive">
                        <option value="true">True (Active)</option>
                        <option value="false">False (Archived)</option>
                    </select>
                </div>
                <div>
                    <label>Tags (List [L] - comma separated):</label>
                    <input type="text" name="tags" value="AWS, DynamoDB, NoSQL, EC2">
                </div>
            </div>
            <label>Metadata Attributes (Map [M] - JSON):</label>
            <input type="text" name="metadataJson" value='{"department":"Computer","semester":5,"college":"CRCE"}'>
            <button type="submit">Create Record in DynamoDB</button>
        </form>
    </div>

    <div class="card">
        <h3>📋 2. READ &amp; SCAN DynamoDB Records (${items.length} Items Found)</h3>
        <table>
            <thead>
                <tr>
                    <th>ID [S]</th>
                    <th>Category [S]</th>
                    <th>Title [S]</th>
                    <th>Credits [N]</th>
                    <th>Active [BOOL]</th>
                    <th>Tags [L]</th>
                    <th>Metadata [M]</th>
                    <th>Actions (Update / Delete)</th>
                </tr>
            </thead>
            <tbody>
                ${items.map(item => `
                <tr>
                    <td><strong>${item.id}</strong></td>
                    <td>${item.category}</td>
                    <td>${item.title}</td>
                    <td>${item.credits}</td>
                    <td>${item.isActive ? '✅ TRUE' : '❌ FALSE'}</td>
                    <td>${(item.tags || []).map(t => `<span class="badge">${t}</span>`).join('')}</td>
                    <td><pre style="margin:0;padding:4px;font-size:11px;">${JSON.stringify(item.metadata, null, 2)}</pre></td>
                    <td>
                        <form method="POST" action="/update" style="display:inline;">
                            <input type="hidden" name="id" value="${item.id}">
                            <input type="hidden" name="category" value="${item.category}">
                            <input type="hidden" name="newCredits" value="${(item.credits || 0) + 1}">
                            <button type="submit" style="background:#f59e0b;padding:5px 10px;font-size:12px;">Update (+1 Credit)</button>
                        </form>
                        <form method="POST" action="/delete" style="display:inline;">
                            <input type="hidden" name="id" value="${item.id}">
                            <input type="hidden" name="category" value="${item.category}">
                            <button type="submit" class="btn-delete" style="padding:5px 10px;font-size:12px;">Delete</button>
                        </form>
                    </td>
                </tr>
                `).join('')}
            </tbody>
        </table>
    </div>
</div>
</body>
</html>
        `);
    } catch (err) {
        res.status(500).send(`<h2>DynamoDB Error: ${err.message}</h2><p>Make sure the IAM Role 'EC2-DynamoDB-Role' is attached to this EC2 instance.</p>`);
    }
});

// CREATE [C]
app.post('/create', async (req, res) => {
    try {
        const { id, category, title, credits, isActive, tags, metadataJson } = req.body;
        let metadata = {};
        try { metadata = JSON.parse(metadataJson); } catch (e) { metadata = { info: metadataJson }; }
        const item = {
            id: id,
            category: category,
            title: title,
            credits: Number(credits),
            isActive: isActive === 'true',
            tags: tags.split(',').map(s => s.trim()),
            metadata: metadata,
            createdAt: new Date().toISOString()
        };
        await ddb.send(new PutItemCommand({ TableName: TABLE_NAME, Item: marshall(item) }));
        res.redirect('/');
    } catch (err) {
        res.status(500).send("Create Error: " + err.message);
    }
});

// UPDATE [U]
app.post('/update', async (req, res) => {
    try {
        const { id, category, newCredits } = req.body;
        await ddb.send(new UpdateItemCommand({
            TableName: TABLE_NAME,
            Key: marshall({ id, category }),
            UpdateExpression: "SET credits = :c, updatedAt = :u",
            ExpressionAttributeValues: marshall({
                ":c": Number(newCredits),
                ":u": new Date().toISOString()
            })
        }));
        res.redirect('/');
    } catch (err) {
        res.status(500).send("Update Error: " + err.message);
    }
});

// DELETE [D]
app.post('/delete', async (req, res) => {
    try {
        const { id, category } = req.body;
        await ddb.send(new DeleteItemCommand({ TableName: TABLE_NAME, Key: marshall({ id, category }) }));
        res.redirect('/');
    } catch (err) {
        res.status(500).send("Delete Error: " + err.message);
    }
});

const PORT = 3000;
app.listen(PORT, '0.0.0.0', () => console.log('DynamoDB app running on port ' + PORT));
EOSERVER

# 4. Open UFW Port 3000
ufw allow 3000/tcp comment 'DynamoDB App' || true

# 5. Run via PM2 Process Manager for auto-restart
npm install -g pm2
pm2 delete dynamodb-app 2>/dev/null || true
pm2 start server.js --name dynamodb-app
pm2 save
pm2 startup systemd -u root --hp /root 2>/dev/null || true

PUBLIC_IP=$(curl -s -m 5 http://checkip.amazonaws.com || echo "127.0.0.1")
echo "=============================================================="
echo " DynamoDB Application Successfully Deployed!"
echo " Web Dashboard URL: http://${PUBLIC_IP}:3000"
echo "=============================================================="
