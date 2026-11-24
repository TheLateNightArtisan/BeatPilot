# BeatPilot: Design Specification

| | |
|---|---|
| **Version** | 2.0 (BeatPilot Rebranding) |
| **Date** | 2026-11-24 |
| **Platforms** | Android app (Executive, Manager, Admin), Admin web panel |

## 1. Design principles

1. **Field first.** Used one-handed, outdoors, in sunlight, often on a mid-range phone. Large touch targets, high contrast, minimal typing.
2. **Offline is normal, not an error.** Connectivity and sync state are always visible but never alarming.
3. **Never lose work.** Every unsynced item is visible, and failures explain themselves and offer a next step.
4. **Few taps.** A booking should take under a minute. Remember the last beat and area. Searchable party list. Quantity steppers.
5. **Role clarity.** Each role sees only what it needs.

## 2. Visual system

| Token | Value | Meaning |
|---|---|---|
| Deep Blue (Primary) | `#0A2D6B` | Brand foundation, control tower, primary buttons & headers |
| Royal Blue | `#1546B0` | Active states, app icon gradient highlight, info links |
| Primary Orange (Accent) | `#FF8C00` | Pilot wings, Telegram flight icon, call-to-actions, pending sync |
| Accent Yellow | `#FFC107` | Wing gradient tips, warning badges, highlights |
| Light Gray | `#F5F7FA` | Primary background, surface canvas |
| Text Dark | `#1F2937` | High-contrast body text, primary labels |
| Success | `#16A34A` | Synced status, completed routes |
| Error | `#DC2626` | Sync conflicts, form errors |
| Font | Montserrat (Bold / SemiBold) | Modern, clean geometric sans-serif |
| Type scale | Title 22/28, Heading 18/24, Body 16/24, Caption 13/18 |
| Spacing | 4 dp grid (4, 8, 12, 16, 24, 32) |
| Radius | Cards 12 dp, buttons 12 dp, chips 999 dp |
| Touch target | Minimum 48 x 48 dp |
| Icons | Material Symbols (rounded) |

### 2.1 Brand Identity System & Official Brand Board

BeatPilot follows the official Brand Style Board: [brand_identity_guide.jpg](file:///opt/homebrew/var/www/beatbook/docs/assets/brand_identity_guide.jpg).

#### Symbol Architecture
- **Location Pin Frame:** Deep Blue (`#0A2D6B`) location pin with an inner crisp white border and deep blue core.
- **Telegram Flight Plane:** Sits within the pin core, styled with an energetic gradient from Primary Orange (`#FF8C00`) to Accent Yellow (`#FFC107`).
- **Aerodynamic Pilot Wings:** 3 horizontal tiered feathers flanking the pin with an energetic gradient (`#FF8C00` to `#FFC107`), concentric clearance around the pin, and lower 45° chamfers.
- **Wordmark ("BeatPilot"):** Set in `Montserrat` Bold / SemiBold in Deep Blue (`#0A2D6B`), featuring the signature **Primary Orange Dot on the 'i'** (`#FF8C00`).

#### Deliverables & Asset Matrix
| Asset Lockup | Aspect Ratio / Specs | File Path | Usage |
|---|---|---|---|
| **Web Portal Logo (Light)** | 1660 × 500 (~3.3:1) | `docs/assets/beatpilot-logo-light-mode.png` (SVG/PNG)<br>`backend/public/images/beatpilot_logo.png` | Web portals, invoices, official report headers. |
| **Web Portal Logo (Dark)** | 1660 × 500 (~3.3:1) | `docs/assets/beatpilot-logo-dark-mode.png` (SVG/PNG)<br>`backend/public/images/beatpilot_logo_dark.png` | Dark mode web portal headers, splash screen, dark banners. |
| **App Icon (Master)** | 1024 × 1024 (1:1) | `docs/assets/beatpilot-app-icon-1024x1024.png` (SVG/PNG)<br>`backend/public/images/beatpilot_icon.png`<br>`mobile/assets/icon/beatpilot_icon.png` | Android adaptive icon base, Google Play Store listing. |
| **Emblem Mark (Light & Dark)** | 1024 × 700 (~1.46:1) | `docs/assets/beatpilot-emblem-mark-light.png`<br>`docs/assets/beatpilot-emblem-mark-dark.png` | Standalone icon without wordmark, badges, watermarks. |
| **Monochrome & Knockout** | 1660 × 500 (~3.3:1) | `docs/assets/beatpilot-logo-monochrome.png`<br>`docs/assets/beatpilot-logo-white-knockout.png` | Thermal receipt printing, single-ink packaging, embossing. |
| **Favicon Master** | 512 × 512 & 32 × 32 | `docs/assets/beatpilot-favicon-512x512.png`<br>`docs/assets/beatpilot-favicon-32x32.png` | Browser favicon master sources. |
| **Web Root Favicon Pack** | Multi-Res ICO & PNG | `backend/public/favicon.ico` (16/32/48)<br>`backend/public/favicon.svg`<br>`backend/public/apple-touch-icon.png` (180×180)<br>`backend/public/android-chrome-192x192.png`<br>`backend/public/android-chrome-512x512.png` | Web browser tabs, mobile bookmarks, PWA home screen. |
| **Android Launcher Mipmaps** | mdpi (48) to xxxhdpi (192) | `mobile/android/app/src/main/res/mipmap-*/ic_launcher.png` | Native Android home screen launcher icons. |
| **Brand Guide Reference** | Full Board | `docs/assets/brand_identity_guide.jpg` | Complete visual brand identity reference sheet. |

### Status chips

| State | Colour | Label |
|---|---|---|
| Pending | Orange (`#FFF7ED` / `#C2410C`) | Pending sync |
| Syncing | Royal Blue (`#EBF2FF` / `#1546B0`) | Syncing |
| Synced | Green (`#DCFCE7` / `#15803D`) | Synced |
| Failed | Red (`#FEE2E2` / `#DC2626`) | Failed |
| Conflict | Red outline (`#FEF2F2` / `#DC2626`) | Review needed |
| Cancelled | Grey (`#F1F5F9` / `#64748B`) | Cancelled |
| Processed | Royal Blue (`#DBEAFE` / `#1D4ED8`) | Processed |
| Flagged | Accent Yellow outline (`#FEF9C3` / `#D97706`) | Needs review |

### Connectivity banner
A slim bar below the app bar: **Offline: bookings will sync automatically** (Primary Orange), **Syncing 3 bookings...** (Royal Blue soft banner), hidden when online with nothing pending. Tapping opens Sync Center.

## 3. Navigation map

| Role | Primary navigation |
|---|---|
| Executive | Bottom bar: **Home, New Booking (centre button), My Bookings, Sync, Profile** |
| Manager | Bottom bar: **Home, Bookings, Team, Masters, More**. Floating **New Booking** button on Home and Bookings. |
| Admin (app) | Bottom bar: **Dashboard, Bookings, Alerts, More** |
| Admin (web) | Left sidebar: Dashboard, Bookings, Masters (Beats, Areas, Parties, Products), Users, Vendors, Reports, Notifications, Settings. Top bar: search, FY switcher, bell, profile. |

## 4. Screen inventory

### 4.1 Shared (app)
| # | Screen | Notes |
|---|---|---|
| S1 | Splash | Logo, version |
| S2 | Login | Username and password, show-password toggle, clear error text. Works only online the first time. |
| S3 | Change password | Forced on first login |
| S4 | App lock | PIN or biometric (optional) |
| S5 | Sync Center | Counts for pending, failed, conflict, synced. Retry all. List of items needing attention with reason and action. Last sync time. |
| S6 | Conflict review | Two columns: Server version vs My version. Actions: Use server, Re-apply mine. |
| S7 | Profile and settings | Name, role, vendor, language, theme, logout (with outbox warning) |
| S8 | Update required | Shown on `APP_UPGRADE_REQUIRED` |

### 4.2 Executive and Manager booking flow
| # | Screen | Key elements |
|---|---|---|
| B1 | Home | Greeting, today's count, sync status card, large New Booking button, recent bookings |
| B2 | New booking, step 1 | Stepper (1 of 3). Beat chips or dropdown, then Area (filtered), then Party (searchable list with name and address). Manager sees an optional "Book for" selector. |
| B3 | New booking, step 2 | Searchable product list. Each row has name, unit and a stepper (minus, number, plus) with tap-to-type. Sticky bottom bar: item count and Review. |
| B4 | Review and submit | Summary card (beat, area, party), items list with edit, remarks field, Submit. Offline note. |
| B5 | Success | Check mark, Pending or Synced chip, booking reference, buttons: New booking, View |
| B6 | My Bookings / Bookings | Date filter, status filter chips, search by party, list with chips |
| B7 | Booking details | Header, items, history timeline, created by (name and role chip), Edit, Cancel. Manager also: Mark processed, Reopen. |
| B8 | Edit booking | Same as B3 and B4, prefilled |
| B9 | Cancel sheet | Bottom sheet, reason required (minimum 5 characters), confirm button disabled until valid |

### 4.3 Manager extras (online)
| # | Screen | Key elements |
|---|---|---|
| M1 | Home | Today's bookings, cancellations, active executives, top 5 products today, recent activity |
| M2 | Team | Executive list with active toggle, Add executive, reset password |
| M3 | Masters | Tabs: Products, Parties, Beats, Areas. Add and edit forms. Locked products show a lock icon and an explanatory message. |
| M4 | Reports | Date range, summary cards, product totals, Share as PDF or Excel |
| M5 | Flagged bookings | Bookings accepted with flags such as an inactive party |

Management screens show a clear **"You are offline. Connect to make changes."** state, with data cached for viewing.

### 4.4 Admin (app)
| # | Screen | Key elements |
|---|---|---|
| A1 | Dashboard | Vendor selector (All vendors), today's bookings, cancellations, top-selling chart (day, week, month), pending syncs |
| A2 | Bookings | Filterable list |
| A3 | Alerts | Notification feed with unread badge, cancellation reasons shown, tap through to booking |
| A4 | More | Users, vendors, FY switcher, profile. A note that full management is on the web panel. |

### 4.5 Admin web
| # | Screen | Key elements |
|---|---|---|
| W1 | Login | Admin and Super Admin only |
| W2 | Dashboard | KPI cards, top-selling chart with toggles, bookings by vendor and beat, live feed (polling) |
| W3 | Bookings | Table with filters (date, vendor, beat, area, executive, status), sort, export |
| W4 | Booking detail | Items, timeline, device time vs server time, flags |
| W5 | Masters | List with side-drawer forms for Beat, Area, Party, Product. Bulk import for parties. |
| W6 | Users | Managers and executives per vendor, activate and deactivate, reset password |
| W7 | Vendors | Vendor list and form |
| W8 | Reports | Presets and custom ranges, export |
| W9 | Notifications | Feed with filters |
| W10 | Financial years (Super Admin) | FY list, status, size, close wizard |
| W11 | Sync monitor | Executives with pending ops, last sync time, rejected operations |

## 5. Key states

| State | Behaviour |
|---|---|
| First launch, no masters yet | Block with a progress screen "Downloading your data"; requires internet once |
| Empty lists | Friendly text and a primary action |
| Offline | Amber banner, all booking actions available, management actions disabled with explanation |
| Sync failure | Red chip on the item, details in Sync Center |
| Rejected op | Reason in plain language (for example "This booking was already processed by your manager") |
| Session expired | Prompt to sign in again, with the note "Your unsynced bookings are safe" |
| Large outbox | Progress "Syncing 38 of 120" |

## 6. Accessibility and localisation

- Contrast at least WCAG AA, test in bright light.
- Support system font scaling up to 130% without clipping.
- Never rely on colour alone. Chips always carry text.
- All strings in localisation files. Design for 30% longer text (Hindi, Gujarati).
- Date, number and name formats follow the device locale.

## 7. Prototype and hand-off

1. Generate base screens in Google Stitch using the prompts below.
2. Review with the client and mark changes.
3. Convert approved screens to a Figma file or Flutter theme tokens (colours, type, spacing above).
4. Build a reusable component set: button, input, stepper, chip, banner, card, bottom sheet, list tile, empty state.

## Appendix A. Google Stitch prompts

Paste the master brief first, then one screen group at a time.

### Master brief
```
Design a mobile app and an admin web dashboard for "BeatBook", a field booking
system. Field Booking Executives visit shops (parties) in different beats and
areas and book product quantities, often with poor or no internet. Admins
monitor bookings from a web dashboard and a mobile app. Managers run one vendor
from the mobile app.

Style: clean, modern, professional, trustworthy. Large touch targets (min 48dp),
high contrast for outdoor sunlight, simple one-handed use. Light theme with a
dark theme option.
Colors: primary deep teal (#0F766E), accent amber (#F59E0B), success green,
error red, neutral grays on a white background.
Typography: Inter, clear hierarchy, readable at arm's length.
Components: rounded cards (12px radius), bottom sheets, quantity steppers,
status chips, a persistent connectivity banner.
Status chips: Pending sync (amber), Synced (green), Failed (red), Cancelled (gray),
Processed (blue).
Every screen must show offline or online state. Use realistic Indian business
sample data (shop names, towns, products).
```

### Executive mobile app
```
Design these mobile screens for BeatBook (Booking Executive role):
1. Login with username and password.
2. Home: greeting, today's booking count, a sync status card ("3 bookings
   waiting to sync"), a large "New Booking" button, and recent bookings.
3. New Booking step 1: choose Beat, then Area (filtered by beat), then Party
   (searchable list). A stepper at the top shows progress.
4. New Booking step 2: product list with search and a quantity stepper (+ / -)
   for each of about 25 products. A sticky bottom bar shows item count and a
   Review button.
5. Review & Submit: summary of beat, area, party and items with quantities,
   edit buttons, a remarks field, and a Submit button. Show an "Offline -
   will sync automatically" message.
6. Booking success screen with a Synced or Pending chip.
7. My Bookings: list with date filter and status chips.
8. Booking Details: items, status, history timeline, an Edit button, and a
   Cancel button that opens a bottom sheet requiring a cancellation reason.
9. Sync Center: pending, failed and synced counts, a retry action, and a list
   of items that need attention with the reason.
Also show an offline banner variant of the Home screen.
```

### Booking Manager mobile app
```
Design mobile screens for BeatBook, Booking Manager role. The manager oversees
one vendor, takes bookings, and works entirely from the phone.
Bottom navigation: Home, Bookings, Team, Masters, More. A prominent
"New Booking" floating action button on Home and Bookings opens the same flow as
the Executive app: Beat, Area, Party, then products with quantity steppers, then
Review and Submit, with a "Book for" selector (an executive or myself).
1. Home: today's bookings count, cancellations, executives active today, top 5
   products today as a horizontal bar list, and recent activity.
2. Bookings list: filter chips (date, executive, beat, status), status chips,
   and a search field.
3. Booking details: items, "Created by" with name and role chip (Executive or
   Manager), history timeline, cancellation reason if cancelled, Edit, Cancel
   (reason required), "Mark processed", and "Reopen" for processed bookings.
4. Team: executives list with active/inactive toggles and an Add Executive form.
5. Masters: tabs for Products, Parties, Beats and Areas, with add and edit
   forms. A product with bookings shows a lock icon and a message that it can't
   be renamed.
6. Reports: date range picker, summary cards, product-wise totals table, and a
   Share as PDF/Excel button.
Show a thin "Online" indicator. Management actions show a clear message when
offline.
```

### Admin mobile app
```
Design mobile screens for BeatBook, Admin role (client head office), for
monitoring on the go.
Bottom navigation: Dashboard, Bookings, Alerts, More.
1. Dashboard: vendor selector (All vendors), today's bookings, cancellations,
   top-selling products chart with day/week/month tabs, and pending syncs.
2. Bookings: filterable list with status chips.
3. Alerts: a notification feed with new bookings and cancellations (reason
   shown), unread badges, and tap-through to booking details.
4. More: users, vendors, Financial Year switcher, profile and logout. Note that
   full management is available on the web panel.
```

### Admin web dashboard
```
Design a responsive admin web dashboard for BeatBook. Used only by the Admin
role (client head office), who sees all vendors together.
Left sidebar: Dashboard, Bookings, Masters (Beats, Areas, Parties, Products),
Users (Managers, Executives), Vendors, Reports, Notifications, Settings.
Top bar: search, a Financial Year switcher (e.g. FY 2026-27), a notification
bell, and a profile menu.
Screens:
1. Dashboard: KPI cards (today's bookings, cancelled today, pending syncs,
   active executives), top-selling products chart with day/week/month toggle,
   bookings by vendor and beat, and a live feed of bookings and cancellations.
2. Bookings table: filters for date, vendor, beat, area, executive, status;
   sortable; export to Excel.
3. Booking detail with a history timeline (created, edited, cancelled with
   reason) and device time vs server time.
4. Masters list with a side drawer form. Products with bookings show a lock
   icon on rename.
5. Users management for managers and executives.
6. Notifications center.
```
