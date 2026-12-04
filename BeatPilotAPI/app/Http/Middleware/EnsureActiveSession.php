<?php

namespace App\Http\Middleware;

use App\Models\Tenant;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureActiveSession
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (!$user) {
            return response()->json([
                'status' => 'error',
                'error' => [
                    'code' => 'SESSION_REVOKED',
                    'message' => 'Authentication session expired. Please sign in again.',
                ],
                'message' => 'Authentication session expired. Please sign in again.',
            ], 401);
        }

        // Check organization/vendor active status FIRST (prevents orphan actions if whole vendor removed)
        if (!$user->isSuperAdmin()) {
            $tenant = Tenant::where('id', $user->tenant_id)->first();
            if (!$tenant || $tenant->status !== 'active') {
                return response()->json([
                    'status' => 'error',
                    'error' => [
                        'code' => 'TENANT_INACTIVE',
                        'message' => 'This vendor organization is no longer active. Please contact support.',
                        'can_quarantine_rescue' => false,
                    ],
                    'message' => 'This vendor organization is no longer active. Please contact support.',
                ], 401);
            }
        } else {
            $tenant = null;
        }

        // Check user active/non-deleted status
        if ($user->deleted_at !== null || !$user->is_active) {
            return response()->json([
                'status' => 'error',
                'error' => [
                    'code' => 'USER_INACTIVE',
                    'message' => 'Your account has been deactivated by your administrator.',
                    'can_quarantine_rescue' => true,
                ],
                'message' => 'Your account has been deactivated by your administrator.',
            ], 401);
        }

        // Enforce explicit force-logout timestamps on user or tenant for real Sanctum tokens
        $token = $user->currentAccessToken();
        if ($token instanceof \Laravel\Sanctum\PersonalAccessToken && $token->created_at) {
            if ($user->force_logout_at && $token->created_at->lt($user->force_logout_at)) {
                return response()->json([
                    'status' => 'error',
                    'error' => [
                        'code' => 'SESSION_REVOKED',
                        'message' => 'Your session was signed out by an administrator. Please log in again.',
                    ],
                    'message' => 'Your session was signed out by an administrator. Please log in again.',
                ], 401);
            }

            if ($tenant && $tenant->force_logout_at && $token->created_at->lt($tenant->force_logout_at)) {
                return response()->json([
                    'status' => 'error',
                    'error' => [
                        'code' => 'SESSION_REVOKED',
                        'message' => 'Your organization session was reset by an administrator. Please log in again.',
                    ],
                    'message' => 'Your organization session was reset by an administrator. Please log in again.',
                ], 401);
            }
        }

        return $next($request);
    }
}
