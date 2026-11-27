# BeatPilot-App

**Enterprise Offline-First Field Sales & Booking Mobile Client**

`BeatPilot-App` is the mobile client for the BeatPilot platform. Built with Flutter, it empowers field sales executives and route managers to take orders, track retailer visits, and review bookings seamlessly—even in remote rural areas with zero internet connectivity.

---

## 🛠️ Tech Stack & Key Packages

- **Framework:** Flutter 3 (Targeting Android 14 / SDK 34, Min SDK 21)
- **Language:** Dart 3
- **State Management & DI:** `flutter_riverpod` (^2.5.1)
- **Navigation & Routing:** `go_router` (^14.0.0)
- **Offline Storage & Encryption:** `drift` (^2.18.0) + `sqlcipher_flutter_libs` (^0.5.24) with **AES-256 database encryption**
- **Networking:** `dio` (^5.4.3+1) + `connectivity_plus`
- **Push Notifications:** `firebase_core` (^3.6.0) + `firebase_messaging` (^15.1.3)
- **Secure Storage:** `flutter_secure_storage` (^9.2.1) for hardware keystore token protection

---

## 📱 Key Features

1. **True Offline-First Order Booking:**
   - Field executives can select Beat -> Area -> Retailer Party -> Products and submit orders while offline.
   - Bookings are assigned temporary local UUIDs and saved immediately to the local encrypted SQLite database.
2. **Idempotent Sync Engine:**
   - Pending operations are tracked in an outbox queue.
   - When network connectivity is detected, operations are pushed in batches with unique `op_id` idempotency tokens to prevent duplicates on packet loss or retry.
3. **Role-Adaptive Interface:**
   - **Executive:** New order punch workflow, today's order history, offline sync center.
   - **Manager:** Vendor-wide booking list, process/reopen orders, route approvals.
   - **Admin:** Multi-vendor overview metrics.
4. **Push Notifications (Firebase Cloud Messaging):**
   - Automatically registers FCM push tokens on user login.
   - Receives supervisor broadcast alerts, order confirmations, and background sync signals.
5. **DPDP Act (2023) & Google Play Ready:**
   - In-app Privacy & DPDP Notice dialog on login.
   - In-app Account Erasure (`DELETE /api/v1/me/account`) with password verification.
   - `android:usesCleartextTraffic="false"` and `android:allowBackup="false"` enabled.
   - R8/ProGuard bytecode obfuscation configured for production releases.

---

## 📁 Project Structure

```
lib/
├── core/
│   ├── constants/       # App-wide colors, margins, API defaults
│   ├── network/         # Dio API client, token interceptors, base URL switcher
│   ├── services/        # NotificationService (FCM push handling)
│   ├── storage/         # SecureStorageService (Biometric/KeyStore)
│   └── theme/           # Montserrat typography, Navy & Orange design tokens
├── data/
│   ├── local/           # Drift database, SQLCipher connection, DAOs
│   ├── remote/          # AuthApi, SyncApi, DashboardApi, DeviceApi
│   └── repositories/    # SyncRepository (Outbox synchronization engine)
├── domain/
│   └── models/          # BookingDraft, Party, Product, OutboxOp
└── presentation/
    ├── providers/       # Riverpod state notifiers (Auth, Booking, Sync)
    ├── router/          # GoRouter configuration & role guards
    ├── screens/         # Auth, Executive, Manager, Admin, and Sync Center screens
    └── widgets/         # Reusable buttons, cards, status chips, bottom sheets
```

---

## 🚀 Setup & Local Execution

### 1. Prerequisites
- [Flutter SDK](https://flutter.dev/docs/get-started/install) (3.16+)
- Android SDK with command-line tools & platform-tools (Target SDK 34)
- A connected physical Android device or Android Emulator

### 2. Install Packages & Generate Code
```bash
cd BeatPilot-App

# Fetch dependencies
flutter pub get

# Generate Drift database code and model serializers
dart run build_runner build --delete-conflicting-outputs
```

### 3. Firebase Configuration
Ensure your `google-services.json` file from the Firebase Console is placed in:
```
BeatPilot-App/android/app/google-services.json
```
*(Package name must be: `com.beatpilot.mobile`)*

### 4. Run the App
```bash
# Debug run on connected device
flutter run
```

---

## 📦 Building Production Release Binaries

### Generate Release APK:
```bash
flutter build apk --release
```
Output artifact:
```
build/app/outputs/flutter-apk/app-release.apk
```

### Generate Google Play App Bundle (.aab):
```bash
flutter build appbundle --release
```
Output artifact:
```
build/app/outputs/bundle/release/app-release.aab
```

---

## 🧪 Testing

Run all unit and widget tests:
```bash
flutter test
```
