<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Cross-Origin Resource Sharing (CORS) Configuration
    |--------------------------------------------------------------------------
    | Restricts browser cross-origin requests strictly to configured application
    | origins (`APP_URL` / `CORS_ALLOWED_ORIGINS`) and authorized local environments.
    */
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => array_values(array_filter(array_unique(array_merge(
        array_map('trim', explode(',', (string) env('CORS_ALLOWED_ORIGINS', ''))),
        [
            env('APP_URL') ? rtrim((string) env('APP_URL'), '/') : null,
            (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://localhost:8000' : null,
            (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://127.0.0.1:8000' : null,
            (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://localhost' : null,
        ]
    )))),
    'allowed_origins_patterns' => [],
    'allowed_headers' => [
        'Content-Type',
        'X-Requested-With',
        'Authorization',
        'Accept',
        'Origin',
        'X-Client-App',
        'X-App-Version',
        'X-Platform',
        'X-Device-Id',
    ],
    'exposed_headers' => [],
    'max_age' => 86400,
    'supports_credentials' => true,
];
