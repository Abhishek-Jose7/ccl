# Cloud Computing Lab 5 — Technical Report
## Assignment 2: Implement the Opposite Database Paradigm (AWS DynamoDB NoSQL)

**Student Name:** [Your Name] | **Roll No / UID:** [Your Roll No]  
**Institution:** Department of Computer Engineering, Fr. Conceicao Rodrigues College of Engineering (CRCE)  
**Academic Year:** 2026–2027 (Semester V)  

---

### 1. Executive Summary & Architecture
In accordance with Assignment 2 requirements, a fully managed NoSQL solution (**Amazon DynamoDB**) was implemented to demonstrate the non-relational database paradigm. A responsive Node.js web application was deployed on the existing EC2 instance, connecting securely to DynamoDB via an **EC2 IAM Role (`EC2-DynamoDB-Role`)** with zero hardcoded credentials.

```mermaid
flowchart LR
    Client([Browser / User]) -->|HTTP :3000| EC2["EC2 Instance (Node.js App)\nIAM Role: EC2-DynamoDB-Role"]
    EC2 -->|"AWS SDK v3 (IAM STS Tokens)\nScan, PutItem, UpdateItem, DeleteItem"| DDB[("AWS DynamoDB Table\n(CloudCourseCatalog)\nPartition Key: id [S]\nSort Key: category [S]")]
```

---

### 2. Mandatory Datatype Proof (5 Distinct DynamoDB Types)
The table **`CloudCourseCatalog`** stores complex course metadata demonstrating **5 distinct DynamoDB attribute types**:

```json
{
  "id": { "S": "COURSE-501" },
  "category": { "S": "Cloud Computing" },
  "title": { "S": "Advanced Cloud Architecture & NoSQL Engineering" },
  "credits": { "N": "4" },
  "isActive": { "BOOL": true },
  "tags": {
    "L": [
      { "S": "AWS" },
      { "S": "DynamoDB" },
      { "S": "NoSQL" },
      { "S": "EC2" }
    ]
  },
  "metadata": {
    "M": {
      "college": { "S": "CRCE" },
      "semester": { "N": "5" },
      "department": { "S": "Computer Engineering" }
    }
  },
  "createdAt": { "S": "2026-08-25T01:10:00Z" }
}
```

#### Datatype Mapping Table:
| DynamoDB Type Code | Attribute Name | Sample Value | Description |
| :--- | :--- | :--- | :--- |
| **`String (S)`** | `id`, `category`, `title` | `"COURSE-501"` | Primary partition/sort keys and textual descriptors. |
| **`Number (N)`** | `credits` | `4` | Numeric credit value supporting atomic mathematical increments. |
| **`Boolean (BOOL)`** | `isActive` | `true` | Boolean flag representing publication status. |
| **`List (L)`** | `tags` | `["AWS", "DynamoDB", "NoSQL"]` | Ordered collection of course tags. |
| **`Map (M)`** | `metadata` | `{"college": "CRCE", "semester": 5}` | Nested key-value dictionary for institutional hierarchy. |

---

### 3. Verification of ALL CRUD Operations via Web Dashboard

| CRUD Operation | Method / Command | Action Executed via EC2 Web UI | Result in AWS DynamoDB Table |
| :--- | :--- | :--- | :--- |
| **CREATE [C]** | `POST /create` (`PutItemCommand`) | Submitted new course `COURSE-501` with all 5 datatypes. | Item persisted in DynamoDB and rendered in UI table. |
| **READ [R]** | `GET /` (`ScanCommand`) | Retrieved all items and unmarshalled DynamoDB attributes. | Items rendered in HTML table with active tag badges. |
| **UPDATE [U]** | `POST /update` (`UpdateItemCommand`) | Clicked *"Update (+1 Credit)"* on course record. | Atomic update expression `SET credits = :c` executed. |
| **DELETE [D]** | `POST /delete` (`DeleteItemCommand`) | Clicked *"Delete"* on course record. | Item removed from DynamoDB table immediately. |

---

### 4. Security & Compliance
- **Zero Hardcoded Secrets:** No AWS Access Keys (`AKIA...`) or Secret Keys are embedded in code or configuration files.
- **IAM Instance Profile:** The application automatically assumes temporary credentials from the EC2 instance metadata service (IMDSv2) via `EC2-DynamoDB-Role`.
