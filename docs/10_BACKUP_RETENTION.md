# BeatBook: Backup, Retention and Financial Year Close

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |

## 1. Objectives

| Objective | Target |
|---|---|
| Recovery point (RPO) | At most 24 hours of server data, with device outboxes and local history covering recent bookings |
| Recovery time (RTO) | 4 hours |
| Backup location | Off-site, not on the same hosting account |
| Verified | A restore tested at least monthly |

The hosting plan's weekly backup is treated as a bonus only, not the plan.

## 2. What is backed up

| Item | Frequency | Retention |
|---|---|---|
| Master DB | Daily, plus before every migration | 7 daily, 4 weekly, 12 monthly |
| Current FY DB (and grace FY) | Daily, optionally twice daily at peak (for example 14:00 and 02:00) | 7 daily, 4 weekly, 12 monthly |
| Closed FY DBs | Final dump at close, then one verified copy | Per retention rule below |
| Application files and `.env` | Weekly and on every release (`.env` kept encrypted and separate) | 4 copies |
| Firebase and other credentials | Stored in a password manager | Current |

## 3. How

1. A scheduled Laravel command (or `spatie/laravel-backup`) runs `mysqldump` with `--single-transaction --routines --triggers` for each database.
2. Output is compressed and encrypted (for example GPG or age) before upload.
3. Upload to an off-site store (Backblaze B2, S3 or Google Drive). Keep access keys write-only for the server where the store supports it.
4. A manifest records database, size, checksum and timestamp. The command alerts on failure and when no backup succeeded in 26 hours.
5. Old backups are pruned by the retention table.

## 4. Restore procedure (runbook)

1. Declare an incident and put the API in maintenance mode.
2. Identify the target time and the backup to restore.
3. Create an empty database, import the dump, run integrity checks (row counts, latest `updated_at`).
4. Point the routing row (or `.env`) to the restored database, or import over the damaged one after a safety copy.
5. Run `beatbook:summary:reconcile` and the `has_bookings` reconcile.
6. Bring the API back. Devices push their outboxes again, and `op_id` idempotency prevents duplicates for operations the restored database already has.
7. Compare admin counts with the executives' local history for the gap window and re-sync anything missing.
8. Write an incident note.

### Restore test
Monthly: restore the latest master and current FY dumps into a scratch database, run the integrity checks and a read-only API smoke test, record the time taken and the result in PROGRESS.md.

## 5. Financial year close and switch

### Calendar
| Date | Action |
|---|---|
| By 15 March | Confirm next FY database exists, is migrated, and is registered as `upcoming`. Pre-create the one after as well. |
| 1 April | Set the new FY to `open`. Set the previous FY to `grace` with `writable_until` = 30 April. New bookings route by `booking_date`. |
| 1-30 April | Late offline syncs for dates up to 31 March still land in the old FY. Watch the Sync monitor for devices with old pending ops. |
| Around 30 April | Run the close checklist, then set the old FY to `readonly`. |
| After 3 FYs | Archive and, with sign-off, drop the oldest FY database. |

### Close checklist (previous FY)
1. Check no device reports unsynced operations dated in the closing FY (Sync monitor). Chase the stragglers.
2. Take a fresh full dump of the FY database.
3. Verify the dump: restore into a scratch database, compare row counts and totals (bookings, items, total quantity, cancelled count) with the live database.
4. Run the summary reconcile for every day of the FY and confirm summary totals equal raw totals.
5. Export the year's reports (Excel or PDF) for the client's records.
6. Copy the verified dump and exports to off-site storage and note the location.
7. Set status to `readonly`. Remove write privileges for the application user on that database if hPanel allows.
8. Record the close in the decision log with the checksum and date.

### Why summaries are kept
The summary tables in the master database stay forever. They keep top-selling charts and year-on-year trends working after FY databases are archived. They are small.

### Product rule across years
`products.has_bookings` lives in the master database and is never reset. A product booked in any past year stays locked against rename and delete, even after its FY database is dropped.

## 6. Retention policy

| Data | Keep |
|---|---|
| Master data (vendors, users, beats, areas, parties, products) | Permanent. Deactivate, do not delete. |
| Summary tables | Permanent |
| FY booking databases | 3 financial years live or readonly. Then archive. |
| Archive dumps | Per the client's accountant or legal advice. Confirm the period before deleting anything permanently. |
| Sync logs | 14 days |
| Notifications | 90 days |
| Audit logs | Same as the FY they relate to for booking events. Master audit 3 years. |
| Backups | Per section 2 |
| Device local data | Synced bookings 30 days. Unsynced operations never deleted. |

The 3-year figure is a working assumption from the client discussion. Confirm it, and check legal record-keeping requirements, before the first purge.

## 7. Size management

- Alert at 70% and 85% of 2 GB per database.
- First response: confirm log retention jobs ran, check for runaway rows.
- Second: add a period shard (a new routing row with narrower date ranges and a new database) so new bookings continue in a fresh database.
- Third: move to a bigger database plan or VPS.

## 8. Responsibilities

| Task | Owner |
|---|---|
| Daily backups running and alerts | Developer (Super Admin) |
| Monthly restore test | Developer |
| FY close checklist | Developer, with client Admin sign-off |
| Retention and legal period confirmation | Client (with their accountant) |
| Credential custody for the backup store | Developer, documented for the client |
