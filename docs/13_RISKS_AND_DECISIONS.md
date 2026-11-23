# BeatBook: Risks, Decisions and Open Questions

Last updated: 2026-11-23

## 1. Decision log

| ID | Date | Decision | Reason |
|---|---|---|---|
| D-01 | 2026-11-23 | Vendor = tenant. Party = customer or shop. | Confirmed by client |
| D-02 | 2026-11-23 | Hierarchy Vendor, Beat, Area, Party | Small towns cover several areas in one beat |
| D-03 | 2026-11-23 | Products are per vendor, no shared catalogue | Client decision |
| D-04 | 2026-11-23 | A product cannot be renamed or deleted once any booking exists | Client rule. Enforced through `has_bookings`, which never resets. |
| D-05 | 2026-11-23 | Booking edit allowed until processed. Cancel needs a reason and notifies Admin. | Client rule |
| D-06 | 2026-11-23 | Laravel backend and Filament admin web | Developer preference and existing Hostinger plan |
| D-07 | 2026-11-23 | MySQL 8 with UUIDv7 keys, tenant scope in code | Developer preference. No row-level security in MySQL, so tests are a release gate. |
| D-08 | 2026-11-23 | Flutter app for Admin, Manager and Executive. Web is Admin and Super Admin only. | Client decision |
| D-09 | 2026-11-23 | Managers can create bookings | Client decision |
| D-10 | 2026-11-23 | Database per financial year plus a permanent master DB, routed by date | Client decision. 150 databases at 2 GB each allowed. |
| D-11 | 2026-11-23 | FY routing table supports period shards | Protects against 2 GB overflow without code changes |
| D-12 | 2026-11-23 | FY databases use BINARY(16) UUIDs and name snapshots | Smaller size, self-contained history |
| D-13 | 2026-11-23 | Offline conflicts: bookings use versions, masters are server-wins, cancel is terminal | Simple and predictable |
| D-14 | 2026-11-23 | Offline booking for a deactivated party or product is accepted and flagged | Field order was legitimate |
| D-15 | 2026-11-23 | Production on Hostinger Premium now. Free hosts only for staging. VPS at 30-40 vendors or when limits bite. | Reliability for a paying client |
| D-16 | 2026-11-23 | Keep MySQL for production. Free Postgres tiers are not used for production. | Latency, limits, pause behaviour and no backups on some free tiers |
| D-17 | 2026-11-23 | Live updates v1: polling. Optional Cloudflare Durable Object later. | Shared hosting has no WebSockets |
| D-18 | 2026-11-23 | Retention: 3 FYs live or archived, summaries kept forever. Period to be confirmed with the client's accountant. | Client direction, to be validated |
| D-19 | 2026-11-23 | Working app name: BeatBook | Matches client vocabulary. Trademark and domain checks pending. |
| D-20 | 2026-11-23 | Android first, English first, no prices in v1 | Scope control |

## 2. Open questions

| ID | Question | Why it matters | Default if unanswered |
|---|---|---|---|
| OQ-01 | Is the Admin one head office for all vendors, or does each vendor have its own admin? | Dashboard scope and permissions | One head office (A-02) |
| OQ-02 | After a booking is submitted, who may edit it and until when? Is "processed" the right cut-off? | Edit window rule | Until a manager or admin marks it processed |
| OQ-03 | Are quantities always whole numbers? Any units like kg or litres? | Data type and UI | Whole numbers |
| OQ-04 | Which party fields are needed (GSTIN, credit limit, category, GPS)? | Schema and forms | Name, owner, phone, address, notes |
| OQ-05 | Should an executive see all beats or only assigned beats? | Master sync and privacy | All beats of the vendor |
| OQ-06 | Can a manager see and edit other managers' bookings in the same vendor? | Permissions | Yes, within the vendor |
| OQ-07 | Expected bookings per executive per day and peak times | Capacity and hosting | 30 per day |
| OQ-08 | How long must booking records be kept legally or for audit? | Retention and purge | 3 years working assumption |
| OQ-09 | Should the Admin be notified for manager bookings too? Should managers be notified for their vendor? | Notification rules | Admin yes, managers optional |
| OQ-10 | Is a daily or on-demand bookings export needed for WhatsApp or email sharing? | Reports | Yes, PDF and Excel share |
| OQ-11 | Are Hindi or Gujarati needed at launch? | Effort | Later phase |
| OQ-12 | iOS needed for launch? | Effort and accounts | Android first |
| OQ-13 | Who owns the Play Store, Firebase and domain accounts? | Access and handover | Client owns them, developer has admin access |
| OQ-14 | Who pays for hosting and third-party costs, and when does the VPS upgrade happen? | Commercial | Hosting by developer until revenue, then reviewed |

## 3. Risk register

Likelihood and impact: L (low), M (medium), H (high).

| ID | Risk | L | I | Mitigation | Owner |
|---|---|---|---|---|---|
| R-01 | Offline sync loses or duplicates bookings | M | H | Client UUIDs, `op_id` idempotency, outbox never deleted before confirmation, extensive scenario tests | Dev |
| R-02 | Cross-tenant data leak (no DB-level isolation in MySQL) | M | H | Global scope, no raw queries, isolation suite as a release gate, code review | Dev |
| R-03 | Shared hosting limits: cron frequency, memory, execution time, process limits | M | M | Verify in hPanel first, batch sync, keep jobs small, VPS plan ready | Dev |
| R-04 | One FY database exceeds 2 GB before year end | M | M | Size alerts, lean schema, BINARY(16), period shards by routing row | Dev |
| R-05 | Weekly hosting backups lose up to 7 days of data | M | H | Daily off-site encrypted backups, monthly restore test | Dev |
| R-06 | Late offline syncs after FY close | M | M | 30-day grace, Sync monitor, `FY_CLOSED` handling with manual assignment | Dev |
| R-07 | Product renamed just before an offline booking syncs | L | L | Name snapshots on booking lines | Dev |
| R-08 | Device clock manipulation | M | L | Server time authoritative, future dates replaced | Dev |
| R-09 | Cross-database writes are not atomic (booking commit versus summaries or flags) | M | M | Idempotent follow-up jobs, nightly reconcile, snapshots on the booking itself | Dev |
| R-10 | Push notification delay on cron-driven queue | H | L | Accept up to about 1 minute in v1, inline push for the key event, VPS later | Dev |
| R-11 | Scope creep (prices, invoicing, GPS) | H | M | SOW exclusions and change-request process | PM |
| R-12 | Field users offline for long periods, token expiry and device loss | M | M | 30-day tokens renewed on use, encrypted local DB, remote deactivation | Dev |
| R-13 | Conflicting edits between manager and executive confuse users | M | M | Clear conflict screen, processed lock, history timeline | UX |
| R-14 | Free-tier or third-party service terms change | M | M | Production avoids free tiers. Services kept swappable. | Dev |
| R-15 | Single developer dependency | M | H | Documentation pack, standard stack, repository access for the client | Dev |
| R-16 | Legal obligations around personal data and record retention | M | M | Legal review before launch, privacy notice, confirm retention period | Client |
| R-17 | Play Store account or policy delays | M | M | Start account setup early, use internal testing first | Client |
| R-18 | Low-end Android devices slow or low on storage | M | M | Test on low-end devices, keep UI lean, limit local history window | QA |

## 4. Change control

Any change to scope, rules or data model is recorded here as a new decision (D-xx), the affected documents are updated in the same change, and the roadmap is re-estimated if effort changes.
