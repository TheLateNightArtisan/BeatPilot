<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class SecurityHeaders
{
    /**
     * Handle an incoming request and apply strict defensive HTTP security headers.
     * Complies with OWASP Secure Headers and DPDP Act reasonable security safeguards.
     */
    public function handle(Request $request, Closure $next): Response
    {
        // 1. Enforce Domain & Origin Restrictions for API requests
        $origin = $request->header('Origin');
        if ($origin && ($request->is('api/*') || $request->is('sanctum/*'))) {
            $appUrl = rtrim((string) config('app.url', ''), '/');
            $extraOrigins = array_map('trim', explode(',', (string) env('CORS_ALLOWED_ORIGINS', '')));
            $allowedOrigins = array_filter(array_unique(array_merge($extraOrigins, [
                $appUrl ?: null,
                app()->environment(['local', 'testing']) ? 'http://localhost:8000' : null,
                app()->environment(['local', 'testing']) ? 'http://127.0.0.1:8000' : null,
                app()->environment(['local', 'testing']) ? 'http://localhost' : null,
            ])));

            if (!empty($allowedOrigins) && !in_array(rtrim($origin, '/'), $allowedOrigins, true)) {
                return response()->json([
                    'success' => false,
                    'error' => [
                        'code' => 'FORBIDDEN_ORIGIN',
                        'message' => 'Cross-origin requests from this domain are not authorized.',
                    ],
                ], 403);
            }
        }

        $response = $next($request);

        $response->headers->set('X-Content-Type-Options', 'nosniff');
        $response->headers->set('X-Frame-Options', 'SAMEORIGIN');
        $response->headers->set('X-XSS-Protection', '1; mode=block');
        $response->headers->set('Referrer-Policy', 'strict-origin-when-cross-origin');
        $response->headers->set('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');

        if ($request->isSecure() || $request->header('X-Forwarded-Proto') === 'https') {
            $response->headers->set('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
        }

        return $response;
    }
}
