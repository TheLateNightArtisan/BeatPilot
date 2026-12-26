<?php

namespace App\Http\Middleware;

use App\Services\FeatureFlagService;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureTenantFeatureEnabled
{
    public function __construct(
        protected FeatureFlagService $featureFlags
    ) {}

    public function handle(Request $request, Closure $next, string $featureKey): Response
    {
        $user = $request->user();
        if (!$user) {
            return response()->json([
                'status' => 'error',
                'message' => 'Authentication required.',
            ], 401);
        }

        // Super Admin can bypass tenant feature gates for administration/testing
        if ($user->isSuperAdmin()) {
            return $next($request);
        }

        if (empty($user->tenant_id) || !$this->featureFlags->isEnabled($user->tenant_id, $featureKey)) {
            return response()->json([
                'status' => 'error',
                'error' => [
                    'code' => 'FEATURE_NOT_ENABLED',
                    'message' => 'This feature is not enabled for your vendor account.',
                    'feature_key' => $featureKey,
                ],
                'message' => 'This feature is not enabled for your vendor account.',
            ], 403);
        }

        return $next($request);
    }
}
