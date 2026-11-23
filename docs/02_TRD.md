# BeatBook: Technical Requirements Document (TRD)

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |
| **Related** | 01_PRD, 03_ARCHITECTURE, 04_DATABASE, 05_API_AND_SYNC, 07_SECURITY |

## 1. Technology stack

| Layer | Choice | Notes |
|---|---|---|
| Mobile app | **Flutter** (Dart), Android first | One app for Admin, Manager and Executive. iOS-ready. |
| Local database | **SQLite via Drift**, encrypted with SQLCipher | Offline store plus outbox. |
| State management | Riverpod | |
| Networking | `dio` with interceptors for auth, retry and logging | |
| Background sync | `workmanager` plus connectivity listener plus foreground triggers | Android periodic minimum is 15 minutes, so also sync on app open and on connectivity change. |
| Push | Firebase Cloud Messaging (`firebase_messaging`) | |
| Secure storage | `flutter_secure_storage` for tokens and the DB key | |
| Backend | **Laravel** (current stable release supported by Hostinger's PHP) | REST API under `/api/v1`. |
| Admin web | **Laravel + Filament** | Admin and Super Admin only. |
| Auth | Laravel Sanctum personal access tokens | |
| Database | **MySQL 8**, InnoDB, utf8mb4 | Master DB plus one DB per financial year. |
| IDs | UUIDv7 (time-ordered) | Booking IDs generated on the device. |
| Queue | `database` driver, drained by cron | Redis later. |
| Cache | `file` driver | Redis later. |
| Exports | `maatwebsite/excel`, `barryvdh/laravel-dompdf` | Queued for large exports. |
| Backups | `spatie/laravel-backup` plus custom per-FY dumps, off-site storage | |
| Monitoring | Sentry (app and backend), uptime monitor, Laravel logs | |
| CI | GitHub Actions: lint, static analysis, tests | |
| Hosting | Hostinger Premium (shared) now, VPS later | |

Version policy: pin exact versions in `composer.lock` and `pubspec.lock`. Confirm the PHP version available on Hostinger before choosing the Laravel version, and check each package's current compatibility before installing.

## 2. Components

```
Flutter app (Admin / Manager / Executive)
   |-- Drift + SQLCipher (masters, bookings, outbox)
   |-- Sync engine (push outbox, pull deltas)
   '-- FCM client
          |  HTTPS / JSON
Laravel API  -- Sanctum, RBAC policies, tenant scope, FY resolver
   |-- Master DB (MySQL)
   |-- FY DB(s) (MySQL)
   |-- Queue (database) + Scheduler (cron)
   '-- FCM sender
Filament web panel (Admin, Super Admin) -- same Laravel app
```

## 3. Functional technical requirements

| ID | Requirement |
|---|---|
| T-01 | Every tenant-scoped table carries `tenant_id`. A global scope applies it automatically on read and sets it on write. |
| T-02 | `tenant_id` is the first column of every composite index on tenant tables. |
| T-03 | Primary keys are UUIDv7. FY-database tables store UUIDs as `BINARY(16)`. The API always exposes the canonical 36-character string. |
| T-04 | No foreign keys across databases. Master records are referenced from FY databases by UUID, with name snapshots stored on the booking. |
| T-05 | Master tables use soft deletes and `is_active`. `updated_at` is `DATETIME(6)` and indexed for delta sync. |
| T-06 | Sync operations are idempotent, keyed by a client-generated `op_id`. |
| T-07 | Booking edits use optimistic concurrency with an integer `version`. |
| T-08 | The booking's database is resolved from `booking_date` through the `fy_databases` routing table. The router supports splitting an FY into period shards without app changes. |
| T-09 | Timestamps are stored in UTC. `booking_date` and FY boundaries use Asia/Kolkata. |
| T-10 | The web panel and the mobile API use separate guards. Web accepts Admin and Super Admin only. |
| T-11 | All list endpoints are paginated. No unbounded queries. |
| T-12 | Dashboards read from summary tables in the master DB, not from raw booking scans. |
| T-13 | Long work (exports, summary rebuilds, notifications) runs on the queue. |
| T-14 | All state-changing actions on bookings and masters are audited. |

## 4. Non-functional requirements

### 4.1 Performance targets (initial, to be verified in load testing)

| Area | Target |
|---|---|
| App cold start to usable | under 3 s on a mid-range Android phone |
| Open New Booking, select party, add items, save | no network wait; save under 200 ms |
| API p95, single booking read | under 500 ms |
| API p95, `sync/push` with 50 operations | under 2 s |
| Master delta pull, no changes | under 300 ms |
| Admin dashboard p95 | under 3 s |
| Peak load | 200 executives plus managers syncing in a 15-minute window (about 6,000 operations) |

To avoid a thundering herd after a network outage, the client adds a random 0-30 s delay before its first sync after reconnecting and uses jittered exponential backoff.

### 4.2 Reliability

| Area | Target |
|---|---|
| Data loss on server failure | RPO 24 h from backups, with device outboxes and local history as a second recovery source for recent data |
| Restore time | RTO 4 h |
| Availability | best effort on shared hosting (target 99%), 99.5% after VPS move |
| Offline tolerance | operate offline for at least 30 days; outbox capacity at least 5,000 operations |

### 4.3 Compatibility

- Android 8.0 (API 26) and above. Test on low-end devices with 2-3 GB RAM.
- Web: current Chrome, Edge, Firefox and Safari. Responsive from 1024 px upward, usable on tablets.
- Screen sizes from 360 dp wide phones to tablets.

### 4.4 Scalability

- Stateless API, so it can run on multiple servers after a VPS move.
- Database sharding by FY, and by period inside an FY if needed.
- Summary tables keep dashboard cost independent of booking volume.
- A move to Redis, real queue workers and WebSockets requires configuration changes only.

### 4.5 Maintainability

- Modular monolith: Auth, Tenancy, Masters, Booking, Sync, Reports, Notifications, FinancialYear.
- PSR-12 and Laravel Pint for PHP. `dart format` and `flutter_lints` for Dart.
- Static analysis: Larastan (PHPStan) and `dart analyze` in CI.
- API contract documented in 05_API_AND_SYNC and kept in sync with an OpenAPI file in the repo.
- Conventional commits, pull requests with at least one review, protected `main`.

### 4.6 Localisation and accessibility

- All UI strings come from localisation files from day one (English now, Hindi and Gujarati later).
- Touch targets at least 48 dp, contrast at least WCAG AA, support system font scaling.

### 4.7 Observability

- Sentry for crashes and exceptions on app and backend.
- A `sync_logs` table (14-day retention) records every operation result and rejection reason.
- Scheduled checks: database size, queue lag, failed jobs, last successful backup.
- Alerts by email at: DB size 70% and 85%, queue lag over 10 min, backup missing over 26 h.

## 5. Environments

| Environment | Purpose | Notes |
|---|---|---|
| Local | Development | Docker or Laragon, local MySQL, Firebase test project |
| Staging | QA and client demo | Separate subdomain, separate databases, separate Firebase project |
| Production | Live | Own subdomain, `.env` outside web root, off-site backups |

## 6. Third-party services

| Service | Use | Cost note |
|---|---|---|
| Firebase (FCM) | Push notifications | Free |
| Sentry | Error tracking | Free tier, check current limits |
| Off-site backup storage (Backblaze B2, S3 or Google Drive) | Backups | Small monthly cost |
| Cloudflare Workers + Durable Objects (optional, phase 2) | Live dashboard updates, if the existing socket project is reused | Free tier has daily request limits; see 03_ARCHITECTURE |

## 7. Technical risks

See 13_RISKS_AND_DECISIONS. The main ones are: offline sync correctness, shared-hosting limits (cron, memory, execution time), and tenant isolation enforced in code rather than by the database.
