<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BookingController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\FinancialYearController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\MasterDataController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\PrivacyController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\SyncController;
use Illuminate\Support\Facades\Route;

return function () {
    // Public endpoints (rate-limited login to mitigate brute-force attacks)
    Route::get('/health', [HealthController::class, 'check']);
    Route::post('/auth/check-user', [AuthController::class, 'checkUser'])->middleware('throttle:30,1');
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:15,1');
    Route::post('/auth/set-mpin', [AuthController::class, 'setMpin'])->middleware('throttle:15,1');
    Route::get('/privacy-policy', [PrivacyController::class, 'getPolicy']);

    // Authenticated routes
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/refresh', [AuthController::class, 'refresh']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/me/password', [AuthController::class, 'changePassword']);
        Route::post('/me/mpin', [AuthController::class, 'setMpin']);

        // Data Principal Rights (DPDP Act 2023 & Google Play Account Deletion)
        Route::get('/me/privacy', [PrivacyController::class, 'getUserPrivacySummary']);
        Route::get('/me/export-data', [PrivacyController::class, 'exportUserData']);
        Route::delete('/me/account', [PrivacyController::class, 'deleteAccount']);

        // Devices
        Route::post('/devices', [DeviceController::class, 'register']);
        Route::post('/devices/heartbeat', [DeviceController::class, 'heartbeat']);

        // Sync Engine
        Route::get('/sync/master', [SyncController::class, 'pullMaster']);
        Route::post('/sync/push', [SyncController::class, 'push'])->middleware('throttle:60,1');
        Route::get('/sync/bookings', [SyncController::class, 'pullBookings']);

        // Bookings (Online queries and status updates)
        Route::get('/bookings', [BookingController::class, 'index']);
        Route::get('/bookings/{id}', [BookingController::class, 'show']);
        Route::post('/bookings/{id}/process', [BookingController::class, 'process']);
        Route::post('/bookings/{id}/reopen', [BookingController::class, 'reopen']);

        // Dashboard & Analytics
        Route::get('/dashboard/summary', [DashboardController::class, 'summary']);
        Route::get('/dashboard/top-products', [DashboardController::class, 'topProducts']);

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
        Route::get('/master/areas', [MasterDataController::class, 'getAreas']);
        Route::post('/master/areas', [MasterDataController::class, 'createArea']);
        Route::get('/master/products', [MasterDataController::class, 'getProducts']);
        Route::post('/master/products', [MasterDataController::class, 'createProduct']);
        Route::post('/master/products/bulk-upload', [MasterDataController::class, 'bulkUploadProducts']);
        Route::get('/master/products/sample-csv', [MasterDataController::class, 'sampleProductCsv']);
        Route::get('/master/parties', [MasterDataController::class, 'getParties']);
        Route::post('/master/parties', [MasterDataController::class, 'createParty']);
        Route::post('/master/parties/bulk-upload', [MasterDataController::class, 'bulkUploadParties']);
        Route::get('/master/parties/sample-csv', [MasterDataController::class, 'sampleCsv']);
        Route::get('/master/executives', [MasterDataController::class, 'getExecutives']);
        Route::post('/master/executives', [MasterDataController::class, 'createExecutive']);
    });
};
