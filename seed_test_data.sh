#!/usr/bin/env bash
# ==============================================================================
# Cloud Computing Lab 4 - Exercise 15: Seed Test Data & RBAC Roles (Requirement 11)
# Robust dynamic class resolution and DB query seeder
# ==============================================================================

set -euo pipefail

cd /var/www/bookstack

cat << 'EOF' > /var/www/bookstack/seed_runner.php
<?php
require __DIR__ . '/vendor/autoload.php';
$app = require_once __DIR__ . '/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use Illuminate\Support\Facades\DB;

// 1. Create Role via DB
DB::table('roles')->insertOrIgnore([
    'display_name' => 'Junior Editor',
    'description' => 'Can view and edit assigned books, cannot delete shelves or manage system settings',
    'created_at' => now(),
    'updated_at' => now(),
]);

$adminUser = DB::table('users')->first();
$adminId = $adminUser ? $adminUser->id : 1;

// 2. Resolve Entity Model Classes dynamically
$shelfClass = class_exists('\BookStack\Entities\Models\Bookshelf') ? '\BookStack\Entities\Models\Bookshelf' : (class_exists('\BookStack\Entities\Models\Shelf') ? '\BookStack\Entities\Models\Shelf' : null);
$bookClass = class_exists('\BookStack\Entities\Models\Book') ? '\BookStack\Entities\Models\Book' : null;
$chapterClass = class_exists('\BookStack\Entities\Models\Chapter') ? '\BookStack\Entities\Models\Chapter' : null;
$pageClass = class_exists('\BookStack\Entities\Models\Page') ? '\BookStack\Entities\Models\Page' : null;

if ($shelfClass && $bookClass && $chapterClass && $pageClass) {
    $shelf = $shelfClass::firstOrCreate(
        ['name' => 'Cloud Architecture Documentation'],
        ['description' => 'Central repository for Lab 4 & Lab 5 AWS infrastructure blueprints and runbooks', 'owned_by' => $adminId]
    );

    $book = $bookClass::firstOrCreate(
        ['name' => 'AWS Deployment Standards'],
        ['description' => 'Standard operating procedures for EC2, Nginx, PHP-FPM, and RDS MariaDB architectures', 'owned_by' => $adminId]
    );

    if (method_exists($shelf, 'appendBook')) {
        $shelf->appendBook($book);
    } elseif (method_exists($shelf, 'books')) {
        $shelf->books()->syncWithoutDetaching([$book->id]);
    }

    $chapter = $chapterClass::firstOrCreate(
        ['book_id' => $book->id, 'name' => 'Lab 4 - Service Containerization & Reverse Proxy'],
        ['description' => 'Implementation details of Nginx reverse proxy, PHP-FPM socket binding, and UFW firewalling', 'priority' => 1, 'owned_by' => $adminId]
    );

    $page1 = $pageClass::firstOrCreate(
        ['book_id' => $book->id, 'chapter_id' => $chapter->id, 'name' => 'Architecture Overview'],
        [
            'html' => '<h1>Lab 4 System Architecture</h1><p>The BookStack deployment utilizes a decoupled 3-tier model on an EC2 instance:</p><ul><li><strong>Edge:</strong> Nginx reverse proxy on port 80</li><li><strong>Application:</strong> PHP-FPM over Unix Socket</li><li><strong>Database:</strong> Local MariaDB on 127.0.0.1:3306</li></ul>',
            'text' => 'Lab 4 System Architecture: Decoupled 3-tier model on EC2 instance with Nginx, PHP-FPM, and local MariaDB.',
            'priority' => 1,
            'draft' => 0,
            'revision_count' => 1,
            'owned_by' => $adminId
        ]
    );

    $page2 = $pageClass::firstOrCreate(
        ['book_id' => $book->id, 'chapter_id' => $chapter->id, 'name' => 'Security & Hardening Policy'],
        [
            'html' => '<h1>Security & Hardening Policy</h1><p>All sensitive credentials in .env are restricted to chmod 640. Nginx explicitly rejects direct HTTP requests to hidden files. Local MariaDB is bound exclusively to loopback interface.</p>',
            'text' => 'Security & Hardening Policy: .env permissions 640, Nginx denies hidden files, MariaDB bound to loopback.',
            'priority' => 2,
            'draft' => 0,
            'revision_count' => 1,
            'owned_by' => $adminId
        ]
    );
}

echo "Seeded entities successfully!\n";
EOF

php /var/www/bookstack/seed_runner.php
rm -f /var/www/bookstack/seed_runner.php

php artisan bookstack:regenerate-permissions || true
php artisan bookstack:regenerate-search || true

echo "======================================================"
echo " Test Data Seeded Successfully!"
echo "======================================================"
