<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/login', fn () => redirect('/admin/login'))->name('login');

// Universal API fallback for direct paths without /api or /v1 prefix (e.g. /master/parties, /sync/master)
$registerApiRoutes = require __DIR__.'/api_routes.php';
Route::middleware('api')->group($registerApiRoutes);

// Web routes that take precedence over API fallbacks
Route::get('/privacy-policy', [\App\Http\Controllers\Api\V1\PrivacyController::class, 'webPolicy'])->name('privacy.policy');
