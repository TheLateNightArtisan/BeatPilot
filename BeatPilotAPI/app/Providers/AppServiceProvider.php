<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        $rateLimitResponse = function (Request $request, array $headers) {
            $retryAfter = (int) ($headers['Retry-After'] ?? 60);
            return response()->json([
                'error' => [
                    'code' => 'RATE_LIMITED',
                    'message' => "Too many attempts. Please wait {$retryAfter} seconds before trying again.",
                    'details' => [
                        'retry_after_seconds' => $retryAfter,
                    ],
                ],
            ], 429, $headers);
        };

        // Strict verification limiter: max 2 password/MPIN verification attempts per minute per account+IP,
        // plus an IP-level ceiling to block automated bot floods across rotated usernames.
        RateLimiter::for('auth-verify', function (Request $request) use ($rateLimitResponse) {
            $userKey = $request->user()?->id
                ?? strtolower(trim((string) $request->input('username', 'anonymous')));

            return [
                Limit::perMinute(2)
                    ->by('auth_verify:' . $userKey . '|' . $request->ip())
                    ->response($rateLimitResponse),
                Limit::perMinute(10)
                    ->by('auth_verify_ip:' . $request->ip())
                    ->response($rateLimitResponse),
            ];
        });

        // Strict account lookup limiter to deter username enumeration bots
        RateLimiter::for('auth-lookup', function (Request $request) use ($rateLimitResponse) {
            return Limit::perMinute(6)
                ->by('auth_lookup:' . $request->ip())
                ->response($rateLimitResponse);
        });
    }
}
