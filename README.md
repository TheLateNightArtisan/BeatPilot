# BeatPilot

<p align="center">
  <img src="docs/assets/beatpilot_logo.png" alt="BeatPilot Logo" width="380" />
</p>

<p align="center">
  <strong>Enterprise Offline-First Field Sales & Order Booking SaaS Platform</strong>
</p>

<p align="center">
  <a href="https://github.com/beatpilot/beatpilot/actions"><img src="https://img.shields.io/badge/CI-BeatPilot%20Passing-brightgreen?style=flat-square" alt="CI Status" /></a>
  <a href="https://laravel.com"><img src="https://img.shields.io/badge/Backend-Laravel%2011-FF2D20?style=flat-square&logo=laravel" alt="Laravel 11" /></a>
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Mobile-Flutter%203-02569B?style=flat-square&logo=flutter" alt="Flutter 3" /></a>
  <a href="https://firebase.google.com"><img src="https://img.shields.io/badge/Push-Firebase%20FCM-FFCA28?style=flat-square&logo=firebase" alt="Firebase" /></a>
  <a href="https://sqlite.org"><img src="https://img.shields.io/badge/Storage-SQLCipher%20AES--256-003B57?style=flat-square&logo=sqlite" alt="SQLCipher" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/Compliance-DPDP%20Act%202023-blue?style=flat-square" alt="DPDP Act" /></a>
</p>

---

## 🧭 About BeatPilot

**BeatPilot** is a production-grade, multi-tenant B2B field sales and order booking platform designed for FMCG, retail distribution, and wholesale supply chains operating across fluctuating mobile networks in India.

### Core Capabilities:
- **Offline-First Synchronization:** Sales executives punch orders without connectivity. Operations are queued locally in encrypted storage (SQLCipher AES-256 via Drift) and automatically synchronized with the cloud via an idempotent (`op_id`) outbox engine.
- **Multi-Tenant with Financial Year Partitioning:** Complete multi-vendor isolation with automatic annual financial year database rotation (`2026-27`, `2027-28`) and GST statutory 72-month audit preservation.
- **Push Notifications via Firebase (FCM):** Real-time order dispatch notifications, beat route assignments, and manager announcements via Firebase Cloud Messaging.
- **Day-Zero Security & DPDP Act (2023) Compliance:** Hardened against BOLA/IDOR, equipped with security headers, brute-force rate limiters, data portability exports, and account erasure workflows.
- **Dual Client Architecture:**
  - **Flutter Mobile App:** For field booking executives and on-the-road sales managers.
  - **Filament Admin Web Portal:** For vendor head offices and super administrators to manage beats, areas, retailers, and product catalogs.

---

## 🏗️ System Architecture

```mermaid
graph TD
    subgraph Mobile Client [Flutter Mobile App]
        UI[Field Booking UI]
        Drift[Drift SQLite + SQLCipher AES-256]
        Outbox[Offline Outbox Engine]
        FCM[Firebase Cloud Messaging Client]
        UI --> Drift
        Drift --> Outbox
    end

    subgraph Cloud Gateway [Laravel API Gateway]
        Sanctum[Sanctum Auth & Tenant Scope]
        SyncCtrl[Sync & Ingestion Controller]
        SecHeader[SecurityHeaders & Throttling]
        FCMJob[Push Notification Dispatcher Job]
    end

    subgraph Data Tier [MySQL Multi-Tenant]
        MasterDB[(beatpilot_master: Tenants, Beats, Users, Catalogs)]
        FYDB[(beatpilot_fy_YYYY_YY: Bookings, Events, Ledgers)]
    end

    Outbox -->|Batch Push / TLS 1.3| SecHeader
    SecHeader --> Sanctum
    Sanctum --> SyncCtrl
    SyncCtrl --> MasterDB
    SyncCtrl --> FYDB
    FCMJob -->|Push Alerts| FCM
```

---

## 🚀 Quick Start Guide

### 1. Backend Setup (Laravel 11)

```bash
# Clone the repository
git clone https://github.com/beatpilot/beatpilot.git
cd beatpilot/backend

# Install dependencies
composer install

# Configure environment
cp .env.example .env
php artisan key:generate

# Run database migrations
php artisan migrate --path=database/migrations/master --force
php artisan beatpilot:fy:migrate --all

# Seed database (Production or Development)
php artisan db:seed --class=ProductionSeeder

# Run feature & unit test suite
php artisan test
```

### 2. Mobile Setup (Flutter 3)

```bash
cd ../mobile

# Install packages
flutter pub get

# Generate Drift database code
dart run build_runner build --delete-conflicting-outputs

# Run on connected device or emulator
flutter run

# Build production release APK
flutter build apk --release
```

---

## 🌿 Git Branching Model & Contributing

We follow a strict dual-branch Git workflow designed for safe open collaboration while keeping production releases protected:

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
