# BeatBook: Security Specification

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |
| **Related** | 02_TRD, 05_API_AND_SYNC, 08_TEST_PLAN |

## 1. Security objectives

1. A vendor's data is never visible to another vendor.
2. Users can do only what their role allows, enforced on the server.
3. Booking history is trustworthy: every change is attributable and recorded.
4. Lost or stolen phones, and departed staff, cannot be used to reach data.
5. Business data survives mistakes and failures (see 10_BACKUP_RETENTION).

## 2. Assets and data classification

| Data | Sensitivity | Notes |
|---|---|---|
| Credentials and tokens | High | Hash passwords, store tokens in secure storage |
| User data (names, phones) | Personal | Staff of the vendors |
| Party data (contact person, phone, address) | Personal / business | Customers of the vendors |
| Bookings and quantities | Business confidential | Commercial information per vendor |
| Backups and logs | Same as source data | Encrypt, restrict access |

Personal data is handled under applicable Indian law. Before launch, confirm the client's obligations (privacy notice, consent wording, retention, breach handling) with a qualified legal adviser.

## 3. Authentication

| Control | Specification |
|---|---|
| Passwords | Hashed with bcrypt or argon2 (Laravel default). Minimum 8 characters. Block the most common passwords. |
| First login | Admin-created accounts get a temporary password, with forced change on first login |
| Mobile tokens | Sanctum personal access tokens, 30-day expiry, rotated through `/auth/refresh`, bound to `device_uid`. A long lifetime is needed because field staff can be offline for days. |
| Offline behaviour | The app keeps working offline after expiry. The server rejects the expired token on reconnect. The app asks for login and keeps the outbox. |
| Revocation | Deactivating a user or resetting a password revokes all tokens. Takes effect at the next server contact. |
| Brute force | Rate limit login (for example 5 per minute per username and IP), temporary lockout, log failures |
| Web | Session login with CSRF protection and HTTP-only secure cookies. Allowed roles: Admin and Super Admin. Optional TOTP two-factor for Super Admin and Admin (recommended). |
| App lock | Optional PIN or biometric using the platform keystore |

## 4. Authorisation

### 4.1 Rules
- Role and ability checks run on every endpoint through Laravel policies. Hiding a menu is never the control.
- The tenant ID comes from the authenticated user. Any `tenant_id` in a request is ignored for Manager and Executive, and validated for Admin.
- Every referenced ID (beat, area, party, product, user, booking) is checked to belong to the effective tenant.
- IDs are UUIDs, which are not guessable, but this is not relied on for security.

### 4.2 Permission matrix (API level)

| Resource and action | Executive | Manager | Admin | Super Admin |
|---|:-:|:-:|:-:|:-:|
| Create booking | own | own vendor | no | no |
| Edit booking | own, until processed | own vendor | all, via web | all |
| Cancel booking | own, until processed | own vendor | all, via web | all |
| Process or reopen | no | own vendor | all | all |
| Read bookings | own | own vendor | all | all |
| Beats, areas, parties, products: write | no | own vendor | all | all |
| Masters: read | own vendor | own vendor | all | all |
| Executives: manage | no | own vendor | all | all |
| Managers: manage | no | no | all | all |
| Vendors: manage | no | no | yes | yes |
| Admin accounts, FY tools, system settings | no | no | no | yes |
| Dashboards and reports | no | own vendor | all | all |
| Audit and sync logs | no | own vendor (limited) | all | all |

## 5. Tenant isolation

| Layer | Control |
|---|---|
| Code | `BelongsToTenant` global scope on all tenant models. Raw queries and the query builder on tenant tables are banned in application code (enforced in code review and a static check). |
| Creation | `tenant_id` is set from the authenticated user, never from the request body |
| Admin bypass | Only through a named method that logs the access |
| Queries | Composite indexes start with `tenant_id`, which also keeps performance consistent |
| Jobs and exports | The tenant context is passed explicitly and re-checked when the job runs |
| Cache | Cache keys always include `tenant_id` |
| Tests | Automated cross-tenant tests are a release gate (see 08_TEST_PLAN) |

## 6. Data protection

### In transit
- HTTPS only with a valid certificate. HSTS enabled. API refuses plain HTTP.
- TLS to Firebase and any third party.
- Optional hardening later: certificate pinning in the app (adds maintenance cost on certificate renewal).

### At rest
- On-device database encrypted with SQLCipher. The key is generated per install and kept in the platform keystore through `flutter_secure_storage`.
- Tokens only in secure storage, never in plain preferences or logs.
- Backups encrypted before upload, with the key kept separately from the backup store.
- Server database access: dedicated MySQL user per environment, a strong password, no remote access unless required.

### Mobile hygiene
- Disable screenshots on login and sensitive screens (optional setting).
- Block backups of app data to cloud (`allowBackup=false`) so the local database is not copied out.
- Release builds are obfuscated, with symbol files uploaded to Sentry.
- Optional: root detection warning (it can be bypassed, so treat it as a deterrent only).

## 7. Application security

| Area | Control |
|---|---|
| Input validation | Server-side validation on every endpoint through Form Requests, with length limits on all text fields |
| SQL injection | Eloquent and bound parameters only |
| XSS | Blade and Filament escape output by default. No raw HTML from user data. Content Security Policy on web. |
| CSRF | Enabled for web sessions. The token API is stateless. |
| Mass assignment | `$fillable` on every model. Never `$guarded = []`. |
| File uploads | Only CSV and Excel imports in v1: size limit, type check, parse in a queue job, delete after processing |
| Rate limiting | Per user and per IP on all API routes, stricter on login and sync |
| Error handling | Production hides stack traces. Errors go to Sentry. |
| Dependencies | Lock files committed. Run `composer audit` and the Dart/Flutter equivalent regularly. Review packages before adding them. |
| Secrets | In `.env` outside the web root. Never in the repository. Rotate when anyone leaves. |
| Web server | Document root is `public/`. Block dotfiles and `storage`. Disable directory listing. |
| Security headers | HSTS, X-Content-Type-Options, X-Frame-Options or CSP frame-ancestors, Referrer-Policy |

## 8. Sync-specific security

| Risk | Control |
|---|---|
| Replayed operations | `op_id` idempotency. A replay returns the stored result and changes nothing. |
| Forged tenant or role in payload | Ignored. Taken from the token. |
| Device clock tampering | Server time is authoritative for ordering and reports. Device time is stored and shown separately. A `booking_date` too far in the future is replaced with server time. |
| Oversized batches | Maximum 50 ops and a size limit per request |
| Stale or malicious local edits | Server validates every operation like a fresh request |
| Data left on a lost phone | Remote deactivation revokes the token. Optional: app wipes the local database on the next server contact after deactivation. Encrypted storage covers the gap before that. |

## 9. Audit and logging

- `booking_events` records every booking change (who, role, when, device time, before and after).
- `audit_logs` records master data and user changes, role changes, logins to the web panel, exports, and Admin tenant-bypass reads.
- Logs avoid secrets and full personal data (mask phone numbers).
- Retention: audit logs follow the data retention policy. `sync_logs` 14 days.
- Audit records are append-only for application users.

## 10. Operational security

- Least privilege: the Super Admin account is used only for system tasks, with 2FA on.
- Separate staging and production credentials and data.
- Restrict hPanel and SSH access. Use SSH keys. Enable 2FA on hosting, Firebase, Sentry, domain registrar and the backup store.
- Keep PHP, Laravel and packages on supported versions.
- Document who holds each credential, and revoke access at offboarding.

## 11. Threat summary

| Threat | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Cross-tenant data leak through a coding mistake | Medium | High | Global scope, tests as a release gate, code review rules |
| Stolen or lost phone | High | Medium | Encrypted DB, token revocation, app lock |
| Leaked credentials of a manager | Medium | High | Rate limits, password policy, quick revocation, audit log |
| Executive tampers with device clock | Medium | Low | Server time authoritative |
| SQL injection or XSS | Low | High | Framework defaults, validation, no raw queries |
| Backup theft or loss | Low | High | Encrypted off-site backups |
| Insider misuse (admin edits history) | Low | High | Append-only event log, edit and cancel require reason |
| Denial of service on shared hosting | Medium | Medium | Rate limiting, CDN or WAF in front (Cloudflare) if needed |

## 12. Release security checklist

- [ ] Cross-tenant test suite passes
- [ ] Web login rejects Manager and Executive
- [ ] Debug off, error pages generic
- [ ] `.env` outside the web root, not in Git
- [ ] HTTPS and HSTS active
- [ ] Rate limits active on login and sync
- [ ] Release build obfuscated, `allowBackup` false
- [ ] Encrypted backups running, restore tested
- [ ] 2FA on Super Admin, hosting, Firebase, domain
- [ ] Dependency audit clean or reviewed
- [ ] Privacy notice and legal review done
