# BeatPilot

Offline-first multi-vendor field sales and route navigation platform.

- **Mobile app (Flutter, Android first):** Executive, Manager and Admin
- **Web admin (Laravel + Filament):** Admin and Super Admin
- **Backend:** Laravel API, MySQL 8 (master database plus one database per financial year)

## Documentation index

| # | Document | Purpose |
|---|---|---|
| 01 | [PRD](01_PRD.md) | Requirements, roles, user stories |
| 02 | [TRD](02_TRD.md) | Stack, technical requirements, NFRs |
| 03 | [Architecture](03_ARCHITECTURE.md) | System design, tenancy, FY routing, sync |
| 04 | [Database](04_DATABASE.md) | Schemas, indexes, UUID strategy |
| 05 | [API and Sync](05_API_AND_SYNC.md) | Endpoints, sync contract, error codes |
| 06 | [Design spec](06_DESIGN_SPEC.md) | Design system, screens, Google Stitch prompts |
| 07 | [Security](07_SECURITY.md) | Auth, RBAC, tenant isolation, data protection |
| 08 | [Test plan](08_TEST_PLAN.md) | Isolation, offline, performance, UAT |
| 09 | [Deployment](09_DEPLOYMENT.md) | Hostinger setup, cron, releases, VPS move |
| 10 | [Backup and retention](10_BACKUP_RETENTION.md) | Backups, restore, FY close |
| 11 | [Roadmap](11_ROADMAP.md) | Phases, milestones, estimates |
| 12 | [Progress](12_PROGRESS.md) | Live tracker |
| 13 | [Risks and decisions](13_RISKS_AND_DECISIONS.md) | Decision log, open questions, risks |
| 14 | [SOW and assumptions](14_SOW_ASSUMPTIONS.md) | Scope, exclusions, change control |

Read order for a new developer: 01, 03, 04, 05, then 07 and 08. Designers start with 06. The client reviews 01, 06, 13 and 14.

## Proposed repository layout

```
beatbook/
  backend/     Laravel app (API + Filament admin)
  mobile/      Flutter app
  docs/        this folder
  .github/     CI workflows
```

## Backend setup (local)

Requirements: PHP version supported by the chosen Laravel release, Composer, MySQL 8, Node (for Filament assets).

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate

# create databases: beatbook_master, beatbook_fy_2026_27 (and the next FY)
php artisan migrate --database=master --path=database/migrations/master
php artisan beatpilot:fy:register 2026-27      # adds the routing row (alias: beatbook:fy:register)
php artisan beatpilot:fy:migrate fy_2026_27    # runs FY migrations (alias: beatbook:fy:migrate)
php artisan db:seed                           # demo vendor and sample masters (local and staging only)

php artisan serve
php artisan schedule:work                     # runs scheduler locally
php artisan queue:work                        # runs queue locally
php artisan test
```

## Mobile setup (local)

Requirements: Flutter (stable), Android SDK, a Firebase project (`google-services.json`).

```bash
cd mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Drift and JSON code generation
flutter run --dart-define=API_BASE_URL=https://staging-api.yourdomain.com/api/v1
flutter test
```

## Artisan commands

| Command | Purpose |
|---|---|
| `beatpilot:fy:register {fy}` | Add or update an FY routing row |
| `beatpilot:fy:migrate {db_key}` | Run FY migrations on a database |
| `beatpilot:fy:close {fy}` | Guided year-end close checks |
| `beatpilot:summary:reconcile` | Rebuild summary tables and compare |
| `beatpilot:product-flags:reconcile` | Repair `has_bookings` flags |
| `beatpilot:db-size-check` | Size alerts per database |
| `beatpilot:purge-sync-logs` | Remove logs older than 14 days |
| `beatpilot:backup` | Dump master and FY databases with manifest |

*(Note: Legacy `beatbook:*` command aliases remain supported for backward compatibility.)*

## Conventions

- Conventional commits, pull requests with review, CI must pass.
- Update 12_PROGRESS.md as work moves. Record decisions in 13_RISKS_AND_DECISIONS.md.
- Never commit `.env`, Firebase credentials or backup files.
