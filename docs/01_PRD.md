# BeatBook: Product Requirements Document (PRD)

| | |
|---|---|
| **Product** | BeatBook (working name) |
| **Version** | 1.0 draft |
| **Date** | 2026-11-23 |
| **Status** | Draft for client review |
| **Related** | 02_TRD, 03_ARCHITECTURE, 04_DATABASE, 05_API_AND_SYNC, 06_DESIGN_SPEC |

## 1. Purpose

BeatBook is a multi-tenant field booking platform. Field staff visit shops (parties) along planned routes (beats and areas) and record product bookings on a phone, with or without internet. Bookings sync automatically to a central database when connectivity returns. Head-office admins monitor everything from a web panel and the mobile app.

## 2. Goals and non-goals

**Goals**
- G1. Booking creation takes under a minute and works 100% offline.
- G2. No booking is ever lost or duplicated, regardless of network quality.
- G3. Admin sees new bookings and cancellations quickly (online bookings: seconds; offline bookings: on sync).
- G4. Supports about 70 vendors and 200+ executives, and can scale beyond that.
- G5. Runs cheaply on the current Hostinger plan, with a clear path to a VPS.

**Non-goals for v1**
- Prices, discounts, taxes, invoicing, payments.
- Delivery, inventory or stock tracking.
- iOS release (code stays iOS-ready).
- GPS tracking and route optimisation.
- Hindi and Gujarati UI (the app is built localisation-ready).

## 3. Glossary

| Term | Meaning |
|---|---|
| **Vendor (tenant)** | A company or distributor with its own users, masters, products and bookings. About 70. |
| **Beat** | A planned sales route. A beat contains many areas. |
| **Area** | A locality inside a beat. An area contains many parties. |
| **Party** | The customer or shop a booking is taken for. |
| **Booking** | One visit's product order: party plus a list of (product, quantity). |
| **Financial year (FY)** | 1 April to 31 March. Each FY has its own bookings database. |
| **Outbox** | The on-device queue of operations waiting to sync. |

Hierarchy: **Vendor → Beat → Area → Party**. Products belong to a vendor.

## 4. Users and roles

| Role | Platform | Scope | Summary |
|---|---|---|---|
| **Super Admin** | Web | System | The developer. Manages tenants, admin accounts, global settings and support. |
| **Admin** | Web and mobile app | All vendors | Client head office. Full management on web, monitoring on the app. |
| **Booking Manager** | Mobile app only | One vendor | Takes bookings, manages that vendor's team and masters, reviews and processes bookings. |
| **Booking Executive** | Mobile app only | One vendor | Takes bookings in the field, offline-first. |

The web panel accepts only Admin and Super Admin logins. One Flutter app serves Admin, Manager and Executive, and the login decides which screens appear.

### Capability matrix

| Capability | Executive | Manager | Admin | Super Admin |
|---|:-:|:-:|:-:|:-:|
| Create booking (offline-capable) | Yes | Yes | No | No |
| Edit own booking (until processed) | Yes | Yes | No | No |
| Cancel own booking (reason required) | Yes | Yes | No | No |
| Edit or cancel executives' bookings in own vendor | No | Yes | Yes (web) | Yes |
| Mark booking processed / reopen | No | Yes | Yes | Yes |
| View bookings | Own | Own vendor | All vendors | All |
| Manage beats, areas, parties | No | Own vendor (online) | All vendors (web) | All |
| Manage products | No | Own vendor (online) | All vendors (web) | All |
| Manage executives | No | Own vendor (online) | All (web) | All |
| Manage managers | No | No | Yes (web) | Yes |
| Manage vendors | No | No | Yes (web) | Yes |
| Manage admins and system settings | No | No | No | Yes |
| Dashboard and reports | No | Own vendor | All vendors | All |
| Receive booking and cancellation alerts | No | Optional | Yes | No |
| Switch financial year | No | Read-only past FYs | Yes | Yes |

## 5. Functional requirements

Priority: **M** = must (v1), **S** = should (v1 if time allows), **C** = could (later).

### 5.1 Authentication and access

| ID | Requirement | Pri |
|---|---|---|
| AUTH-01 | Login with username and password. The role decides the screens shown. | M |
| AUTH-02 | A signed-in user stays signed in offline for the token lifetime (30 days, renewed on use). | M |
| AUTH-03 | Admin or Manager can deactivate a user. Access ends at the user's next server contact. | M |
| AUTH-04 | Manager or Admin can reset an executive's password. Force change on first login. | M |
| AUTH-05 | Optional app lock with PIN or biometric. | S |
| AUTH-06 | Web login refuses Manager and Executive accounts. | M |

### 5.2 Master data

| ID | Requirement | Pri |
|---|---|---|
| MST-01 | Admin creates, edits and deactivates vendors. | M |
| MST-02 | Admin creates managers and executives. Managers create executives in their vendor. | M |
| MST-03 | Beats: add, edit, deactivate per vendor. | M |
| MST-04 | Areas: add, edit, deactivate, each under one beat. | M |
| MST-05 | Parties: name, owner or contact person, phone, address, notes. Each under one area. | M |
| MST-06 | Products are per vendor: name, unit, sort order, active flag. About 25 per vendor initially. | M |
| MST-07 | **Product rename and delete rule:** once any booking line references a product, its name cannot change and it cannot be deleted. It can only be deactivated. | M |
| MST-08 | Masters are never hard-deleted. Deactivation hides them from new bookings but keeps history. | M |
| MST-09 | Bulk import of parties from Excel or CSV (web). | S |
| MST-10 | Assign executives to specific beats (otherwise all beats of the vendor are visible). | C |

### 5.3 Booking

| ID | Requirement | Pri |
|---|---|---|
| BKG-01 | Create a booking by selecting Beat, then Area (filtered by beat), then Party (searchable), then products with quantities. | M |
| BKG-02 | Works fully offline. The booking is saved locally and shows a Pending sync status. | M |
| BKG-03 | A product can appear once per booking. Quantity must be a positive whole number. At least one line is required. | M |
| BKG-04 | Optional remarks (up to 500 characters). | M |
| BKG-05 | Review screen before submit, with a confirmation. | M |
| BKG-06 | Edit a booking (header, items, remarks) until it is marked processed. Works offline. | M |
| BKG-07 | Cancel a booking with a mandatory reason. Works offline. Cancelled is a terminal state. | M |
| BKG-08 | The server assigns a readable booking number per vendor and FY (e.g. `BB-2627-000123`) at sync. Until then the device shows a short local reference. | M |
| BKG-09 | Managers and Admin can mark a booking processed. Executives can no longer edit or cancel it. Managers and Admin can reopen it. | M |
| BKG-10 | Booking list and detail with status chips: Pending sync, Synced, Failed, Cancelled, Processed. | M |
| BKG-11 | Every booking records who created it (user and role) and who it is attributed to for reports. | M |
| BKG-12 | A manager can book on behalf of a chosen executive or for themselves. | S |
| BKG-13 | Full change history on each booking (created, edited, cancelled, processed, reopened). | M |

### 5.4 Offline and sync

| ID | Requirement | Pri |
|---|---|---|
| SYN-01 | The app is usable offline from first login onward, using locally stored masters. | M |
| SYN-02 | Pending operations sync automatically when connectivity returns, with retry and backoff. | M |
| SYN-03 | Retries never create duplicate bookings (idempotent operations). | M |
| SYN-04 | Master data is pulled as deltas and applied locally. | M |
| SYN-05 | Conflicts are detected by booking version and shown to the user for review. | M |
| SYN-06 | Sync Center screen with pending, failed and synced counts and a retry action. | M |
| SYN-07 | Items rejected by the server are never silently dropped. They stay visible with a reason until the user resolves them. | M |
| SYN-08 | An offline booking for a party or product that was deactivated meanwhile is **accepted and flagged** for manager review. | M |
| SYN-09 | Devices report pending count and last sync time so Admin can see executives with unsynced work. | S |

### 5.5 Notifications

| ID | Requirement | Pri |
|---|---|---|
| NTF-01 | Admin gets a push notification when the server receives a new booking. | M |
| NTF-02 | Admin gets a notification on every cancellation, including the reason. | M |
| NTF-03 | Notifications state the actor, role, vendor and, for offline bookings, the original device time. | M |
| NTF-04 | In-app notification list with read and unread state, on app and web. | M |
| NTF-05 | Manager notifications for their vendor (configurable). | C |

### 5.6 Dashboard and reports

| ID | Requirement | Pri |
|---|---|---|
| RPT-01 | Admin dashboard: today's bookings, cancellations, pending syncs, active executives. | M |
| RPT-02 | Top-selling products by day, week and month, filterable by vendor. | M |
| RPT-03 | Bookings by vendor, beat, area, executive and date range. | M |
| RPT-04 | Booking list filters: date, vendor, beat, area, party, executive, status. | M |
| RPT-05 | Export to Excel and PDF. On the app, share through the system share sheet. | M |
| RPT-06 | Manager dashboard in the app, scoped to their vendor. | M |
| RPT-07 | Live refresh of the dashboard (polling every 20-30 s in v1). | S |

### 5.7 Financial year

| ID | Requirement | Pri |
|---|---|---|
| FY-01 | Each FY has its own bookings database. Master data is shared across FYs. | M |
| FY-02 | Admin can switch the FY and review that year's data, read-only for closed years. | M |
| FY-03 | A grace period after 31 March keeps the closing FY writable so late offline syncs land correctly. | M |
| FY-04 | Year-end close runbook and tooling (see 10_BACKUP_RETENTION). | M |
| FY-05 | Data older than 3 FYs is archived off-server and can be dropped after sign-off. | S |

## 6. Key user stories and acceptance criteria

**US-1 Offline booking (Executive).** Given the phone is in airplane mode, when I submit a booking, it saves instantly, appears in My Bookings as Pending sync, and I can start another booking immediately.

**US-2 Auto sync.** Given I have 5 pending bookings, when the phone reconnects, they sync without my action, each shows Synced with a booking number, and the Admin is notified for each.

**US-3 No duplicates.** Given a sync request times out after the server saved the booking, when the app retries, exactly one booking exists.

**US-4 Edit conflict.** Given I edited a booking offline and my manager edited the same booking online, when I sync, my change is not silently applied; I see a review screen with both versions.

**US-5 Cancel.** Given I cancel a booking, I must enter a reason, the booking becomes Cancelled and cannot be edited, and the Admin receives a notification with the reason.

**US-6 Product lock.** Given a product has at least one booking in any year, when a manager tries to rename it, the system refuses and offers to deactivate or add a new product.

**US-7 Tenant isolation.** Given I am a manager of Vendor A, I can never see or change Vendor B's data through the app or the API.

**US-8 FY switch.** Given I am an Admin, when I choose FY 2025-26, I see that year's bookings and reports and cannot edit them once the FY is closed.

**US-9 Stale master data.** Given I book for a party that was deactivated while I was offline, when I sync, the booking is accepted and flagged, and my manager sees a flag to review.

## 7. Non-functional requirements (summary)

Full detail is in 02_TRD. Highlights:
- Opening the booking screen and saving a booking must not depend on the network.
- Sync of 50 operations completes in under 5 seconds on a typical 4G connection.
- 200 executives syncing during a peak window must not degrade the admin dashboard.
- Tenant data isolation enforced on the server and covered by automated tests.
- Android 8.0 (API 26) and above for v1.

## 8. Success metrics

| Metric | Target |
|---|---|
| Bookings lost or duplicated | 0 |
| Offline bookings synced within 5 minutes of reconnecting | at least 99% |
| Crash-free sessions | at least 99.5% |
| Median time to complete a booking | under 60 s |
| Admin dashboard load time (p95) | under 3 s |

## 9. Assumptions

| ID | Assumption |
|---|---|
| A-01 | "Vendor" means tenant. "Party" is the customer or shop. |
| A-02 | One client organisation. The Admin is its head office and sees all vendors. |
| A-03 | Quantities are positive whole numbers. Fractional units (kg, litres) are not needed. (See OQ-03.) |
| A-04 | Editable until processed. Processing is done by a manager or admin. |
| A-05 | Managers manage beats, areas, parties, products and executives of their own vendor, online only. |
| A-06 | Executives see all beats of their vendor in v1. |
| A-07 | No prices or invoicing in v1. |
| A-08 | Android first. |

## 10. Open questions

See 13_RISKS_AND_DECISIONS, section "Open questions".
