<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Cross-Origin Resource Sharing (CORS) Configuration
    |--------------------------------------------------------------------------
    | Restricts browser cross-origin requests strictly to the official hosted
    | domain (beatpilothost.yagneshbhanani.com) and authorized local environments.
    */
    'paths' => ['api/*', 'sanctum/csrf-cookie'],
    'allowed_methods' => ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    'allowed_origins' => array_values(array_filter([
        'https://beatpilothost.yagneshbhanani.com',
        'http://beatpilothost.yagneshbhanani.com',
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
