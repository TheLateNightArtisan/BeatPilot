# BeatPilot Enhancements, Template Integration & Security Report

Date: 2026-12-26

## 1. Summary of Changes Implemented

### A. Android Back Gesture & Navigation Fix (`BeatPilot-App`)
- Added `_AndroidBackGuard` (`PopScope(canPop: false, onPopInvoked: ...)`) wrapping the `ShellRoute` in [app_router.dart](file:///opt/homebrew/var/www/beatbook/BeatPilot-App/lib/presentation/router/app_router.dart).
- Priority order on Android back press/gesture:
  1. Dismiss open modal bottom sheet / dialog on `rootNavigatorKey`.
  2. Pop previous route within `shellNavigatorKey`.
  3. Navigate to logical parent route (`/executive/new/review` → `/executive/new/products` → `/executive/new/party` → role home; `/executive/booking/:id` → `/executive/history`; other tabs/screens → role home dashboard).
  4. On root home screens (`/executive`, `/manager`, `/admin`), require double-back within 2 seconds before calling `SystemNavigator.pop()`.
- Updated [app_bottom_nav_bar.dart](file:///opt/homebrew/var/www/beatbook/BeatPilot-App/lib/presentation/widgets/app_bottom_nav_bar.dart) to push non-home tabs with `context.push(...)` so back navigation preserves history.

### B. New Report Template Integration (Nirma Product Order Sheet — PDF & Excel)
Source of truth: attached Excel workbook (`Order Sheet` & `Product Reference & Summary`) and PDF (`NIRMA PRODUCT ORDER SHEET`).

- Upgraded [BookingRegisterExportService.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Services/BookingRegisterExportService.php):
  - **Excel Sheet 1 (`Order Sheet`)**: Title banner, Salesman/Route/Date bar, 3-row grouped category header (color-coded using `Category.color_hex`), fixed left columns (`Sr. No.`, `Area`, `Party / Shop Name`, `Amount (₹)`), dynamic SKU columns grouped contiguously by category, fixed right `Total Qty` column with live `=SUM(...)` row formulas, bottom `TOTAL` row with `₹#,##0` & `=SUM(...)` formulas, frozen pane at `E7`, and footnote for `report_notes`.
  - **Excel Sheet 2 (`Product Reference & Summary`)**: Full catalog with live cross-sheet quantity formulas (`='Order Sheet'!...`), `GRAND TOTAL UNITS ORDERED`, and `CATEGORY-WISE ORDER SUMMARY` using `COUNTIF` and `SUMIF`.
  - **PDF Output**: A4 Landscape layout with 3-row category-grouped headers matching the template, `Sr.`, `Area`, `Party / Shop Name`, `Amount (₹)`, category-colored header spans, `Total Qty`, and footer `Product Order Sheet — Reorganized by Category | Page X of Y`.
- Added [NirmaTemplateCatalogSeeder.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/database/seeders/NirmaTemplateCatalogSeeder.php) with the 6 categories (`Detergent Powder`, `Soda`, `Detergent Cake`, `Bathing Soap`, `Salt`, `Liquid`), 22 SKUs, and original sheet code aliases.

#### Open TBD Items (Confirmed from Template)
1. **TBD — `Soap T (Turmeric) 100g` (`T - 100 GM`)**: Updated from the original template footnote (`Pink?`) to **Turmeric** (`T` alongside `W` White, `G` Green, `S` Sandal). Still flagged in `report_notes` to confirm with the distributor.
2. **TBD — Header Column Order (Excel vs PDF)**: Attached Excel uses `Sr. No., Area, Party / Shop Name, Amount (₹)` while attached PDF omits `Sr. No.` and uses `AREA, Amount, Party / Shop Name`. Standardized both exports on `Sr. No., Area, Party / Shop Name, Amount (₹)` for consistency.

### C. Category Master
- Migration: [2026_12_26_000001_create_categories_table.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/database/migrations/master/2026_12_26_000001_create_categories_table.php)
- Model: [Category.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Models/Category.php) (tenant-scoped, parent-child hierarchy, `code`, `color_hex`, `sort_order`, `is_active`, soft deletes)
- API Controller: [CategoryController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/CategoryController.php)
  - `GET /api/v1/master/categories` (supports `?tree=1`, `?active_only=1`, `?parent_id=...`)
  - `POST /api/v1/master/categories` (duplicate sibling & tenant-scoped parent check)
  - `PUT/PATCH /api/v1/master/categories/{id}` (circular hierarchy prevention)
  - `POST /api/v1/master/categories/{id}/deactivate` (guards active children unless `force=true`)

### D. Product SKU & Vendor Alias Management
- Migrations:
  - [2026_12_26_000002_add_category_and_sku_fields_to_products_table.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/database/migrations/master/2026_12_26_000002_add_category_and_sku_fields_to_products_table.php) (nullable backward-compatible `category_id`, unique `(tenant_id, sku)`, `report_group_label`, `variant_label`, `report_notes`)
  - [2026_12_26_000003_create_product_aliases_table.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/database/migrations/master/2026_12_26_000003_create_product_aliases_table.php) (unique `(tenant_id, alias_code)`)
- Model: [ProductAlias.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Models/ProductAlias.php)
- API Controller: [ProductAliasController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/ProductAliasController.php)
  - `GET /api/v1/master/products/lookup?q=...` (search by name, short name, SKU, or alias code/name)
  - `GET /api/v1/master/products/{productId}/aliases`
  - `POST /api/v1/master/products/{productId}/aliases` (validates duplicate alias and SKU collision)
  - `DELETE /api/v1/master/products/{productId}/aliases/{aliasId}`

### E. Vendor-Specific Feature Requests & Feature Flags
- Migration: [2026_12_26_000004_create_vendor_feature_requests_and_flags_tables.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/database/migrations/master/2026_12_26_000004_create_vendor_feature_requests_and_flags_tables.php) (`feature_definitions`, `tenant_feature_flags`, `vendor_feature_requests`, `feature_audit_logs`)
- Service: [FeatureFlagService.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Services/FeatureFlagService.php)
- Middleware: [EnsureTenantFeatureEnabled.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Middleware/EnsureTenantFeatureEnabled.php) (registered as `feature` alias in `bootstrap/app.php`)
- Controller: [FeatureRequestController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/FeatureRequestController.php)
  - `GET /api/v1/features`
  - `GET /api/v1/feature-requests`, `POST /api/v1/feature-requests`
  - `GET /api/v1/feature-requests/audit-logs`
  - `POST /api/v1/admin/feature-requests/{id}/review` (Super Admin only; approves ONLY for requesting vendor)
  - `POST /api/v1/admin/features/toggle` (Super Admin only; activate/deactivate with audit log)

### F. Bulk Upload Improvements
- Added Excel (`.xlsx`) sample template download endpoints:
  - `GET /api/v1/master/beats/sample-xlsx`
  - `GET /api/v1/master/products/sample-xlsx`
  - `GET /api/v1/master/parties/sample-xlsx`
  - `GET /api/v1/master/executives/sample-xlsx`
- Updated [beatpilot_products_template.csv](file:///opt/homebrew/var/www/beatbook/templates/beatpilot_products_template.csv) with `SKU`, `Category`, `Report Group`, `Variant Label`, `Alias Code` columns (backward-compatible with legacy 5-column uploads).
- Added `.xlsx`/`.xls` parsing, atomic product + alias creation, duplicate SKU/name/alias checks, Category Master validation, and tenant-scoped downloadable CSV error reports (`GET /api/v1/master/bulk-upload/errors/{errorReportId}`) with CSV formula-injection neutralization.
- Updated mobile [bulk_csv_upload_sheet.dart](file:///opt/homebrew/var/www/beatbook/BeatPilot-App/lib/presentation/widgets/bulk_csv_upload_sheet.dart) with **Download Sample Template** button, inline row-wise error summary, and **Error Report CSV** download/share button.

### G. Security & Tenant-Isolation Fixes Found During Audit
1. **Cross-tenant IDOR in [BookingController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/BookingController.php)** (`index` & `show`): Replaced `!$user->isAdmin()` with `!$user->isSuperAdmin()` because `User::isAdmin()` includes tenant-scoped `admin` users.
2. **Cross-tenant exposure in [DashboardController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/DashboardController.php)** (`summary` & `topProducts`): Restricted `tenant_id` override to `isSuperAdmin()`.
3. **Cross-tenant exposure in [MasterDataController.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Http/Controllers/Api/V1/MasterDataController.php)** (`counts`): Restricted unscoped counts to `isSuperAdmin()`.
4. **Cross-tenant policy bypass in [ProductPolicy.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Policies/ProductPolicy.php)** (`view`, `update`, `delete`): Replaced `isAdmin()` with `isSuperAdmin()`.
5. **Internal error leakage in [GenerateReportExportJob.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/app/Jobs/GenerateReportExportJob.php)** and `MasterDataController`: Replaced raw exception messages in client-facing responses with generic messages (full errors remain logged server-side).
6. **CSV Formula Injection protection**: Escaped cells starting with `=`, `+`, `-`, `@`, `\t`, `\r` in downloadable error reports.

## 2. Verification & Test Results

- **Backend (PHPUnit)**: All 73 tests passed (see latest run below). New test suites added:
  - [CategoryMasterAndProductAliasTest.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/tests/Feature/CategoryMasterAndProductAliasTest.php)
  - [VendorFeatureFlagsTest.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/tests/Feature/VendorFeatureFlagsTest.php)
  - [EnhancedBulkUploadAndTemplateReportTest.php](file:///opt/homebrew/var/www/beatbook/BeatPilotAPI/tests/Feature/EnhancedBulkUploadAndTemplateReportTest.php)
- **Mobile (Flutter)**: `flutter` CLI is not installed in the current environment, so `flutter test` / `flutter analyze` could not be executed here. Please run `flutter analyze && flutter test` in an environment with Flutter SDK >=3.16.0.
