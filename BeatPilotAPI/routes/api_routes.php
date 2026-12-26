<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BookingController;
use App\Http\Controllers\Api\V1\CategoryController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\FeatureRequestController;
use App\Http\Controllers\Api\V1\FinancialYearController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\MasterDataController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\PrivacyController;
use App\Http\Controllers\Api\V1\ProductAliasController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\SyncController;
use App\Http\Middleware\EnsureActiveSession;
use Illuminate\Support\Facades\Route;

return function () {
    // Public endpoints (strictly rate-limited to mitigate brute-force and bot flooding)
    Route::get('/health', [HealthController::class, 'check']);
    Route::post('/auth/check-user', [AuthController::class, 'checkUser'])->middleware('throttle:auth-lookup');
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:auth-verify');
    Route::post('/auth/set-mpin', [AuthController::class, 'setMpin'])->middleware('throttle:auth-verify');
    Route::post('/sync/quarantine-rescue', [SyncController::class, 'quarantineRescue'])->middleware('throttle:10,1');
    Route::get('/privacy-policy', [PrivacyController::class, 'getPolicy']);

    // Authenticated routes (enforces active user, active tenant, and force-logout checks)
    Route::middleware(['auth:sanctum', EnsureActiveSession::class])->group(function () {
        Route::post('/auth/refresh', [AuthController::class, 'refresh']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/me/password', [AuthController::class, 'changePassword'])->middleware('throttle:auth-verify');
        Route::post('/me/mpin', [AuthController::class, 'changeMpin'])->middleware('throttle:auth-verify');

        // Data Principal Rights (DPDP Act 2023 & Google Play Account Deletion)
        Route::get('/me/privacy', [PrivacyController::class, 'getUserPrivacySummary']);
        Route::get('/me/export-data', [PrivacyController::class, 'exportUserData']);
        Route::delete('/me/account', [PrivacyController::class, 'deleteAccount'])->middleware('throttle:auth-verify');

        // Devices
        Route::post('/devices', [DeviceController::class, 'register']);
        Route::post('/devices/heartbeat', [DeviceController::class, 'heartbeat']);

        // Sync Engine
        Route::get('/sync/master', [SyncController::class, 'pullMaster']);
        Route::post('/sync/push', [SyncController::class, 'push'])->middleware('throttle:60,1');
        Route::get('/sync/bookings', [SyncController::class, 'pullBookings']);

        // Bookings (Online queries and status updates)
        Route::get('/bookings', [BookingController::class, 'index']);
        Route::get('/bookings/quarantined', [BookingController::class, 'quarantinedIndex']);
        Route::get('/bookings/{id}', [BookingController::class, 'show']);
        Route::post('/bookings/{id}/process', [BookingController::class, 'process']);
        Route::post('/bookings/{id}/reopen', [BookingController::class, 'reopen']);
        Route::post('/bookings/{id}/approve-quarantine', [BookingController::class, 'approveQuarantine']);
        Route::post('/bookings/{id}/discard-quarantine', [BookingController::class, 'discardQuarantine']);

        // Dashboard & Analytics
        Route::get('/dashboard/summary', [DashboardController::class, 'summary']);
        Route::get('/dashboard/top-products', [DashboardController::class, 'topProducts']);
        Route::get('/dashboard/overview', [DashboardController::class, 'overview']);

        // Reports & Exports (Throttled to protect server resources)
        Route::get('/reports/bookings', [ReportController::class, 'bookings']);
        Route::post('/reports/export', [ReportController::class, 'export'])->middleware('throttle:10,1');
        Route::get('/reports/export/{id}', [ReportController::class, 'showExport']);
        Route::get('/reports/export/{id}/download', [ReportController::class, 'downloadExport']);

        // Notifications
        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::post('/notifications/{id}/read', [NotificationController::class, 'markRead']);
        Route::post('/notifications/read-all', [NotificationController::class, 'markAllRead']);

        // Financial Years
        Route::get('/fy', [FinancialYearController::class, 'index']);

        // Master Data Management (Vendor & Admin in-app management)
        Route::get('/master/counts', [MasterDataController::class, 'counts']);
        Route::get('/master/beats', [MasterDataController::class, 'getBeats']);
        Route::post('/master/beats', [MasterDataController::class, 'createBeat']);
        Route::match(['put', 'patch'], '/master/beats/{id}', [MasterDataController::class, 'updateBeat']);
        Route::post('/master/beats/bulk-upload', [MasterDataController::class, 'bulkUploadBeats']);
        Route::get('/master/beats/sample-csv', [MasterDataController::class, 'sampleBeatAreaCsv']);
        Route::get('/master/areas', [MasterDataController::class, 'getAreas']);
        Route::post('/master/areas', [MasterDataController::class, 'createArea']);
        Route::match(['put', 'patch'], '/master/areas/{id}', [MasterDataController::class, 'updateArea']);
        Route::get('/master/products', [MasterDataController::class, 'getProducts']);
        Route::get('/master/products/lookup', [ProductAliasController::class, 'lookup']);
        Route::post('/master/products', [MasterDataController::class, 'createProduct']);
        Route::match(['put', 'patch'], '/master/products/{id}', [MasterDataController::class, 'updateProduct']);
        Route::post('/master/products/bulk-upload', [MasterDataController::class, 'bulkUploadProducts']);
        Route::get('/master/products/sample-csv', [MasterDataController::class, 'sampleProductCsv']);
        Route::get('/master/products/sample-xlsx', [MasterDataController::class, 'sampleProductXlsx']);
        Route::get('/master/products/{productId}/aliases', [ProductAliasController::class, 'index']);
        Route::post('/master/products/{productId}/aliases', [ProductAliasController::class, 'store']);
        Route::delete('/master/products/{productId}/aliases/{aliasId}', [ProductAliasController::class, 'destroy']);

        // Category Master
        Route::get('/master/categories', [CategoryController::class, 'index']);
        Route::post('/master/categories', [CategoryController::class, 'store']);
        Route::match(['put', 'patch'], '/master/categories/{id}', [CategoryController::class, 'update']);
        Route::post('/master/categories/{id}/deactivate', [CategoryController::class, 'deactivate']);

        // Bulk Upload Sample Excel Downloads & Error Reports
        Route::get('/master/beats/sample-xlsx', [MasterDataController::class, 'sampleBeatAreaXlsx']);
        Route::get('/master/parties/sample-xlsx', [MasterDataController::class, 'samplePartyXlsx']);
        Route::get('/master/executives/sample-xlsx', [MasterDataController::class, 'sampleExecutiveXlsx']);
        Route::get('/master/bulk-upload/errors/{errorReportId}', [MasterDataController::class, 'downloadBulkErrorReport']);

        // Vendor-Specific Feature Flags & Feature Requests
        Route::get('/features', [FeatureRequestController::class, 'myFeatures']);
        Route::get('/feature-requests', [FeatureRequestController::class, 'index']);
        Route::post('/feature-requests', [FeatureRequestController::class, 'store']);
        Route::get('/feature-requests/audit-logs', [FeatureRequestController::class, 'auditLogs']);
        Route::post('/admin/feature-requests/{id}/review', [FeatureRequestController::class, 'review']);
        Route::post('/admin/features/toggle', [FeatureRequestController::class, 'toggleFlag']);
        Route::get('/master/parties', [MasterDataController::class, 'getParties']);
        Route::post('/master/parties', [MasterDataController::class, 'createParty']);
        Route::match(['put', 'patch'], '/master/parties/{id}', [MasterDataController::class, 'updateParty']);
        Route::post('/master/parties/bulk-upload', [MasterDataController::class, 'bulkUploadParties']);
        Route::get('/master/parties/sample-csv', [MasterDataController::class, 'sampleCsv']);
        Route::get('/master/executives', [MasterDataController::class, 'getExecutives']);
        Route::post('/master/executives', [MasterDataController::class, 'createExecutive']);
        Route::match(['put', 'patch'], '/master/executives/{id}', [MasterDataController::class, 'updateExecutive']);
        Route::post('/master/executives/{id}/force-logout', [MasterDataController::class, 'forceLogoutExecutive']);
        Route::post('/master/force-logout-all', [MasterDataController::class, 'forceLogoutAll']);
        Route::post('/master/executives/bulk-upload', [MasterDataController::class, 'bulkUploadExecutives']);
        Route::get('/master/executives/sample-csv', [MasterDataController::class, 'sampleExecutiveCsv']);
    });
};
