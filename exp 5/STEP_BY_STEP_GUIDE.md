# Cloud Computing Lab 5 — Comprehensive Step-by-Step Guide
## Assignment 1 (RDS MariaDB/MySQL Migration) & Assignment 2 (DynamoDB NoSQL with 5 Datatypes)

---

# 📌 OVERVIEW OF LAB 5

| Assignment | Target Database Type | Description & Requirements |
| :--- | :--- | :--- |
| **Assignment 1** | **AWS RDS (SQL - MariaDB/MySQL)** | Connect your running Lab 4 EC2 BookStack app to a real Amazon RDS instance, migrate data, demonstrate **ALL CRUD** (Create, Read, Update, Delete), and prove **Security Group isolation** (`EC2-SG` to `RDS-SG` on port 3306). |
| **Assignment 2** | **AWS DynamoDB (NoSQL)** | Deploy the opposite DB type (NoSQL), attach **IAM Role** to EC2 (no hardcoded keys), create table with **5 datatypes** (`String`, `Number`, `Boolean`, `List`, `Map`), and demonstrate **ALL CRUD** with a live web UI & API. |

---

# 🚀 PART 1: ASSIGNMENT 1 (Connect EC2 BookStack to AWS RDS MariaDB)

### Step 1.1: Create Amazon RDS MariaDB on AWS Console
1. Open the **AWS Console** > Search for **RDS** > Click **Create database**.
2. **Choose a database creation method:** Standard create.
3. **Engine options:** **MariaDB** (or MySQL).
4. **Templates:** **Free Tier**.
5. **Settings:**
   - **DB instance identifier:** `bookstack-db`
   - **Master username:** `admin`
   - **Master password:** `SecureLab5Passw0rd!` (re-enter to confirm).
6. **Instance configuration:** `db.t3.micro` or `db.t4g.micro`.
7. **Connectivity:**
   - **Public access:** **No** (Secure private database).
   - **VPC security group:** Choose **Create new** (Name: `rds-bookstack-sg`) OR select existing.
8. **Additional configuration (Crucial):**
   - **Initial database name:** `bookstack`
9. Click **Create database** (Takes ~5–8 minutes to provision).

---

### Step 1.2: Configure RDS Security Group (Inbound Rule)
1. In the RDS Console, click on `bookstack-db` once it becomes **Available**.
2. Under **Connectivity & security**, click on the **VPC security groups** link (`rds-bookstack-sg`).
3. Click **Edit inbound rules**:
   - **Type:** `MYSQL/Aurora` (Port `3306`)
   - **Source:** Select **Custom** > Choose your EC2 Security Group ID (`sg-0edfd794aa1c79c95`).
   - *Delete any `0.0.0.0/0` rule so only your EC2 instance can access RDS.*
4. Click **Save rules**.
5. Copy your **RDS Endpoint** (e.g. `bookstack-db.c12345678.us-east-1.rds.amazonaws.com`).

---

### Step 1.3: Run the Automated RDS Migration Script on EC2
In your EC2 SSH terminal, run:

```bash
cd ~
cat << 'EOF' > migrate_to_rds.sh
#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================="
echo " Cloud Computing Lab 5: Assignment 1 - RDS MariaDB Migration"
echo "=============================================================="

read -p "Enter your RDS Endpoint DNS (e.g. bookstack-db.cxxx.rds.amazonaws.com): " RDS_ENDPOINT
RDS_USER="admin"
RDS_PASS="SecureLab5Passw0rd!"
RDS_DB="bookstack"

echo "[1/4] Dumping Lab 4 local MariaDB data..."
mariadb-dump --single-transaction --quick --default-character-set=utf8mb4 bookstack > /tmp/lab4_dump.sql

echo "[2/4] Importing data into Amazon RDS MariaDB (${RDS_ENDPOINT})..."
mariadb -h "${RDS_ENDPOINT}" -u "${RDS_USER}" -p"${RDS_PASS}" "${RDS_DB}" < /tmp/lab4_dump.sql

echo "[3/4] Updating BookStack .env to connect to Amazon RDS..."
sed -i "s|DB_HOST=.*|DB_HOST=${RDS_ENDPOINT}|g" /var/www/bookstack/.env
sed -i "s|DB_USERNAME=.*|DB_USERNAME=${RDS_USER}|g" /var/www/bookstack/.env
sed -i "s|DB_PASSWORD=.*|DB_PASSWORD=${RDS_PASS}|g" /var/www/bookstack/.env

echo "[4/4] Clearing cache and restarting PHP-FPM..."
cd /var/www/bookstack
sudo -u www-data php artisan config:clear
sudo -u www-data php artisan cache:clear
systemctl restart php*-fpm

echo "=============================================================="
echo " RDS Migration Complete! BookStack is now using Amazon RDS!"
echo "=============================================================="
EOF
sudo bash migrate_to_rds.sh
```

---

### Step 1.4: Demonstrate ALL CRUD on BookStack (Assignment 1 Evidence)
Open `http://<EC2-PUBLIC-IP>` in your browser and perform the 4 CRUD actions:

1. **CREATE (C):** Click **Shelves** > Click **"Create New Book"** (Title: `Lab 5 RDS Verification Book`). Add a new page inside it (Title: `CRUD Test Page`).
2. **READ (R):** Open and read the newly created Book and Page in your browser.
3. **UPDATE (U):** Click **"Edit"** on the page, change the title to `CRUD Test Page - Updated via RDS`, and click **Save**.
4. **DELETE (D):** Click **"Delete"** on the page or book, confirm deletion.

📸 **Screenshots to capture for Assignment 1:**
1. AWS Console showing **RDS database `bookstack-db`** status: `Available`.
2. RDS Security Group inbound rule showing **Source: `sg-0edfd794aa1c79c95` (EC2-SG)**.
3. BookStack Web UI showing the **Created / Updated / Deleted** entity backed by Amazon RDS.

---

# ⚡ PART 2: ASSIGNMENT 2 (Implement NoSQL DynamoDB with 5 Datatypes + ALL CRUD)

Since Lab 4 used SQL (MariaDB), **Assignment 2 requires AWS NoSQL (DynamoDB)**.

---

### Step 2.1: Attach IAM Role to EC2 for DynamoDB Access
1. Go to **AWS Console** > **IAM** > **Roles** > Click **Create role**.
2. **Trusted entity type:** AWS service > Use case: **EC2** > Click **Next**.
3. **Permissions policies:** Search for **`AmazonDynamoDBFullAccess`** and check the box.
4. **Role name:** `EC2-DynamoDB-Role` > Click **Create role**.
5. Go to **EC2 Console** > **Instances** > Select your BookStack EC2 instance.
6. Click **Actions** > **Security** > **Modify IAM role**.
7. Select **`EC2-DynamoDB-Role`** and click **Update IAM role**.
*(No AWS Access Keys are needed in the code!)*

---

### Step 2.2: Create the DynamoDB Table on AWS
1. In AWS Console search bar, type **DynamoDB** and click **Tables** > **Create table**.
2. **Table name:** `CloudCourseCatalog`
3. **Partition key:** `id` (Type: **String**)
4. **Sort key:** `category` (Type: **String**)
5. **Table class:** DynamoDB Standard.
6. Click **Create table** (Creates in ~10 seconds).

---

### Step 2.3: Deploy the Interactive DynamoDB CRUD Application on EC2
We have built a web application that runs directly on your EC2 instance (`http://<EC2-PUBLIC-IP>:3000` or `/dynamodb`), displaying a live dashboard with **ALL CRUD operations** and demonstrating all **5 DynamoDB Datatypes**:
1. `String (S)`: Item title & author
2. `Number (N)`: Version & student enrollment count
3. `Boolean (BOOL)`: `is_active` / `is_published`
4. `List (L)`: `tags` (e.g. `["AWS", "Cloud", "NoSQL", "DynamoDB"]`)
5. `Map (M)`: `metadata` (e.g. `{"college": "CRCE", "semester": 5, "department": "Computer"}`)

#### Run this 1 command on EC2 to install and start the DynamoDB App:
```bash
cd ~
cat << 'EOF' > deploy_dynamo_app.sh
#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================="
echo " Deploying Assignment 2: DynamoDB NoSQL CRUD Web Application"
echo "=============================================================="

# Install Node.js
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs

APP_DIR="/var/www/dynamodb-app"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}"
cd "${APP_DIR}"

# Initialize Node project
npm init -y
npm install @aws-sdk/client-dynamodb @aws-sdk/util-dynamodb express body-parser

# Create Server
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

// Serve HTML Dashboard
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
        .container { max-width: 1000px; margin: 0 auto; }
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

# Configure UFW and Security Group for Port 3000
ufw allow 3000/tcp comment 'DynamoDB App' || true

# Start application via PM2 or systemd
npm install -g pm2
pm2 delete dynamodb-app || true
pm2 start server.js --name dynamodb-app
pm2 save
pm2 startup systemd -u root --hp /root || true

echo "=============================================================="
echo " DynamoDB Application Running at: http://$(curl -s http://checkip.amazonaws.com):3000"
echo "=============================================================="
EOF
sudo bash deploy_dynamo_app.sh
```

---

### Step 2.4: Demonstrate ALL CRUD & 5 Datatypes
1. In your Security Group in AWS Console, add an inbound rule for **Custom TCP Port `3000`** (Source: `0.0.0.0/0`).
2. Open your browser to:
   ```
   http://54.162.127.99:3000
   ```
3. You will see the **AWS DynamoDB NoSQL Dashboard**:
   - **CREATE:** Click **"Create Record in DynamoDB"** (creates item with all 5 datatypes).
   - **READ:** See the record rendered in the table with tags, booleans, maps, and numbers.
   - **UPDATE:** Click **"Update (+1 Credit)"** (updates number attribute live).
   - **DELETE:** Click **"Delete"** (deletes record live from DynamoDB).

📸 **Screenshots to capture for Assignment 2:**
1. AWS Console showing **DynamoDB table `CloudCourseCatalog`** and **Items view** showing all 5 datatypes (`S`, `N`, `BOOL`, `L`, `M`).
2. AWS Console showing **IAM Role `EC2-DynamoDB-Role`** attached to the EC2 instance.
3. Web Browser showing the **DynamoDB Dashboard** running on port 3000 with CRUD actions.
