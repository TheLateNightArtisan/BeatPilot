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
- **File Import (SAF):** `file_picker` (^8.1.7) using Android Storage Access Framework (no storage permissions required)
- **Secure Storage:** `flutter_secure_storage` (^9.2.1) for hardware keystore token protection

---

## 📱 Key Features

1. **True Offline-First Order Booking & On-the-Fly Party Creation:**
   - Field executives select Beat → Area → Retailer Party → Products and submit orders even offline.
   - Executives can also register new retailer shops directly inside the booking workflow when needed.
2. **Role-Adaptive Dashboards & Analytics Charts:**
   - Welcome header displaying the signed-in user and Distributor Business Name.
   - Interactive **Today / This Week / This Month** bar charts (Total Units & Orders), Today's Orders, Top Ordered Items, and Top Retailers.
   - Clickable Overview KPI cards navigating directly to Master Data and Order History.
3. **CSV Bulk Upload Across Master Data:**
   - Admins and Managers can bulk import **Beats & Sub-Areas**, **Products**, **Retailers/Parties**, and **Executives** via `.csv` file selection, clipboard sample templates, or pasted CSV text with live preview.
4. **Sticky Navigation, Streamlined Menu & Profile Security:**
   - Persistent `ShellRoute` bottom navigation bar across all authenticated screens.
   - Dedicated **Profile & Security** screen (`/profile`) housing **Change Password**, **Change 6-Digit MPIN**, **DPDP Data Export**, and **Account Erasure**.
   - Live `MM:SS` countdown lockout banner when rate-limited (2 attempts/min) or locked out (15 min + 5 min escalation after 3 failed attempts).
5. **DPDP Act (2023) & Release Compliance:**
   - Strictly HTTPS-only `network_security_config.xml` for release builds (`src/debug/` holds local emulator exceptions only).
   - Release logs suppress FCM tokens; `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, and R8/ProGuard obfuscation enabled.
   - Supports optional `android/key.properties` production keystore signing (excluded from Git).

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
flutter build apk --release --dart-define=API_BASE_URL="https://api.your-domain.com/api/v1/"
```
Output artifact:
```
build/app/outputs/flutter-apk/app-release.apk
```

### Production Keystore Setup (Optional Local Signing):
Create an untracked `android/key.properties` file pointing to your `.jks`/`.keystore` file (both are gitignored):
```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=upload
storeFile=/path/to/your-release.jks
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
