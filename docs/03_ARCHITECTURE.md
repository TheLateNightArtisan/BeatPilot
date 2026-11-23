# BeatBook: Architecture

| | |
|---|---|
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |

## 1. System context

```mermaid
flowchart LR
  EX[Executive app] -->|HTTPS| API
  MG[Manager app] -->|HTTPS| API
  AD[Admin app] -->|HTTPS| API
  WEB[Admin web panel] -->|HTTPS| API
  subgraph Hostinger
    API[Laravel API + Filament]
    API --> MDB[(Master DB)]
    API --> FDB[(FY DB 2026-27)]
    API --> FDB2[(FY DB 2025-26)]
    CRON[Cron: scheduler + queue] --> API
  end
  API -->|HTTP v1| FCM[Firebase Cloud Messaging]
  FCM --> AD
  API -.optional phase 2.-> CF[Cloudflare Worker + Durable Object]
  CF -.WebSocket.-> WEB
```

## 2. Multi-tenancy

- **Model:** shared databases, shared schema, `tenant_id` on every tenant row. A vendor is a tenant.
- **Enforcement:** a `BelongsToTenant` trait adds a global scope and fills `tenant_id` on create. The tenant comes from the authenticated user, never from request input.
- **Admin and Super Admin** have no tenant. They query across tenants through an explicit, audited scope bypass, never by default.
- **No database-level isolation** (MySQL has no row-level security). Automated tests that attempt cross-tenant reads and writes are therefore a release gate (see 08_TEST_PLAN).
- **Why not a database per vendor:** about 70 vendors times several years would exhaust the 150-database limit and make migrations painful.

## 3. Database topology

| Database | Holds | Lifetime |
|---|---|---|
| `beatbook_master` | Tenants, users, devices, beats, areas, parties, products, FY routing, summary tables, notifications, sync logs, audit | Permanent |
| `beatbook_fy_2026_27` | Bookings, booking items, booking events, sync operations, booking counters | One per FY, archived after 3 FYs |

Current Hostinger plan: 2 GB per database, 150 databases allowed. Plan for about 5 databases in steady state.

### FY resolution and routing

```mermaid
flowchart TD
  A[Request or sync op] --> B{Has booking_date?}
  B -- new booking --> C[Pick date: device date if plausible, else server date]
  B -- existing booking --> D[Use booking_date from op or request]
  C --> E[Look up fy_databases row covering that date]
  D --> E
  E --> F{Status}
  F -- open or grace --> G[Connect and write]
  F -- readonly or archived --> H[Reject FY_CLOSED]
```

Rules:
- `fy_databases` maps date ranges to database names, so an FY can be split into period shards later by adding rows.
- A new booking uses the device's creation date when it is not in the future by more than 24 hours and not older than the writable window. Otherwise it uses the server's received time. Both are stored.
- After 31 March, the closing FY stays `grace` (writable) for 30 days, then becomes `readonly`.
- Reads for dashboards use summary tables in the master DB. Booking lists and details read the selected FY database.
- Pre-create the next two FY databases in hPanel (same user, same privileges). Do not depend on year-end creation.

## 4. Sync architecture

```mermaid
sequenceDiagram
  participant U as User
  participant A as App (Drift)
  participant S as Laravel API
  participant D as FY DB
  U->>A: Submit booking
  A->>A: Save booking + outbox op (UUID)
  A-->>U: Saved (Pending sync)
  A->>S: POST /sync/push [ops]
  S->>D: Apply op in transaction (idempotent by op_id)
  S-->>A: Per-op result (applied / duplicate / conflict / rejected)
  A->>A: Mark Synced, store booking_no, version
  S->>S: Queue notification + summary update
  A->>S: GET /sync/master?cursor=...
  S-->>A: Delta of masters (including tombstones)
```

Principles:
1. The UI reads and writes only the local database. The network is a background concern.
2. Every change is an **operation** with a unique `op_id`. The server records each applied `op_id`, so a retry returns the stored result.
3. Bookings are created by the device, so the device owns the booking UUID.
4. Edits carry the booking `base_version`. Mismatch means conflict, resolved by the user.
5. Cancel is terminal and wins over later edits.
6. Master data is **server-wins**. The device never edits master data offline.
7. Operations for the same booking are sent and applied in order.

Full contract: 05_API_AND_SYNC.

## 5. Request lifecycle (API)

1. Sanctum authenticates the token and loads the user.
2. Middleware checks the app version header, and role and ability for the route.
3. `ResolveFinancialYear` middleware picks the FY connection from the request or operation and sets the `fy` connection.
4. The tenant scope applies automatically on every tenant model.
5. Controller calls a service. The service runs one FY-database transaction per booking operation.
6. After commit, the service dispatches jobs: summary update, notification, master `has_bookings` flag.
7. The response uses the standard envelope.

Cross-database writes are **not atomic**. Booking commit comes first, and follow-up writes (summaries, product flag) are idempotent jobs with a nightly reconciliation. This is why the booking itself stores name snapshots and does not depend on the master DB being updated.

## 6. Notifications

| Channel | Used for | Notes |
|---|---|---|
| FCM push | Admin app: new booking, cancellation | Sent from a queued job after the booking is committed |
| In-app list | Admin web and app | `notifications` plus `notification_reads` |
| Live dashboard refresh | Admin web | v1: poll every 20-30 s. Phase 2 option: Cloudflare Worker with a Durable Object broadcasting "something changed" events |

The realtime option, if used, only broadcasts change notices. Data always comes from MySQL, so a dropped socket never loses data and polling remains as the fallback.

Notification payload: vendor, actor name and role, booking number or local reference, party, item count, device time, server time, and the cancel reason where relevant. Offline bookings notify at sync time, and the message says so.

## 7. Hosting and scaling path

| Stage | Setup | Trigger to move on |
|---|---|---|
| Pilot and first vendors | Hostinger Premium: Laravel, MySQL, cron-driven queue, file cache, FCM | |
| Growth | VPS (Hostinger VPS, DigitalOcean or Lightsail, Mumbai region): Supervisor queue workers, Redis, optional WebSockets | About 30-40 active vendors, p95 breaches, queue lag, or DB size pressure |
| Scale | Multiple app servers behind a load balancer, managed MySQL with read replica for reports | Sustained load beyond one VPS |

Portability rules: all configuration in `.env`, no shared-hosting-specific code paths, queue and cache drivers swappable.

## 8. Architecture decisions

The decision log is in 13_RISKS_AND_DECISIONS.
