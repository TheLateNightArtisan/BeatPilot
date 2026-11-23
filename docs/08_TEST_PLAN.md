# BeatBook: Test Plan

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |

## 1. Test levels

| Level | Scope | Tools |
|---|---|---|
| Unit | Services, policies, sync rules, FY router, Drift DAOs | PHPUnit / Pest, `flutter_test` |
| Integration | API endpoints with real MySQL (master and FY databases) | Pest feature tests |
| Contract | API and app agree on payloads | OpenAPI file, schema checks |
| Offline and sync | Multi-step device scenarios | Flutter integration tests plus manual device checks |
| Security | Tenant isolation, authorisation, OWASP basics | Automated suite plus manual review |
| Performance | Load on staging | k6 or similar |
| UAT | Client acceptance | Checklist below |

## 2. Release gates

A release candidate needs all of the following:
1. Tenant isolation suite: 100% pass.
2. Offline and sync scenarios OF-01 to OF-22: 100% pass.
3. No open critical or high defects.
4. Load test targets met (TRD section 4.1).
5. Backup restore tested within the last 30 days.
6. UAT sign-off.

## 3. Tenant isolation tests (automated, release gate)

| ID | Test |
|---|---|
| TI-01 | Manager A lists bookings: only Vendor A rows returned |
| TI-02 | Manager A requests a Vendor B booking by ID: 404 or 403 |
| TI-03 | Manager A edits a Vendor B master: denied |
| TI-04 | Executive A pushes a booking referencing a Vendor B party: `TENANT_MISMATCH` |
| TI-05 | Executive A sends `tenant_id` of B in the payload: ignored, saved under A |
| TI-06 | Sync master pull returns no Vendor B records |
| TI-07 | Exports and reports contain only the user's vendor |
| TI-08 | Queued jobs (notification, summary) never write into another tenant |
| TI-09 | Cache keys do not leak between tenants |
| TI-10 | Admin cross-tenant read is logged |
| TI-11 | Web login refuses Manager and Executive credentials |
| TI-12 | Executive cannot call manager or admin endpoints (403) |

## 4. Offline and sync scenarios

| ID | Scenario | Expected result |
|---|---|---|
| OF-01 | Create booking in airplane mode | Saved instantly, Pending sync, app usable |
| OF-02 | Reconnect with 5 pending bookings | All sync automatically, booking numbers assigned, admin notified 5 times |
| OF-03 | Server saved the booking but the response was lost (timeout), app retries | One booking only (`duplicate` result) |
| OF-04 | Kill the app during sync | On restart, the outbox resumes without loss or duplicates |
| OF-05 | Restart the phone with pending ops | Outbox intact |
| OF-06 | Two devices of the same user | No duplicates, each sees the other's bookings after pull |
| OF-07 | Edit offline, nobody else changes it | Applied, version increments |
| OF-08 | Edit offline while a manager edits online | Conflict shown with both versions, nothing overwritten silently |
| OF-09 | Edit offline after the booking was cancelled elsewhere | Rejected with `BOOKING_CANCELLED`, visible in Sync Center |
| OF-10 | Cancel offline, reason required | Cannot submit without a reason. Syncs and notifies admin with the reason. |
| OF-11 | Cancel offline after a manager processed the booking | Rejected with `BOOKING_LOCKED` for an executive |
| OF-12 | Book for a party deactivated while offline | Accepted and flagged, manager sees the flag |
| OF-13 | Product renamed on the server before an offline booking syncs | Booking keeps the name snapshot from the device |
| OF-14 | Product with bookings: manager tries to rename | `PRODUCT_LOCKED`, offers deactivate |
| OF-15 | Token expired while offline for 35 days | App works offline, login prompt on reconnect, outbox preserved and synced after login |
| OF-16 | User deactivated while offline with pending ops | Ops rejected with `USER_INACTIVE`, listed for the manager. Nothing silently dropped. |
| OF-17 | Device clock set to a past or future date | Server time governs reports. Future date is replaced. |
| OF-18 | Booking made on 31 March, synced on 3 April | Lands in the closing FY database during grace |
| OF-19 | Booking synced after the grace period ended | `FY_CLOSED`, visible to admin for manual assignment |
| OF-20 | Outbox with 500 operations | Syncs in batches of 50 without UI freeze |
| OF-21 | Server returns 500 mid-batch | Ops return to pending, backoff applies, no duplicates |
| OF-22 | App upgrade with pending outbox | Local DB migration keeps all pending ops |
| OF-23 | Logout with pending ops | Blocked with a warning unless confirmed |
| OF-24 | Very slow or flaky network (2G, packet loss) | No corruption, timeouts handled, progress visible |
| OF-25 | Phone storage nearly full | Clear error, no partial writes |

## 5. Functional test highlights

| Area | Checks |
|---|---|
| Hierarchy | Area list filters by beat, parties by area, parent changes keep consistency |
| Booking | One line per product, quantity rules, remarks limit, review screen |
| Numbering | `booking_no` unique and sequential per vendor and FY under concurrent syncs |
| Process and reopen | Lock and unlock behaviour per role |
| Notifications | Push arrives for create and cancel, content correct, tap opens booking |
| Dashboards | Today's count, top products and by-beat match raw data after create, edit and cancel |
| Summary tables | Delta updates equal a full rebuild (reconcile test) |
| FY | Switching FY reads the right database, closed FY is read-only, routing by date |
| Exports | Excel and PDF content matches the filters |
| Product history | Rename history recorded, old bookings keep the old name |

## 6. Performance tests

| Test | Setup | Pass criteria |
|---|---|---|
| Peak sync | 200 virtual users, each pushing 30 ops in batches of 10 to 50 within 15 minutes | p95 `sync/push` under 2 s, no errors, no deadlocks on `booking_counters` |
| Master delta pull | 200 users pulling with no changes | p95 under 300 ms |
| Dashboard under load | Admin dashboard while peak sync runs | p95 under 3 s |
| Large FY | Seed 1 million booking rows | List and report queries stay within targets using indexes |
| Queue | 6,000 notifications and summary jobs | Drained by cron within 10 minutes |
| Hostinger limits | Run the above on the actual plan | Note CPU, memory and process limits hit, and decide the VPS trigger |

## 7. Device and environment matrix

| Item | Coverage |
|---|---|
| Android versions | 8, 10, 12, 14 and current |
| Devices | At least one low-end (2-3 GB RAM), one mid-range, one recent |
| Screen sizes | Small phone (360 dp), large phone, 10-inch tablet |
| Networks | Wi-Fi, 4G, 3G or throttled, offline, airplane mode toggling |
| Browsers (web) | Chrome, Edge, Firefox, Safari |
| Languages | English now. Pseudo-localisation test for long strings. |

## 8. UAT checklist (client)

- [ ] Create vendors, managers, executives
- [ ] Create beats, areas, parties and products
- [ ] Executive logs in and downloads data
- [ ] Executive creates bookings online and offline
- [ ] Offline bookings sync after reconnecting, admin is notified
- [ ] Executive edits and cancels (reason) a booking
- [ ] Manager takes a booking, edits an executive's booking, processes it
- [ ] Product rename is refused after a booking exists
- [ ] Admin sees today's bookings and top-selling products (web and app)
- [ ] Admin receives push notifications for bookings and cancellations
- [ ] FY switcher shows the previous year read-only
- [ ] Exports match on-screen data
- [ ] Reports reviewed and accepted

## 9. Defect handling

| Severity | Definition | Response |
|---|---|---|
| Critical | Data loss, duplicate bookings, tenant leak, cannot log in | Fix before any release |
| High | Core flow blocked, no workaround | Fix before release |
| Medium | Workaround exists | Schedule |
| Low | Cosmetic | Backlog |

Defects are tracked in the issue tracker with steps, device, app version, screenshots and logs.
