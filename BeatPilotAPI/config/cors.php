<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Cross-Origin Resource Sharing (CORS) Configuration
    |--------------------------------------------------------------------------
    | Restricts browser cross-origin requests strictly to the official hosted
    | domain and authorized local environments.
    */
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => array_values(array_filter([
        // Allowed frontend domains and local developer environments
        ...array_filter(explode(',', env('ALLOWED_ORIGINS', 'http://localhost:3000,http://localhost:8000,http://127.0.0.1:8000'))),
        env('APP_URL', 'http://localhost:8000'),
        (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://localhost:8000' : null,
        (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://127.0.0.1:8000' : null,
        (env('APP_ENV') === 'local' || env('APP_ENV') === 'testing') ? 'http://localhost' : null,
    ])),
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
