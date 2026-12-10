# BeatPilot Release Notes

All notable releases of **BeatPilot Enterprise** (`BeatPilotAPI` + `BeatPilot-App`) are documented here. See [VERSIONING.md](VERSIONING.md) for semantic versioning and branching rules.

---

## v1.2.0 (`1.2.0+8`) — A4 Landscape Booking Register Export (PDF & Excel), Optional Area & Collection Amount

### Highlights
- **Daily / Weekly / Monthly Booking Register Export (`A4 Landscape PDF` & `Excel .xlsx`):**
  - Renders the two-part register matrix layout across active tenant products (22–25 items fit comfortably per A4 Landscape sheet width with vertical rotated headers; `>25` items paginate automatically across continuation sheets).
  - Supports **`Daily`**, **`Weekly`** (day-by-day), and **`Monthly`** (day-by-day) periods with **Auto-Pack Day Layout** (`auto_pack`) that fits multiple lighter days onto one A4 Landscape sheet, plus a `One Day Per Page` option.
  - Supports **Main + Loose Quantity Notation**: `3` (full units), `0.12` / `0.24` (loose pieces), and `1.12` (mixed full + loose), with `pack_size` rollover in Daily Sub-Totals and Period Grand Totals alongside total **Collection Amount (`₹`)**.
  - **Role Scoping & Offline Support:** Admins and Managers can filter by **All Executives** or a single Executive + optional Beat; Executives can export their own orders **online or completely offline** directly on their phone, and save via Android SAF or **Share via WhatsApp / Email** (`SharePlus`).
  - Added Filament Web Portal page **Daily Booking Register** (`/admin/booking-register-export`).
- **Beat Required, Area Optional:**
  - `parties.area_id`, `bookings.area_id`, and `bookings.area_name` are now optional (`nullable`), allowing retailers and bookings directly under a Beat without mandatory Sub-Area creation. Export sheets automatically hide the `AREA` column when no orders carry an Area.
- **Rupee Collection Amount (`₹`) on Order Submission:**
  - Added optional **Collection Amount in ₹** on the Order Review screen (`bookings.collection_amount`), stored offline cleanly, synced via `booking.create` / `booking.edit`, shown in Booking History/Details, and totaled in exports.

---

## v1.1.0 (`1.1.0+7`) — Session Enforcement, Data Epoch Reset & Option B Quarantine Rescue

### Highlights
- **Immediate Force Logout Enforcement (`EnsureActiveSession`):**
  - Added server middleware guarding every authenticated `/api/v1/*` route to reject revoked tokens (`401 SESSION_REVOKED`), deactivated/deleted users (`401 USER_INACTIVE`), and inactive/removed vendors (`401 TENANT_INACTIVE`).
  - Added **Force Logout** and **Force Logout All** controls across the mobile app (**Booking Executives** screen), Filament Admin Portal (**Users** & **Tenants**), and CLI (`php artisan beatpilot:force-logout`).
- **Automatic Stale-Cache Reset (`data_epoch`):**
  - Added `tenants.data_epoch` (returned on `/auth/login`, `/me`, and `/sync/master`).
  - Added `php artisan beatpilot:truncate-data --keep-users --force-logout` to wipe operational and master tables while retaining user accounts and incrementing `data_epoch`.
  - When a mobile device sees a changed `data_epoch`, `MasterCacheService` and `BookingRepository` automatically clear stale master catalogs and synced booking caches while preserving genuine unsynced offline outbox items.
- **Option B Quarantine Rescue for Deactivated Executives:**
  - Added `POST /api/v1/sync/quarantine-rescue` so an executive deactivated while offline automatically uploads pending `booking.create` orders captured *before* deactivation (`device_created_at <= deactivated_at + 120s`) into `quarantined` status (`status = 'quarantined'`, excluded from reports/summaries until reviewed) and alerts Admins (`booking.quarantined`), then wipes local caches and redirects to `/login`.
  - **Whole-Vendor Removal Hard Block:** If the entire vendor tenant is inactive or removed, `quarantine-rescue` returns `403 TENANT_INACTIVE`, refusing rescue and clearing all local device caches/outbox immediately.
  - Added **Quarantined Orders** review screen (`/bookings/quarantined`) with Approve/Discard workflow plus amber review banners on the Admin & Manager dashboards and notification deep-links.

### Fixes & Reliability Improvements (v1.0.x → v1.1.0)
- **Cancelled Booking Visibility:** Cancelled bookings are excluded from default active booking feeds, executive histories, sync caches, and local pending outboxes immediately across both Admin and Executive views.
- **Admin Notification Popups & Background Push Delivery:** Restored FCM HTTP v1 dispatch (`FIREBASE_CREDENTIALS`) and Android high-importance `beatpilot_orders_channel` popups when orders are submitted, cancelled, or quarantined—even when the app is minimized or closed.
- **Offline Master Cache & Durable Sync:** Pre-syncs Beats, Areas, Parties, and Products into `MasterCacheService` so field executives can create orders with zero internet and sync automatically upon reconnection.
- **Master Data Editing & Brand Refresh:** Added in-app edit dialogs for Beats, Areas, Products, Parties, and Executives alongside refreshed BeatPilot launcher icons, splash artwork, and notification badges.

---

## v1.0.2 (`1.0.2+6`) — Enterprise Security, Dashboards & Multi-DB Release

### Summary
- Multi-tenant MySQL architecture separating `beatpilot_master` and per-FY databases (`beatbook_fy_YYYY_YY`).
- Day-Zero security hardening: 2/min auth throttling, 3-strike 15m/5m lockouts, BOLA/IDOR guards, CSV formula-injection neutralization, DPDP Act (2023) export and erasure endpoints.
- Role-adaptive dashboards for Super Admin, Head Office Admin, Manager, and Executive roles with CSV bulk upload support.
