# BeatPilot User & Operations Guide

Welcome to **BeatPilot Enterprise**. This guide covers daily workflows for **Booking Executives**, **Head Office Admins / Managers**, and **System Administrators**.

---

## 1. Getting Started & Security Login

1. **First Login:**
   - Open the BeatPilot app and enter your **Username** (assigned by your Head Office Admin) and your **Password** or **6-Digit MPIN**.
   - If logging in for the first time with an MPIN invite, follow the on-screen **Set MPIN** prompt.
2. **Account Lockout Protection:**
   - Failed verification attempts trigger a live cooldown banner (rate-limited at **2 attempts/minute**, escalating to a **15-minute** or **5-minute** lockout after 3 wrong attempts).
3. **Profile, Password & MPIN Management:**
   - Open **Profile** (top-right user icon or bottom nav tab) to update your Password or 6-digit MPIN, export personal data (`DPDP`), or request account deletion.

---

## 2. Field Executive Workflow (Online & Offline Ordering)

### Preparing for Offline Routes
- Connect to mobile data or Wi-Fi at the start of your shift and open BeatPilot (or open **Sync Center** → **Sync Now**).
- BeatPilot caches all active **Route Beats**, **Areas**, **Retailer Parties**, and **Products** locally on your device.

### Taking an Order (Works With or Without Internet)
1. Tap **New Order** (or the center **Book** tab).
2. Select the **Beat**, **Area**, and **Retailer / Party**.
   - Need to add a new shop during a beat visit? Use **Add Party** directly from the party selector.
3. Add **Products** using the quantity controls (full & loose units supported) and review optional **Remarks**.
4. Tap **Submit Order**:
   - **Online:** Immediately uploads to Head Office, assigns an official order number (`BB-YYYY-...`), and triggers an instant push notification to your Admin/Manager.
   - **Offline:** Saves safely into the encrypted **Pending Outbox** on your phone and displays in **Sync Center**. As soon as internet connectivity returns, BeatPilot uploads queued orders automatically.

### Cancelling an Order
- Open **Booking History**, select an active order, and tap **Cancel Order** with a brief reason.
- **Online:** Cancels on the server immediately, notifies your Admin/Manager (`booking.cancelled`), and clears the order from active views.
- **Offline Pending Order:** Removes the pending item from your local outbox before sync occurs.

---

## 3. Admin & Manager Workflow

### Live Dashboard & Analytics
- View **Today / This Week / This Month** sales KPIs, unit volume bar charts, top ordered items, and top retailers.
- Tap any KPI card or **Enterprise Master Data** row to jump directly to management screens.

### Managing Master Data (Create, Edit, & Bulk CSV Upload)
- **Beats & Areas, Products, Retailers/Parties, and Booking Executives** can be created individually, edited by tapping any row/pencil icon, or imported in bulk via **Upload CSV** (`File Picker` or pasted CSV text using built-in sample templates).

### Background & Popup Notifications
- Admins and Managers receive instant push alerts for:
  - **New Orders** (`booking.created`)
  - **Order Cancellations** (`booking.cancelled`)
  - **Quarantined Offline Orders** (`booking.quarantined`)
- Notifications pop up automatically even when BeatPilot is minimized or closed (ensure Android notification permissions are enabled for BeatPilot). Tap any alert in the **Bell** icon screen to view details or open quarantined reviews.

### Force Logout & Staff Session Governance
Open **Booking Executives** (`/master/executives`) from your dashboard:
- **Force Logout Single Executive:** Tap the red **Logout icon** next to any executive to revoke their active tokens immediately.
- **Force Logout All Staff:** Tap the **Logout icon** in the top-right AppBar to revoke sessions for all staff and other admins in your business (your current session remains signed in).
- **Normal Force Logout vs. Deactivation:**
  - If an active executive is force-logged out while holding pending offline orders (`409 USER_STILL_ACTIVE`), their queued offline orders remain safely on their device and sync once they sign back in.
  - If an executive is marked **Inactive** or removed, pre-removal offline orders are rescued into Admin Quarantine (`quarantined`) before the device wipes local caches and logs out.

### Option B Quarantine Review (Deactivated Staff Offline Orders)
- If an executive is deactivated while offline with unsynced pre-removal orders on their phone, the moment their app reconnects it rescues those eligible orders to the server with status **`quarantined`** and logs the executive out after wiping local caches.
- **Reviewing Quarantined Orders:**
  1. On your dashboard, tap the amber **Quarantined Orders Need Review** banner (or tap the **Order Quarantined** push notification).
  2. Inspect the retailer, executive name, capture timestamp, and line items.
  3. Choose **Approve Order** (promotes order to `active` and updates daily summaries/reports) or **Discard** (permanently cancels and excludes from reports).
- **Whole-Vendor Deactivation:** If the entire organization/tenant is deactivated or removed, no Admin exists to review orders; quarantine rescue is blocked (`403 TENANT_INACTIVE`) and all devices immediately wipe local caches and log out.

---

## 4. System Administrator CLI & Truncation Operations (`BeatPilotAPI`)

For server maintenance via SSH inside `BeatPilotAPI/`:

- **Migrate master & all FY databases:**
  ```bash
  php artisan migrate --path=database/migrations/master --force
  php artisan beatpilot:fy:migrate --all
  ```
- **Force logout users from CLI:**
  ```bash
  php artisan beatpilot:force-logout --user=<user_id>
  php artisan beatpilot:force-logout --tenant=<tenant_id>
  php artisan beatpilot:force-logout --all
  ```
- **Truncate operational & master tables while keeping user accounts:**
  ```bash
  php artisan beatpilot:truncate-data --keep-users --force-logout --force
  ```
  - Clears bookings, sync logs, daily summaries, beats, areas, parties, and products while preserving `tenants` and `users`.
  - Increments `tenants.data_epoch` so mobile apps purge stale offline master and synced booking caches automatically.
  - Pass `--force-logout` alongside it to also revoke all active mobile sessions cleanly.
