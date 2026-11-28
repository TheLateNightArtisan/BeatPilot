<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/privacy-policy', [\App\Http\Controllers\Api\V1\PrivacyController::class, 'webPolicy'])->name('privacy.policy');
Route::get('/login', fn () => redirect('/admin/login'))->name('login');
