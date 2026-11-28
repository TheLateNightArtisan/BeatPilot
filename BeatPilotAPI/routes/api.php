<?php

use Illuminate\Support\Facades\Route;

$registerApiRoutes = require __DIR__.'/api_routes.php';

// Versioned API routes (/api/v1/...)
Route::prefix('v1')->group($registerApiRoutes);

// Direct API routes (/api/...)
$registerApiRoutes();
