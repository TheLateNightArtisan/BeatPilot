# BeatPilot

<p align="center">
  <img src="assets/beatpilot_logo.png" alt="BeatPilot Logo" width="380" />
</p>

<p align="center">
  <strong>Enterprise Offline-First Field Sales & Order Booking SaaS Platform</strong>
</p>

<p align="center">
  <a href="https://github.com/beatpilot/beatpilot/actions"><img src="https://img.shields.io/badge/CI-BeatPilot%20Passing-brightgreen?style=flat-square" alt="CI Status" /></a>
  <a href="BeatPilotAPI/"><img src="https://img.shields.io/badge/Backend-BeatPilotAPI%20(Laravel%2011)-FF2D20?style=flat-square&logo=laravel" alt="BeatPilotAPI" /></a>
  <a href="BeatPilot-App/"><img src="https://img.shields.io/badge/Mobile-BeatPilot--App%20(Flutter%203)-02569B?style=flat-square&logo=flutter" alt="BeatPilot-App" /></a>
  <a href="https://firebase.google.com"><img src="https://img.shields.io/badge/Push-Firebase%20FCM-FFCA28?style=flat-square&logo=firebase" alt="Firebase" /></a>
  <a href="https://sqlite.org"><img src="https://img.shields.io/badge/Storage-SQLCipher%20AES--256-003B57?style=flat-square&logo=sqlite" alt="SQLCipher" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Compliance-DPDP%20Act%202023-blue?style=flat-square" alt="DPDP Act" /></a>
</p>

---

## 🧭 About BeatPilot

**BeatPilot** is a production-grade, multi-tenant B2B field sales and order booking platform designed for FMCG, retail distribution, and wholesale supply chains operating across fluctuating mobile networks.

### Core Capabilities:
- **Offline-First Synchronization:** Sales executives punch orders without connectivity. Operations are queued locally in encrypted storage (SQLCipher AES-256 via Drift) and automatically synchronized with the cloud via an idempotent (`op_id`) outbox engine.
- **Role-Adaptive Analytics & Charts:** Interactive **Today / This Week / This Month** sales volume charts (total units & order counts), Today's Orders, Top Ordered Items, and Top Retailers dashboards tailored for Admins, Managers, and Field Executives.
- **Bulk CSV Onboarding & Field Agility:** In-app and API CSV bulk import for Route Beats & Sub-Areas, Product Catalogs, Retailers/Parties, and Booking Executives (with formula-injection protection), plus on-the-fly retailer registration for field executives.
- **Multi-Tenant with Financial Year Partitioning:** Complete multi-vendor isolation with automatic annual financial year database rotation (`2026-27`, `2027-28`) and GST statutory 72-month audit preservation.
- **Hardened Authentication & Account Protection:** 2 attempts/minute verification throttling (`auth-verify`), 3-strike progressive account lockout (15 min + 5 min escalation per wrong password/MPIN), and verified credential updates inside the Profile & Security hub.
- **Day-Zero Security & DPDP Act (2023) Compliance:** Hardened against BOLA/IDOR, equipped with security headers, HTTPS-only release network config, Android SAF zero-storage-permission file picking, data portability exports, and account erasure workflows.
- **Push Notifications via Firebase (FCM):** Real-time order dispatch notifications, beat route assignments, and manager announcements via Firebase Cloud Messaging.
- **Dual Component Architecture:**
  - **[`BeatPilotAPI/`](BeatPilotAPI/):** Laravel 13 REST API Gateway and Filament Super Admin / Vendor Management Web Portal (Apache & Nginx compatible, PHP 8.3 - 8.5+).
  - **[`BeatPilot-App/`](BeatPilot-App/):** Flutter Android client with persistent sticky navigation for Admins, Managers, and Field Executives.

---

## 📁 Repository Structure

```
├── BeatPilotAPI/       # Laravel 13 Multi-Tenant Backend & Filament Admin Panel (PHP 8.3 - 8.5+)
│   ├── app/            # Models, Controllers, Middleware, Jobs, Console Commands
│   ├── database/       # Migrations (master & fy) and Seeders (ProductionSeeder)
│   ├── routes/         # REST API routes, Web routes, Console Scheduler
│   └── tests/          # Feature & Unit Test Suite (46 tests, 299 assertions)
│
├── BeatPilot-App/      # Flutter 3 Android & Cross-Platform Offline-First Client
│   ├── lib/            # Drift encrypted SQLite, Riverpod, GoRouter, FCM Service
│   ├── android/        # Native Android config, google-services.json, ProGuard rules
│   └── test/           # Mobile unit tests
│
├── assets/             # Brand identity icons and emblem marks
├── deploy.sh           # Zero-downtime deployment script with maintenance bypass
├── CONTRIBUTING.md     # Contributor guide & fork workflow
└── VERSIONING.md       # Semantic versioning conventions
```

---

## 🚀 Quick Start Guide

### 1. Backend Setup ([`BeatPilotAPI`](BeatPilotAPI/))

```bash
cd BeatPilotAPI

# Install Composer dependencies
composer install

# Configure environment
cp .env.example .env
php artisan key:generate

# Run database migrations
php artisan migrate --path=database/migrations/master --force
php artisan beatpilot:fy:migrate --all

# Seed database (Production or Development)
php artisan db:seed --class=ProductionSeeder

# Run automated test suite
php artisan test
```

### 2. Mobile Setup ([`BeatPilot-App`](BeatPilot-App/))

```bash
cd BeatPilot-App

# Install packages
flutter pub get

# Generate Drift database code
dart run build_runner build --delete-conflicting-outputs

# Run on connected device or emulator
flutter run

# Build release APK pointing to your backend API URL
flutter build apk --release --dart-define=API_BASE_URL="https://api.your-domain.com/api/v1/"
```

*(Note: Source repository pushes exclude pre-built APKs and keystores. GitHub APK builds are triggered manually only via `workflow_dispatch`.)*

---

## 📚 Documentation & Release Notes

- [**USER_GUIDE.md**](USER_GUIDE.md) — Step-by-step handbook for Head Office Admins, Managers, and Booking Executives (including offline booking, edit master data, notifications, force logout, and quarantine review).
- [**RELEASE_NOTES.md**](RELEASE_NOTES.md) — Changelog across releases, including `v1.1.0` (Session Enforcement, Data Epoch Reset, & Option B Quarantine Rescue).
- [**BeatPilotAPI/README.md**](BeatPilotAPI/README.md) — Backend architecture, multi-DB migrations, API reference, and Artisan operational commands.
- [**BeatPilot-App/README.md**](BeatPilot-App/README.md) — Mobile offline architecture, Firebase Cloud Messaging setup, and release build guide.

---

## 🌿 Git Branching Model & Contributing

We follow a dual-branch Git workflow designed for safe open collaboration while keeping production releases protected:

- **`dev` (Default Branch):**  
  All active development, feature branches, and community Pull Requests must target `dev`. This is where new features are integrated, reviewed, and tested.
- **`main` (Production Branch):**  
  The stable, locked production branch. Only the repository owner can push or merge to `main`. It contains tagged releases ready for live deployment (`deploy.sh`) and Google Play Store builds.

For detailed contribution guidelines, branching rules, and PR standards, please read [**CONTRIBUTING.md**](CONTRIBUTING.md).  
For release versioning rules, refer to [**VERSIONING.md**](VERSIONING.md).

---

## 🛡️ Security & Privacy Compliance

BeatPilot adheres to India's **Digital Personal Data Protection Act, 2023 (DPDP Act)** and Google Play Console user safety policies:
- Public Web Privacy Policy: `https://your-domain.com/privacy-policy`
- Data Access & Portability: `GET /api/v1/me/export-data`
- Data Erasure & Right to be Forgotten: `DELETE /api/v1/me/account`
- Grievance Redressal: `grievance@beatpilot.app`

---

## 📄 License

BeatPilot is proprietary software. All rights reserved.
