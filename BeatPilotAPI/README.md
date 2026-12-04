# BeatPilotAPI

**Enterprise Multi-Tenant Field Sales & Booking Engine**

`BeatPilotAPI` is the core backend service powering the BeatPilot platform. Built on Laravel 13 (supporting PHP 8.3 through 8.5+), it provides a high-throughput REST API for offline mobile synchronization, multi-tenant isolation, automated financial year database partitioning, and a Filament-powered administrative portal.

---

## 🛠️ Tech Stack & Dependencies

- **Framework:** Laravel 13 (PHP 8.3 - 8.5+)
- **Web Server:** Apache (mod_rewrite / FastCGI / LiteSpeed) or Nginx
- **Administration Panel:** Filament v5 (Super Admin & Vendor Head Office)
- **Authentication:** Laravel Sanctum (Scoped Bearer Tokens, 30-day mobile lifetimes)
- **Database:** MySQL 8 (Master Catalog Database + Dynamic Financial Year Databases)
- **Push Dispatch:** Firebase Cloud Messaging (FCM HTTP v1 / Legacy fallback)
- **Security:** Day-Zero Security Hardened, Rate Limiting, HTTP Security Headers, DPDP Act 2023 Compliant

---

## 🏛️ Multi-Database Architecture

BeatPilot splits data across two distinct MySQL database scopes to guarantee speed, audit compliance, and infinite scale without data bloat:

```
[ beatpilot_master ]
  ├── tenants (Vendors)
  ├── users (Super Admin, Admins, Managers, Executives)
  ├── devices (Device identifiers, FCM push tokens, platforms)
  ├── beats, areas, parties (Retailer master hierarchy)
  ├── products (Catalog items, prices, immutable lock status)
  ├── fy_databases (Routing directory of all financial years)
  ├── daily_summaries (Aggregated vendor metrics)
  └── audit_logs (Security & compliance trail)

[ beatpilot_fy_YYYY_YY ] (e.g. beatbook_fy_2026_27)
  ├── bookings (Sales orders, sequential numbers, total values)
  ├── booking_items (Line items, quantities, snapshot prices)
  ├── booking_events (Immutable state transitions: created, edited, processed, cancelled)
  ├── booking_counters (SELECT FOR UPDATE sequential number allocators)
  └── sync_operations (Idempotency cache for offline replay protection)
```

---

## 🔌 API Endpoints Summary

All mobile endpoints are versioned under `/api/v1/`:

| Endpoint | Method | Role | Description |
|---|---|---|---|
| `/api/v1/auth/login` | `POST` | Public | Authenticates username + MPIN/password. Throttled at **2 attempts/min** (`auth-verify`) + **3-strike lockout** (15 min + 5 min escalation). |
| `/api/v1/auth/set-mpin` | `POST` | Public | First-time MPIN setup only (blocks overwrite if MPIN exists; verifies password if configured; 2/min throttle). |
| `/api/v1/auth/logout` | `POST` | Authenticated | Revokes the current Sanctum token. |
| `/api/v1/me` | `GET` | Authenticated | Retrieves current profile, vendor details, and role permissions. |
| `/api/v1/me/password` | `POST` | Authenticated | Updates password (verifies current password; 2/min throttle + lockout). |
| `/api/v1/me/mpin` | `POST` | Authenticated | Sets or updates 6-digit MPIN (verifies current MPIN/password; 2/min throttle + lockout). |
| `/api/v1/devices` | `POST` | Authenticated | Registers or refreshes the mobile device's FCM push token. |
| `/api/v1/devices/heartbeat`| `POST` | Authenticated | Telemetry heartbeat reporting pending outbox ops and battery/app version. |
| `/api/v1/sync/master` | `GET` | Authenticated | Pulls active beats, areas, parties, products, and tenant `data_epoch` for offline cache sync. |
| `/api/v1/sync/push` | `POST` | Executive / Mgr | Idempotent batch ingestion for offline created, edited, or cancelled orders (`active` bookings only). |
| `/api/v1/sync/quarantine-rescue` | `POST` | Device-Verified | Rescues offline `booking.create` ops captured before executive deactivation into `quarantined` status (`403 TENANT_INACTIVE` if vendor removed, `409 USER_STILL_ACTIVE` if active). |
| `/api/v1/sync/bookings` | `GET` | Executive / Mgr | Pulls active bookings and events filtered by tenant and active FY. |
| `/api/v1/bookings/quarantined` | `GET` | Admin / Manager | Lists offline orders rescued into Admin quarantine review. |
| `/api/v1/bookings/{id}/approve-quarantine` | `POST` | Admin / Manager | Approves a quarantined order into `active` status and updates daily summaries. |
| `/api/v1/bookings/{id}/discard-quarantine` | `POST` | Admin / Manager | Permanently discards a quarantined order as `cancelled`. |
| `/api/v1/master/executives/{id}/force-logout` | `POST` | Admin / Manager | Revokes all active Sanctum tokens and sets `force_logout_at` for an executive. |
| `/api/v1/master/force-logout-all` | `POST` | Admin | Revokes active sessions for all staff/admins in the tenant (excluding caller). |
| `/api/v1/dashboard/summary`| `GET` | Manager / Admin | Real-time sales metrics, order count, and top beats. |
| `/api/v1/dashboard/overview`| `GET` | Authenticated | Unified Today/Week/Month trend charts, Today's Orders, Top Items & Top Retailers (scoped by role & tenant). |
| `/api/v1/master/beats/bulk-upload` | `POST` | Manager / Admin | Bulk CSV/JSON import for Route Beats & Sub-Areas (formula-injection hardened). |
| `/api/v1/master/products/bulk-upload` | `POST` | Manager / Admin | Bulk CSV/JSON import for Product Catalog items. |
| `/api/v1/master/parties/bulk-upload` | `POST` | Manager / Admin | Bulk CSV/JSON import for Retailers/Parties (auto-creates missing beats & areas). |
| `/api/v1/master/executives/bulk-upload` | `POST` | Manager / Admin | Bulk CSV/JSON registration for field booking executives. |
| `/api/v1/reports/export` | `POST` | Manager / Admin | Generates signed Excel/PDF exports with BOLA/IDOR protection. |
| `/privacy-policy` | `GET` | Public Web | Branded DPDP Act (2023) and Google Play compliant privacy policy. |
| `/api/v1/privacy-policy`| `GET` | Public API | Machine-readable JSON privacy disclosures. |
| `/api/v1/me/export-data` | `GET` | Authenticated | DPDP Section 11 personal data portability archive. |
| `/api/v1/me/account` | `DELETE`| Authenticated | DPDP Section 12 & Play Store account deletion (2/min throttle + password & lockout verification). |

---

## ⚡ Artisan Maintenance Commands

All maintenance and routine tasks can be invoked using the `beatpilot:*` namespace (with legacy `beatbook:*` aliases supported):

```bash
# 1. Take compressed mysqldump backup of master and all active FY databases
php artisan beatpilot:backup --db=all

# 2. Run migrations across all registered financial year databases
php artisan beatpilot:fy:migrate --all

# 3. Register or update a financial year routing entry
php artisan beatpilot:fy:register 2026-27 fy_2026_27 beatbook_fy_2026_27 2026-04-01 2027-03-31 open

# 4. Execute financial year close checklist and lock database to readonly
php artisan beatpilot:fy:close 2026-27 --force

# 5. Check database storage footprint and record metrics in settings
php artisan beatpilot:db-size-check

# 6. Reconcile daily summary tables against raw FY booking data
php artisan beatpilot:summary:reconcile

# 7. Prune sync logs older than retention period (default: 14 days)
php artisan beatpilot:purge-sync-logs --days=14

# 8. Truncate operational & master tables while keeping user accounts + bumping data_epoch
php artisan beatpilot:truncate-data --keep-users --force-logout --force

# 9. Force logout a single user, a specific tenant, or all non-super-admin users
php artisan beatpilot:force-logout --user=<id>
php artisan beatpilot:force-logout --tenant=<id>
php artisan beatpilot:force-logout --all
```

---

## 🚀 Local Setup & Development

```bash
cd BeatPilotAPI

# 1. Install dependencies
composer install

# 2. Set up environment
cp .env.example .env
php artisan key:generate

# 3. Migrate master and FY databases
php artisan migrate --path=database/migrations/master --force
php artisan beatpilot:fy:migrate --all

# 4. Seed initial accounts (Super Admin & FY routing)
php artisan db:seed --class=ProductionSeeder

# 5. Run test suite
php artisan test
```

---

## ⏱️ Shared Hosting & Server Cron Setup

Add the following single cron entry to your server's crontab (`crontab -e` or Hostinger/cPanel cron manager) to run every minute:

```bash
* * * * * cd /path/to/BeatPilotAPI && php artisan schedule:run >> /dev/null 2>&1
```

This single entry drives:
- Queue worker execution (`queue:work --stop-when-empty --max-time=50`)
- Nightly summary reconciliations (`01:00`)
- Sync log purging (`02:00`)
- Automated daily database backups (`03:00`)

---

## 🌐 Apache & Hostinger Deployment

`BeatPilotAPI` is fully compatible with Apache (including Hostinger Cloud / Shared, cPanel, and standalone Apache servers running PHP 8.5 via FastCGI / PHP-FPM).

### 1. Document Root Configuration (Recommended)
In your Hostinger hPanel or Apache VirtualHost, set the domain/subdomain document root directly to:
```
/path/to/BeatPilotAPI/public
```

### 2. Shared Hosting / Subdomain Fallback
If your hosting plan does not permit modifying the document root away from the folder root, `BeatPilotAPI` includes a root-level [`.htaccess`](.htaccess) that transparently forwards all traffic into `public/` while strictly blocking direct HTTP access to `.env`, `composer.json`, and core application directories.

### 3. FastCGI Authorization Header Pass-Through
Hostinger runs PHP under FastCGI / PHP-FPM, which strips `Authorization` headers by default. `BeatPilotAPI` includes the necessary directive in both [`.htaccess`](.htaccess) and [`public/.htaccess`](public/.htaccess):
```apache
<IfModule mod_setenvif.c>
    SetEnvIfNoCase ^Authorization$ "(.+)" HTTP_AUTHORIZATION=$1
</IfModule>
```
This ensures Sanctum Bearer tokens and mobile API authentication work out of the box.

### 4. Apache Modules Required
- `mod_rewrite` (URL rewriting & routing)
- `mod_setenvif` (Header pass-through)
- `mod_headers` (Security headers & CORS)
- `mod_deflate` (GZIP compression)

For standalone VPS / Dedicated servers, an example VirtualHost file is provided at [`apache-vhost.example.conf`](apache-vhost.example.conf).
- Hourly database storage checks
