<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BookingController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\FinancialYearController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\SyncController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes (v1)
|--------------------------------------------------------------------------
*/

Route::prefix('v1')->group(function () {
    // Public endpoints
    Route::get('/health', [HealthController::class, 'check']);
    Route::post('/auth/login', [AuthController::class, 'login']);

    // Authenticated routes
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/refresh', [AuthController::class, 'refresh']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/me/password', [AuthController::class, 'changePassword']);

        // Devices
        Route::post('/devices', [DeviceController::class, 'register']);
        Route::post('/devices/heartbeat', [DeviceController::class, 'heartbeat']);

        // Sync Engine
        Route::get('/sync/master', [SyncController::class, 'pullMaster']);
        Route::post('/sync/push', [SyncController::class, 'push']);
        Route::get('/sync/bookings', [SyncController::class, 'pullBookings']);

        // Bookings (Online queries and status updates)
        Route::get('/bookings', [BookingController::class, 'index']);
        Route::get('/bookings/{id}', [BookingController::class, 'show']);
        Route::post('/bookings/{id}/process', [BookingController::class, 'process']);
        Route::post('/bookings/{id}/reopen', [BookingController::class, 'reopen']);

        // Dashboard & Analytics
        Route::get('/dashboard/summary', [DashboardController::class, 'summary']);
        Route::get('/dashboard/top-products', [DashboardController::class, 'topProducts']);

        // Reports & Exports
        Route::get('/reports/bookings', [ReportController::class, 'bookings']);
        Route::post('/reports/export', [ReportController::class, 'export']);
        Route::get('/reports/export/{id}', [ReportController::class, 'showExport']);
        Route::get('/reports/export/{id}/download', [ReportController::class, 'downloadExport']);

        // Notifications
        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::post('/notifications/{id}/read', [NotificationController::class, 'markRead']);
        Route::post('/notifications/read-all', [NotificationController::class, 'markAllRead']);

        // Financial Years
        Route::get('/fy', [FinancialYearController::class, 'index']);
    });
});
