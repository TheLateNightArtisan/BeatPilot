# BeatBook: Database Design

| | |
|---|---|
| **Version** | 1.0 draft |
| **Engine** | MySQL 8, InnoDB, utf8mb4_unicode_ci |
| **Date** | 2026-11-23 |

## 1. Conventions

- **IDs:** UUIDv7 (time-ordered). Master tables use `CHAR(36)`. FY-database tables use `BINARY(16)` to keep large tables and indexes small. A `BinaryUuid` Eloquent cast converts to and from the string form, and the API always shows the 36-character form. If the team prefers simplicity over size, `CHAR(36)` everywhere is a valid fallback and costs roughly 40-50% more space on booking tables.
- **Timestamps:** `DATETIME(6)`, UTC. `created_at` and `updated_at` on every table. `updated_at` is indexed on sync tables.
- **Soft deletes:** `deleted_at` on master tables. Hard deletes only for retention jobs.
- **Tenant column:** `tenant_id` on every tenant table, first in every composite index.
- **No cross-database foreign keys.** Within one database, foreign keys are used on master tables. On the large FY tables they are optional (indexes are enough) and can be dropped for write speed if needed.
- **Dates:** `booking_date` is a `DATE` in Asia/Kolkata.
- **Financial year:** April to March. Code format `2026-27`.

## 2. Master database: `beatbook_master`

### tenants
| Column | Type | Notes |
|---|---|---|
| id | CHAR(36) PK | |
| code | VARCHAR(20) | Unique. Short vendor code. |
| name | VARCHAR(150) | |
| contact_name, phone, email, address | VARCHAR | Nullable |
| status | ENUM('active','inactive') | |
| settings | JSON NULL | Per-vendor options |
| created_at, updated_at, deleted_at | DATETIME(6) | |

### users
| Column | Type | Notes |
|---|---|---|
| id | CHAR(36) PK | |
| tenant_id | CHAR(36) NULL | NULL for admin and super_admin |
| role | ENUM('super_admin','admin','manager','executive') | |
| name | VARCHAR(120) | |
| username | VARCHAR(60) | Unique |
| phone | VARCHAR(20) NULL | |
| password | VARCHAR(255) | Hashed (bcrypt or argon2) |
| must_change_password | TINYINT(1) | |
| is_active | TINYINT(1) | |
| last_login_at | DATETIME(6) NULL | |
| created_by | CHAR(36) NULL | |
| created_at, updated_at, deleted_at | DATETIME(6) | |

Indexes: `UNIQUE(username)`, `(tenant_id, role, is_active)`, `(updated_at)`.

### personal_access_tokens
Laravel Sanctum table, created with `uuidMorphs('tokenable')` because user IDs are UUIDs. Add `device_uid` and `expires_at` (30 days, renewed on use).

### devices
| Column | Type | Notes |
|---|---|---|
| id | CHAR(36) PK | |
| user_id, tenant_id | CHAR(36) | |
| device_uid | VARCHAR(64) | App-generated install ID |
| platform | VARCHAR(20) | |
| app_version | VARCHAR(20) | |
| fcm_token | VARCHAR(255) NULL | |
| pending_ops | INT | Reported by heartbeat |
| last_sync_at, last_seen_at | DATETIME(6) NULL | |

Indexes: `UNIQUE(user_id, device_uid)`, `(tenant_id, last_sync_at)`.

### beats, areas, parties (all tenant-scoped)

| Table | Columns |
|---|---|
| **beats** | id, tenant_id, name, code NULL, is_active |
| **areas** | id, tenant_id, beat_id, name, is_active |
| **parties** | id, tenant_id, beat_id, area_id, name, owner_name NULL, phone NULL, address NULL, notes NULL, is_active |

All include `created_at`, `updated_at`, `deleted_at`.
Indexes on each: `(tenant_id, updated_at)` for delta sync. `UNIQUE(tenant_id, name)` on beats. `UNIQUE(tenant_id, beat_id, name)` on areas. `(tenant_id, area_id, is_active)` on parties. `beat_id` on parties is denormalised for fast filtering and must always match the area's beat.

### products
```sql
CREATE TABLE products (
  id              CHAR(36) NOT NULL PRIMARY KEY,
  tenant_id       CHAR(36) NOT NULL,
  name            VARCHAR(150) NOT NULL,
  unit            VARCHAR(20) NULL,
  sort_order      SMALLINT NOT NULL DEFAULT 0,
  is_active       TINYINT(1) NOT NULL DEFAULT 1,
  has_bookings    TINYINT(1) NOT NULL DEFAULT 0,   -- set once, never reset
  first_booked_at DATETIME(6) NULL,
  created_at      DATETIME(6) NOT NULL,
  updated_at      DATETIME(6) NOT NULL,
  deleted_at      DATETIME(6) NULL,
  UNIQUE KEY uq_product_name (tenant_id, name),
  KEY idx_product_sync (tenant_id, updated_at),
  KEY idx_product_list (tenant_id, is_active, sort_order)
) ENGINE=InnoDB;
```
`has_bookings` is set by a queued job when the first booking line for the product is applied, and it is never cleared by FY rollovers or purges. The rename and delete rule checks this flag.

### product_name_history
`id BIGINT AI`, `tenant_id`, `product_id`, `old_name`, `new_name`, `changed_by`, `changed_at`. Written on every allowed rename.

### fy_databases (routing table)
```sql
CREATE TABLE fy_databases (
  id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  fy_code        VARCHAR(7)  NOT NULL,              -- '2026-27'
  db_key         VARCHAR(40) NOT NULL UNIQUE,       -- 'fy_2026_27' or 'fy_2026_27_h2'
  db_name        VARCHAR(64) NOT NULL,              -- real MySQL database name
  start_date     DATE NOT NULL,
  end_date       DATE NOT NULL,
  status         ENUM('upcoming','open','grace','readonly','archived') NOT NULL,
  writable_until DATETIME NULL,
  approx_size_mb INT NULL,
  created_at     DATETIME(6) NOT NULL,
  updated_at     DATETIME(6) NOT NULL,
  KEY idx_range (start_date, end_date)
) ENGINE=InnoDB;
```
Date ranges must not overlap. Splitting an FY into shards means adding a row with narrower ranges.

### Summary tables (master DB, kept forever)

| Table | Primary key | Columns |
|---|---|---|
| summary_product_daily | (tenant_id, summary_date, product_id) | bookings, qty |
| summary_beat_daily | (tenant_id, summary_date, beat_id) | bookings, qty, cancelled |
| summary_user_daily | (tenant_id, summary_date, user_id) | bookings, qty, cancelled |

Maintained by queued delta jobs on create, edit and cancel, and rebuilt per (tenant, date) by a nightly reconcile job. They keep dashboards, top-selling charts and year-on-year trends working after FY databases are archived.

### notifications and notification_reads
- `notifications`: id CHAR(36), tenant_id, type, title, body, data JSON, booking_id, booking_date, audience ENUM('admin','manager'), created_at. Index `(audience, created_at)` and `(tenant_id, created_at)`.
- `notification_reads`: (user_id, notification_id) PK, read_at.

### sync_logs (14-day retention)
`id BIGINT AI`, tenant_id, user_id, device_uid, op_id CHAR(36), op_type, booking_id, result, error_code, created_at. Index `(tenant_id, created_at)`, `(op_id)`.

### audit_logs (master changes)
`id BIGINT AI`, tenant_id NULL, user_id, action, entity_type, entity_id, `before` JSON, `after` JSON, ip, created_at. Index `(entity_type, entity_id)`, `(tenant_id, created_at)`.

### settings
`key VARCHAR(80) PK`, `value JSON`.

## 3. FY database: `beatbook_fy_YYYY_YY`

All UUID columns are `BINARY(16)`.

### bookings
```sql
CREATE TABLE bookings (
  id                 BINARY(16) NOT NULL PRIMARY KEY,   -- generated on device
  tenant_id          BINARY(16) NOT NULL,
  booking_no         INT UNSIGNED NOT NULL,             -- per tenant per FY, assigned at sync
  booking_date       DATE NOT NULL,                     -- IST
  beat_id            BINARY(16) NOT NULL,
  area_id            BINARY(16) NOT NULL,
  party_id           BINARY(16) NOT NULL,
  beat_name          VARCHAR(150) NOT NULL,             -- snapshots keep old FYs self-contained
  area_name          VARCHAR(150) NOT NULL,
  party_name         VARCHAR(150) NOT NULL,
  created_by_user_id BINARY(16) NOT NULL,
  created_by_role    ENUM('executive','manager','admin') NOT NULL,
  executive_id       BINARY(16) NOT NULL,               -- attribution for reports
  status             ENUM('active','cancelled') NOT NULL DEFAULT 'active',
  version            INT UNSIGNED NOT NULL DEFAULT 1,
  processed_at       DATETIME(6) NULL,
  processed_by       BINARY(16) NULL,
  remarks            VARCHAR(500) NULL,
  cancel_reason      VARCHAR(500) NULL,
  cancelled_at       DATETIME(6) NULL,
  cancelled_by       BINARY(16) NULL,
  device_uid         VARCHAR(64) NOT NULL,
  device_created_at  DATETIME(6) NOT NULL,
  received_at        DATETIME(6) NOT NULL,              -- server time of first receipt
  flags              JSON NULL,                         -- e.g. ["party_inactive"]
  item_count         SMALLINT UNSIGNED NOT NULL,
  total_qty          INT UNSIGNED NOT NULL,
  created_at         DATETIME(6) NOT NULL,
  updated_at         DATETIME(6) NOT NULL,
  UNIQUE KEY uq_booking_no     (tenant_id, booking_no),
  KEY idx_tenant_date          (tenant_id, booking_date),
  KEY idx_tenant_status_date   (tenant_id, status, booking_date),
  KEY idx_tenant_exec_date     (tenant_id, executive_id, booking_date),
  KEY idx_tenant_party         (tenant_id, party_id),
  KEY idx_tenant_beat_date     (tenant_id, beat_id, booking_date),
  KEY idx_tenant_updated       (tenant_id, updated_at),
  KEY idx_date                 (booking_date)           -- admin, all-vendor views
) ENGINE=InnoDB;
```

### booking_items
```sql
CREATE TABLE booking_items (
  id                    BINARY(16) NOT NULL PRIMARY KEY,
  booking_id            BINARY(16) NOT NULL,
  tenant_id             BINARY(16) NOT NULL,
  product_id            BINARY(16) NOT NULL,
  product_name_snapshot VARCHAR(150) NOT NULL,        -- name as the device saw it
  unit_snapshot         VARCHAR(20) NULL,
  quantity              INT UNSIGNED NOT NULL,
  line_no               TINYINT UNSIGNED NOT NULL,
  UNIQUE KEY uq_booking_product (booking_id, product_id),
  KEY idx_tenant_product        (tenant_id, product_id)
) ENGINE=InnoDB;
```
On edit, the item set is replaced. The old and new sets are recorded in `booking_events.changes`.

### booking_events (audit trail)
`id BIGINT AI`, booking_id, tenant_id, event_type ENUM('created','edited','cancelled','processed','reopened','flagged'), actor_user_id, actor_role, version_after INT, changes JSON, device_time DATETIME(6) NULL, created_at. Index `(booking_id, id)`, `(tenant_id, created_at)`.

### sync_operations (idempotency)
`op_id BINARY(16) PK`, tenant_id, booking_id, op_type, result ENUM('applied','conflict','rejected'), response JSON (compact copy returned on duplicate), created_at. Index `(booking_id)`, `(created_at)`.

### booking_counters
`tenant_id BINARY(16) PK`, `last_no INT UNSIGNED`. Incremented with `SELECT ... FOR UPDATE` inside the booking-create transaction. The booking number format is `BB-{FY short}-{000000}`.

## 4. Sync cursors

- Master pull uses a keyset cursor `(updated_at, id)` per table. Deleted rows are returned as tombstones (`deleted_at` set).
- Because transactions can commit slightly out of timestamp order, each pull starts from the previous cursor minus 5 seconds, and the client applies changes as idempotent upserts.
- Booking pull for a device uses `(tenant_id, updated_at)` for the selected FY database.

## 5. Capacity estimate

Planning figures only. Measure on the pilot and replace.

| Item | Estimate |
|---|---|
| Per booking (header, about 5 items, events, indexes) | 2-5 KB with CHAR(36), about 40% less with BINARY(16) |
| 200 executives at 10 bookings per day | about 6-16 months to fill 2 GB |
| 200 executives at 30 bookings per day | about 2-6 months to fill 2 GB |
| 200 executives at 60 bookings per day | about 5-12 weeks to fill 2 GB |

Mitigations: `BINARY(16)` keys, short log retention, lean event payloads, and period sharding of the FY database through the routing table when size passes 70%.

## 6. Laravel implementation notes

- Connections: `master` (default) and `fy` (configured per request from `fy_databases`).
- Migrations live in `database/migrations/master` and `database/migrations/fy`. A custom command `beatbook:fy:migrate {db_key}` runs the FY set against a given database.
- FY models set `protected $connection = 'fy'`. Master models use the default.
- Traits: `BelongsToTenant` (global scope and creating hook) and `HasBinaryUuid`.
- Avoid joins across databases. Fetch FY rows, then enrich names from snapshots or from a master lookup keyed by UUID.
- Seeders create the first Super Admin, a demo vendor and sample masters for staging only.
