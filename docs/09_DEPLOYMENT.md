# BeatBook: Deployment Guide

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |
| **Target** | Hostinger Premium (shared), designed to move to a VPS |

## 1. Pre-deployment checks in hPanel

Confirm each of these before committing to the design:

| Check | Why |
|---|---|
| PHP version options and the version the chosen Laravel release needs | Compatibility |
| Required PHP extensions enabled (pdo_mysql, mbstring, openssl, intl, bcmath, zip, gd or imagick, fileinfo) | Laravel and export packages |
| SSH access and Composer available | Deployment |
| **Cron can run every minute** | The scheduler, queue and notifications depend on it |
| Maximum execution time, memory limit, process limits | Sync and export behaviour |
| Database limits: 2 GB each, 150 databases | FY design |
| Whether databases can be created from code or only in hPanel | Year-end routine (assume manual) |
| Backup frequency and restore options | Gaps to cover with your own backups |
| Total disk quota (files plus databases) and inode limit | Capacity planning |
| SSL certificate for the API subdomain | HTTPS requirement |

## 2. Domains and layout

| Purpose | Example |
|---|---|
| Production API and admin web | `api.yourdomain.com` (admin panel at `/admin`) |
| Staging | `staging-api.yourdomain.com` |

Directory layout (outside the web root where possible):
```
/home/<user>/
  beatbook/                # Laravel project (app, vendor, storage, .env)
    public/                # document root target
  backups/                 # temporary dump files before upload
```
Point the subdomain's document root to `beatbook/public`. If hPanel does not allow that, use the standard approach of keeping the project outside `public_html` and placing only the contents of `public/` there with an adjusted `index.php`. Never expose `.env`, `storage` or `vendor`.

## 3. Databases

1. Create `beatbook_master` and a MySQL user with privileges on it.
2. Create the current FY database `beatbook_fy_2026_27` and the next two (`..._2027_28`, `..._2028_29`) with the same user (or a second user, same privileges on all).
3. Register them in `fy_databases` through the seeder or an admin command.
4. Run master migrations, then FY migrations for each registered database.

Staging and production use separate databases and credentials.

## 4. Environment configuration (`.env` keys)

```
APP_ENV=production
APP_DEBUG=false
APP_URL=https://api.yourdomain.com
APP_TIMEZONE=UTC
BUSINESS_TIMEZONE=Asia/Kolkata

DB_CONNECTION=master
DB_HOST=...  DB_PORT=3306
DB_DATABASE=beatbook_master  DB_USERNAME=...  DB_PASSWORD=...
FY_DB_HOST=...  FY_DB_USERNAME=...  FY_DB_PASSWORD=...

QUEUE_CONNECTION=database
CACHE_STORE=file
SESSION_DRIVER=database
LOG_CHANNEL=daily
SENTRY_LARAVEL_DSN=...
FIREBASE_CREDENTIALS=/home/<user>/secrets/firebase.json   # outside web root
MIN_APP_VERSION=1.0.0
FY_GRACE_DAYS=30
BACKUP_DISK=...        # off-site store
```
Cache config in production after each deploy: `config:cache`, `route:cache`, `event:cache`, `view:cache`.

## 5. Scheduler and queue on shared hosting

Cron entry (every minute):
```
* * * * * cd /home/<user>/beatbook && php artisan schedule:run >> /dev/null 2>&1
```
In `routes/console.php` (or the kernel) schedule:
| Task | Frequency |
|---|---|
| `queue:work --stop-when-empty --max-time=50` | Every minute (without overlapping) |
| Summary reconcile (`beatbook:summary:reconcile`) | Nightly |
| Sync log purge (older than 14 days) | Nightly |
| DB size check and alert | Hourly |
| Product `has_bookings` reconcile | Nightly |
| Daily backup (master and current FY) | Per 10_BACKUP_RETENTION |
| Failed job report | Daily |

Notes:
- Notification latency equals queue latency, up to about one minute. This is acceptable for v1. Where an instant push is needed, send the push inline for the single "booking applied" event and keep the rest queued.
- If Hostinger limits cron frequency or kills long processes, shorten `--max-time` and test.

## 6. Initial deployment steps

1. Upload or `git clone` the repository over SSH.
2. `composer install --no-dev --optimize-autoloader`
3. Copy `.env.example` to `.env`, fill values, `php artisan key:generate`.
4. `php artisan migrate --database=master --path=database/migrations/master --force`
5. `php artisan beatbook:fy:migrate fy_2026_27` (and the pre-created next FYs)
6. `php artisan db:seed --class=ProductionSeeder` (first Super Admin, FY routing rows)
7. `php artisan storage:link` if needed. Set `storage` and `bootstrap/cache` permissions.
8. Cache config, routes, events and views.
9. Add the cron entry.
10. Smoke test: login, health endpoint (`/api/v1/health`), push a test booking, queue drain, test push notification.
11. Enable uptime monitoring and Sentry.

## 7. Release process

| Step | Detail |
|---|---|
| Branching | `main` is releasable. Feature branches through pull requests with review and CI green. |
| Versioning | Semantic version tags (backend and app). The server sets `MIN_APP_VERSION`. |
| Pre-release | Run the test suite. Deploy to staging. Smoke test and a short offline regression. |
| Backup | Take a fresh backup of master and the current FY before every production migration |
| Deploy | Maintenance mode on (`php artisan down`), pull, `composer install`, migrate, cache, `php artisan up` |
| Verify | Smoke tests, check logs and Sentry for 30 minutes |
| Rollback | Restore code to the previous tag. Roll back migrations only if they are reversible. Otherwise restore the backup. Design migrations as additive and backwards-compatible so older app versions keep working. |

### Mobile release
1. Build signed release APK or AAB with obfuscation and symbols uploaded to Sentry.
2. Internal testing track in Google Play, then closed testing, then production. A Play developer account is a client dependency.
3. Staged rollout (for example 10%, 50%, 100%).
4. API changes stay backwards compatible for at least two app versions. `MIN_APP_VERSION` forces upgrades only when needed.

## 8. Year-end FY switch

Checklist is in 10_BACKUP_RETENTION section 5. Summary: next FY database already exists and is migrated, routing row set to `open` on 1 April, previous FY set to `grace` for 30 days and then `readonly`.

## 9. Monitoring and alerts

| What | How | Alert |
|---|---|---|
| Uptime | External monitor on `/api/v1/health` | Down over 2 minutes |
| Errors | Sentry (backend and app) | New or spiking issues |
| Queue lag and failed jobs | Scheduled check | Lag over 10 minutes or any failed jobs |
| DB size | Hourly check per database | 70% and 85% of 2 GB |
| Backups | Last success timestamp | No success within 26 hours |
| Disk quota | Daily check | Over 80% |
| Sync health | Rejected ops and devices with old `last_sync_at` | Daily digest |

## 10. When to move to a VPS

Move when any of these holds:
- About 30-40 active vendors, or sustained load near the plan's limits.
- Cron-driven queue latency or execution limits hurt notifications or exports.
- A live dashboard over WebSockets is needed.
- DB size or backup needs exceed the plan.

Target: a small VPS (Mumbai region) with Supervisor queue workers, Redis for cache and queue, and Nginx with PHP-FPM. Because everything is configuration-driven, the move is: provision, restore the databases, switch `QUEUE_CONNECTION` and `CACHE_STORE`, update DNS. Keep the old host for a week as a fallback.

## 11. Optional live updates with Cloudflare

If the existing socket project is reused: deploy a Worker with a Durable Object (WebSocket hibernation). Laravel sends a signed HTTP request to the Worker after a booking is applied. The Worker broadcasts a "changed" event to connected admin dashboards, which then refetch. Free plan has daily request limits, so keep polling as a fallback. This is a phase 2 item.
