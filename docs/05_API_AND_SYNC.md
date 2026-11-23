# BeatBook: API and Sync Contract

| | |
|---|---|
| **Version** | 1.0 draft |
| **Base URL** | `https://api.<your-domain>/api/v1` |
| **Date** | 2026-11-23 |

## 1. Conventions

- JSON over HTTPS only. UTF-8.
- Auth: `Authorization: Bearer <token>` (Sanctum).
- Required headers on mobile: `X-Device-Id`, `X-App-Version`, `X-Platform`.
- Times: ISO 8601 UTC with microseconds. Dates `YYYY-MM-DD` (IST business dates).
- IDs: canonical UUID strings.
- Pagination: `?limit=50&cursor=<opaque>`. Responses include `next_cursor`.
- If the app version is below the minimum, the server returns `426 Upgrade Required` with code `APP_UPGRADE_REQUIRED`.

### Response envelope
```json
{ "data": { }, "meta": { "server_time": "2026-11-23T10:15:30.123456Z" } }
```

### Error envelope
```json
{ "error": { "code": "VALIDATION_FAILED", "message": "Quantity must be at least 1", "details": { "items.0.quantity": ["min:1"] } } }
```

### Error codes

| Code | HTTP | Meaning |
|---|---|---|
| AUTH_INVALID | 401 | Wrong credentials |
| TOKEN_EXPIRED | 401 | Token expired or revoked. The app keeps the outbox and asks for login. |
| USER_INACTIVE | 403 | Account deactivated |
| FORBIDDEN | 403 | Role not allowed |
| TENANT_MISMATCH | 403 | Referenced record belongs to another vendor |
| VALIDATION_FAILED | 422 | Field errors |
| VERSION_CONFLICT | 409 | Base version is older than the server version |
| BOOKING_CANCELLED | 409 | Booking is cancelled (terminal) |
| BOOKING_LOCKED | 409 | Booking is processed. Only a manager or admin may change it. |
| FY_CLOSED | 409 | Target financial year is read-only |
| PRODUCT_LOCKED | 409 | Product has bookings and cannot be renamed or deleted |
| RATE_LIMITED | 429 | Too many requests |
| APP_UPGRADE_REQUIRED | 426 | App too old |

## 2. Endpoints

### 2.1 Auth

| Method and path | Roles | Description |
|---|---|---|
| POST `/auth/login` | public | Body: username, password, device info. Returns token, user, role, tenant, `min_app_version`, `fy_current`. |
| POST `/auth/refresh` | any | Rotates the token and extends expiry (30 days). |
| POST `/auth/logout` | any | Revokes the token. The app warns first if the outbox is not empty. |
| GET `/me` | any | Profile and permissions. |
| POST `/me/password` | any | Change password. |
| POST `/devices` | any | Register or update the FCM token. |
| POST `/devices/heartbeat` | any | Body: `pending_ops`, `last_sync_at`, `app_version`. |

The web panel uses Filament's own session login, limited to Admin and Super Admin.

### 2.2 Sync

#### GET `/sync/master?cursor=...`
Returns changes (including tombstones) for the user's vendor.
```json
{
  "data": {
    "beats":    { "items": [ {"id":"...","name":"North","is_active":true,"updated_at":"...","deleted_at":null} ], "cursor": "c1" },
    "areas":    { "items": [], "cursor": "c2" },
    "parties":  { "items": [], "cursor": "c3" },
    "products": { "items": [], "cursor": "c4" },
    "users":    { "items": [], "cursor": "c5" },
    "has_more": false
  }
}
```
Per-table cursors. `users` is returned to managers only (executive list for "book on behalf of"). The first sync has no cursor and may take several pages. Clients apply items as upserts and rewind each cursor by 5 seconds on the next call.

#### POST `/sync/push`
Body: up to 50 operations, in the order created.
```json
{
  "ops": [
    {
      "op_id": "0192f0aa-...-uuid7",
      "type": "booking.create",
      "booking_id": "0192f0ab-...-uuid7",
      "device_created_at": "2026-11-23T08:41:12.000000Z",
      "payload": {
        "beat_id": "...", "area_id": "...", "party_id": "...",
        "executive_id": "...",
        "remarks": "Deliver before noon",
        "items": [
          { "item_id": "uuid7", "product_id": "...", "product_name": "Product A", "unit": "box", "quantity": 12 }
        ]
      }
    },
    {
      "op_id": "uuid7", "type": "booking.edit", "booking_id": "...",
      "booking_date": "2026-11-23", "base_version": 1,
      "device_created_at": "...", "payload": { "...": "same shape as create" }
    },
    {
      "op_id": "uuid7", "type": "booking.cancel", "booking_id": "...",
      "booking_date": "2026-11-23", "device_created_at": "...",
      "payload": { "reason": "Shop closed, order withdrawn" }
    }
  ]
}
```

Response, one result per op, in the same order:
```json
{
  "data": {
    "results": [
      { "op_id": "...", "status": "applied", "booking_id": "...", "booking_no": "BB-2627-000123",
        "booking_date": "2026-11-23", "version": 1, "flags": [] },
      { "op_id": "...", "status": "conflict", "error_code": "VERSION_CONFLICT",
        "server_booking": { "...": "full current booking" } },
      { "op_id": "...", "status": "rejected", "error_code": "BOOKING_LOCKED", "message": "Booking already processed" },
      { "op_id": "...", "status": "duplicate", "original": { "status": "applied", "version": 2 } }
    ]
  }
}
```

Statuses: `applied`, `duplicate` (already applied earlier, original result returned), `conflict`, `rejected`.
The HTTP status is 200 even when some operations fail. Only request-level problems (auth, malformed body) return 4xx.

#### GET `/sync/bookings?fy=2026-27&cursor=...`
Pulls booking changes for the device. Executives receive their own bookings, managers the vendor's bookings. The first sync pulls the last 30 days (configurable) of the current FY. The cursor is `(updated_at, id)`.

### 2.3 Bookings (online)

| Method and path | Roles | Description |
|---|---|---|
| GET `/bookings` | M, A | Filters: fy, date_from, date_to, beat_id, area_id, party_id, executive_id, status, tenant_id (admin only). |
| GET `/bookings/{id}?booking_date=` | E (own), M, A | Detail with items and events. |
| POST `/bookings/{id}/process` | M, A | Mark processed. |
| POST `/bookings/{id}/reopen` | M, A | Reopen a processed booking. |

Creating, editing and cancelling go through `/sync/push` even when online, so there is one code path. The app calls push immediately after saving locally.

### 2.4 Masters (online only)

Standard REST for `/beats`, `/areas`, `/parties`, `/products`, `/executives`, `/managers` (admin only), `/vendors` (admin only).

| Rule | Behaviour |
|---|---|
| Tenant | Managers act in their own vendor only. Admin passes `tenant_id`. |
| Delete | Maps to deactivation (`is_active=false`) and soft delete. |
| `PATCH /products/{id}` with a new name | `409 PRODUCT_LOCKED` if `has_bookings` is true. Otherwise allowed and written to `product_name_history`. |
| `DELETE /products/{id}` | Same lock rule. |

### 2.5 Dashboard and reports

| Method and path | Roles | Description |
|---|---|---|
| GET `/dashboard/summary?fy=&tenant_id=` | M, A | Today's bookings, cancelled, pending syncs, active executives. |
| GET `/dashboard/top-products?period=day, week or month&tenant_id=` | M, A | From summary tables. |
| GET `/reports/bookings` | M, A | Aggregates by vendor, beat, area, executive, date. |
| POST `/reports/export` | M, A | Queues an Excel or PDF export. Poll `GET /reports/export/{id}` for the file URL. |

### 2.6 Notifications

| Method and path | Roles | Description |
|---|---|---|
| GET `/notifications` | A, M | Paginated list with `read` flag. |
| POST `/notifications/{id}/read` | A, M | Mark read. |
| POST `/notifications/read-all` | A, M | |

Push payload (FCM data message): `type` (`booking.created` or `booking.cancelled`), `booking_id`, `booking_date`, `tenant_id`, plus the display text.

### 2.7 Financial years

| Method and path | Roles | Description |
|---|---|---|
| GET `/fy` | A, M | Available FYs with status. |

Admin FY close tooling is on the web panel and CLI (see 10_BACKUP_RETENTION).

## 3. Operation rules (server)

### 3.1 booking.create
1. Verify the user's role may create bookings, and that beat, area and party belong to the user's tenant and to each other.
2. Choose `booking_date`: use `device_created_at` (converted to IST) if it is no more than 24 hours in the future and inside a writable FY window. Otherwise use server time. Store both.
3. Resolve the FY database from `booking_date`. If it is not `open` or `grace`, reject with `FY_CLOSED` and log for admin attention.
4. In one transaction: check `sync_operations` for `op_id` (duplicate returns the stored result), allocate `booking_no`, insert the booking, items and a `created` event, insert the `sync_operations` row.
5. If a party or product is inactive now, still accept and set `flags` (`party_inactive`, `product_inactive`). See SYN-08.
6. After commit, queue: summary update, admin notification, product `has_bookings` flag, manager flag alert.
7. `executive_id` rules: an executive's bookings are always attributed to themselves. A manager may attribute to an executive of the same vendor or to themselves.

### 3.2 booking.edit
- Allowed for the creator, a manager of the vendor, or an admin.
- Executives may edit only their own bookings. They are blocked once `processed_at` is set (`BOOKING_LOCKED`).
- If `status = cancelled`, reject with `BOOKING_CANCELLED`.
- If `base_version` differs from the server `version`, return `conflict` with the current server booking.
- On success: replace items, `version += 1`, write an `edited` event with before and after, queue summary delta and admin notification.

### 3.3 booking.cancel
- Reason required (5 to 500 characters).
- Allowed for the creator or a manager or admin of the vendor. Executives cannot cancel a processed booking.
- Cancel does **not** require a matching `base_version`, because the intent is clear and cancellation is terminal.
- Cancelling an already cancelled booking returns `duplicate` or `applied` with the existing state, never an error.
- Queue summary delta (reverse the quantities) and a notification that includes the reason.

### 3.4 Process and reopen
- Process sets `processed_at` and `processed_by`, `version += 1`, writes a `processed` event.
- Reopen clears them and writes a `reopened` event.

## 4. Client sync engine

### Triggers
App start, foreground resume, connectivity regained (after a 0-30 s random delay), after any local save, periodic background task, and pull-to-refresh in Sync Center.

### Push loop
1. Take up to 50 pending ops ordered by creation time. Mark them `sending`.
2. POST to `/sync/push`.
3. For each result:
   - `applied` or `duplicate`: mark the op done, store `booking_no`, `booking_date`, `version`, set the booking to Synced.
   - `conflict`: mark the booking `conflict`, store the server copy, show it in Sync Center and on the booking.
   - `rejected`: mark `failed` with the reason. It is not retried automatically. The user must fix, discard or ask a manager.
4. On network error or 5xx: return the ops to `pending`, back off 5 s, 15 s, 60 s, 5 min, then every 15 min, with 20% jitter.
5. On 401: stop sync, keep the outbox, ask for login.
6. Continue until the outbox is empty.

### Local statuses

| Status | Chip | Meaning |
|---|---|---|
| pending | Pending sync (amber) | Saved locally, not yet sent |
| sending | Syncing | In flight |
| synced | Synced (green) | Server confirmed |
| conflict | Review needed (red) | Server has a newer version |
| failed | Failed (red) | Server rejected the operation |
| cancelled | Cancelled (grey) | Terminal |

### Conflict resolution UI
Show both versions side by side. The user chooses **Use server version** (discard my change) or **Re-apply my change** (a new edit op with the new base version, which may conflict again). Cancelled bookings cannot be edited.

### Local data rules
- Masters are replaced only by server data. Never edited offline.
- Keep synced bookings locally for 30 days (configurable). Never delete bookings that have unsynced operations.
- Block logout while the outbox has unsynced operations unless the user confirms and the outbox is exported.
- The local database is encrypted (SQLCipher), with the key held in secure storage.
- Database schema migrations must preserve the outbox across app upgrades.
