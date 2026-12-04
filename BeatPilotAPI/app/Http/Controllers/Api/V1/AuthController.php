<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\AuditLog;
use App\Models\Device;
use App\Models\FyDatabase;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    use ApiResponseTrait;

    /**
     * Format a standardized 423 Locked response with countdown details.
     */
    protected function lockoutResponse(User $user): JsonResponse
    {
        $remainingSeconds = max(1, $user->lockoutRemainingSeconds());
        $minutes = (int) ceil($remainingSeconds / 60);

        return $this->error(
            'ACCOUNT_LOCKED',
            "Account is temporarily locked due to too many failed attempts. Please try again in {$minutes} minute(s).",
            [
                'locked_until' => $user->locked_until?->toISOString(),
                'retry_after_seconds' => $remainingSeconds,
                'attempts_remaining' => 0,
            ],
            423
        );
    }

    /**
     * Record a failed credential verification attempt and return either 423 Locked or 401/422.
     */
    protected function handleFailedAuth(
        User $user,
        Request $request,
        string $method,
        string $invalidMessage,
        int $statusOnFail = 401
    ): JsonResponse {
        $result = $user->recordFailedAuthAttempt();

        try {
            AuditLog::create([
                'tenant_id' => $user->tenant_id,
                'user_id' => $user->id,
                'action' => $result['locked'] ? 'auth.account_locked' : 'auth.failed_attempt',
                'entity_type' => 'user',
                'entity_id' => $user->id,
                'after' => [
                    'method' => $method,
                    'failed_attempts' => $user->failed_login_attempts,
                    'locked' => $result['locked'],
                    'lock_minutes' => $result['lock_minutes'],
                ],
                'ip' => $request->ip(),
                'created_at' => Carbon::now('UTC'),
            ]);
        } catch (\Throwable) {
            // Never block auth response if audit log write fails
        }

        if ($result['locked']) {
            return $this->error(
                'ACCOUNT_LOCKED',
                "Too many wrong attempts. Account locked for {$result['lock_minutes']} minutes.",
                [
                    'locked_until' => $result['locked_until'],
                    'retry_after_seconds' => $result['retry_after_seconds'],
                    'lock_minutes' => $result['lock_minutes'],
                    'attempts_remaining' => 0,
                ],
                423
            );
        }

        return $this->error(
            'AUTH_INVALID',
            "{$invalidMessage} ({$result['attempts_remaining']} attempt(s) left before 15-minute lock).",
            [
                'attempts_remaining' => $result['attempts_remaining'],
            ],
            $statusOnFail
        );
    }

    /**
     * Check user status and whether 6-digit MPIN is configured (minimal non-PII response).
     */
    public function checkUser(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'required|string|max:60',
        ]);

        $user = User::where('username', trim($validated['username']))->first();
        if (!$user || !$user->is_active) {
            return $this->error('AUTH_INVALID', 'Invalid username or credentials.', [], 401);
        }

        return $this->success([
            'username' => $user->username,
            'has_mpin' => !empty($user->mpin),
            'has_password' => !empty($user->password),
            'is_locked' => $user->isLockedOut(),
            'retry_after_seconds' => $user->isLockedOut() ? $user->lockoutRemainingSeconds() : 0,
        ]);
    }

    /**
     * Authenticate user via 6-digit MPIN or Password and issue Sanctum token.
     */
    public function login(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'required|string|max:60',
            'password' => 'nullable|string',
            'mpin' => 'nullable|string|digits:6',
            'device_uid' => 'nullable|string|max:64',
            'platform' => 'nullable|string|max:20',
            'app_version' => 'nullable|string|max:20',
            'fcm_token' => 'nullable|string|max:255',
        ]);

        $user = User::with('tenant')->where('username', trim($validated['username']))->first();

        if (!$user) {
            return $this->error('AUTH_INVALID', 'Invalid username or credentials.', [], 401);
        }

        if (!$user->is_active) {
            return $this->error('USER_INACTIVE', 'This user account has been deactivated.', [], 403);
        }

        if ($user->tenant && $user->tenant->status === 'inactive') {
            return $this->error('TENANT_INACTIVE', 'This vendor account has been deactivated.', [], 403);
        }

        if ($user->isLockedOut()) {
            return $this->lockoutResponse($user);
        }

        $mpin = $validated['mpin'] ?? null;
        $password = $validated['password'] ?? null;

        if ($mpin !== null && $mpin !== '') {
            if (empty($user->mpin)) {
                return $this->error('MPIN_NOT_SET', 'No 6-digit MPIN set for this account yet. Please set your MPIN.', [
                    'username' => $user->username,
                    'has_mpin' => false,
                ], 400);
            }
            if (!Hash::check($mpin, $user->mpin)) {
                return $this->handleFailedAuth($user, $request, 'mpin', 'Invalid 6-digit MPIN.');
            }
        } elseif ($password !== null && $password !== '') {
            if (empty($user->password)) {
                if (!empty($user->mpin)) {
                    return $this->error('USE_MPIN', 'This account uses 6-digit MPIN login. Please enter your 6-digit MPIN.', [], 400);
                }
                return $this->error('MPIN_NOT_SET', 'No password or MPIN configured. Please set your 6-digit MPIN.', [
                    'username' => $user->username,
                    'has_mpin' => false,
                ], 400);
            }
            if (!Hash::check($password, $user->password)) {
                return $this->handleFailedAuth($user, $request, 'password', 'Invalid username or password.');
            }
        } else {
            if (empty($user->mpin)) {
                return $this->error('MPIN_NOT_SET', 'Please set your 6-digit MPIN to log in.', [
                    'username' => $user->username,
                    'has_mpin' => false,
                ], 400);
            }
            return $this->error('AUTH_CREDENTIALS_REQUIRED', 'Please enter your 6-digit MPIN or password.', [], 422);
        }

        $user->clearFailedAuthAttempts();

        return $this->issueLoginResponse($user, $validated, $request);
    }

    /**
     * First-time MPIN setup ONLY (rejects unauthenticated overwrite if MPIN already exists,
     * and requires current password verification if the account has a password configured).
     */
    public function setMpin(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'required|string|max:60',
            'mpin' => 'required|string|digits:6',
            'password' => 'nullable|string',
            'device_uid' => 'nullable|string|max:64',
            'platform' => 'nullable|string|max:20',
            'app_version' => 'nullable|string|max:20',
            'fcm_token' => 'nullable|string|max:255',
        ]);

        $user = User::with('tenant')->where('username', trim($validated['username']))->first();
        if (!$user) {
            return $this->error('AUTH_INVALID', 'Invalid username or credentials.', [], 401);
        }

        if (!$user->is_active) {
            return $this->error('USER_INACTIVE', 'This user account has been deactivated.', [], 403);
        }

        if ($user->tenant && $user->tenant->status === 'inactive') {
            return $this->error('TENANT_INACTIVE', 'This vendor account has been deactivated.', [], 403);
        }

        if ($user->isLockedOut()) {
            return $this->lockoutResponse($user);
        }

        // Prevent unauthenticated MPIN reset/overwrite if MPIN already exists
        if (!empty($user->mpin)) {
            return $this->error(
                'MPIN_ALREADY_SET',
                'A 6-digit MPIN is already set for this account. Sign in to change it from your Profile.',
                [],
                403
            );
        }

        // If password exists on account, require password verification before setting initial MPIN
        if (!empty($user->password)) {
            $password = $validated['password'] ?? null;
            if (empty($password)) {
                return $this->error(
                    'PASSWORD_REQUIRED',
                    'Please verify your account password before setting a 6-digit MPIN.',
                    ['requires_password' => true],
                    403
                );
            }
            if (!Hash::check($password, $user->password)) {
                return $this->handleFailedAuth($user, $request, 'set_mpin_password', 'Invalid account password.');
            }
        }

        $user->mpin = Hash::make($validated['mpin']);
        $user->save();
        $user->clearFailedAuthAttempts();

        return $this->issueLoginResponse($user, $validated, $request, '6-Digit MPIN saved successfully.');
    }

    /**
     * Authenticated endpoint to set or update 6-digit MPIN (verifies current MPIN or current password).
     * POST /api/v1/me/mpin
     */
    public function changeMpin(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user->isLockedOut()) {
            return $this->lockoutResponse($user);
        }

        $validated = $request->validate([
            'mpin' => 'required|string|digits:6',
            'current_mpin' => 'nullable|string|digits:6',
            'current_password' => 'nullable|string',
        ]);

        if (!empty($user->mpin)) {
            $currentMpin = $validated['current_mpin'] ?? null;
            $currentPassword = $validated['current_password'] ?? null;

            if (!empty($currentMpin)) {
                if (!Hash::check($currentMpin, $user->mpin)) {
                    return $this->handleFailedAuth($user, $request, 'verify_mpin', 'Current 6-digit MPIN is incorrect.', 422);
                }
            } elseif (!empty($currentPassword) && !empty($user->password)) {
                if (!Hash::check($currentPassword, $user->password)) {
                    return $this->handleFailedAuth($user, $request, 'verify_password', 'Current password is incorrect.', 422);
                }
            } else {
                return $this->error('CURRENT_CREDENTIAL_REQUIRED', 'Please enter your current 6-digit MPIN to update it.', [], 422);
            }
        } elseif (!empty($user->password)) {
            $currentPassword = $validated['current_password'] ?? null;
            if (empty($currentPassword) || !Hash::check($currentPassword, $user->password)) {
                return $this->handleFailedAuth($user, $request, 'verify_password', 'Current password is incorrect.', 422);
            }
        }

        $user->mpin = Hash::make($validated['mpin']);
        $user->save();
        $user->clearFailedAuthAttempts();

        return $this->success([
            'message' => '6-Digit MPIN updated successfully.',
            'has_mpin' => true,
        ]);
    }

    /**
     * Helper to issue auth token, update device, and format response.
     */
    protected function issueLoginResponse(User $user, array $validated, Request $request, string $message = 'Login successful'): JsonResponse
    {
        // Register or update device if device_uid passed
        $deviceUid = $validated['device_uid'] ?? $request->header('X-Device-Id');
        if ($deviceUid) {
            Device::updateOrCreate(
                [
                    'user_id' => $user->id,
                    'device_uid' => $deviceUid,
                ],
                [
                    'tenant_id' => $user->tenant_id,
                    'platform' => $validated['platform'] ?? $request->header('X-Platform', 'android'),
                    'app_version' => $validated['app_version'] ?? $request->header('X-App-Version', '1.0.0'),
                    'fcm_token' => $validated['fcm_token'] ?? null,
                    'last_seen_at' => Carbon::now('UTC'),
                ]
            );
        }

        // Create Sanctum personal access token (30-day expiry)
        $token = $user->createToken(
            name: 'mobile-app',
            abilities: ['*'],
            expiresAt: Carbon::now('UTC')->addDays(30)
        );

        $user->last_login_at = Carbon::now('UTC');
        $user->save();

        // Get current active financial year
        $currentDate = Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString();
        $currentFy = FyDatabase::where('start_date', '<=', $currentDate)
            ->where('end_date', '>=', $currentDate)
            ->first() ?? FyDatabase::where('status', 'open')->first();

        return $this->success([
            'token' => $token->plainTextToken,
            'message' => $message,
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'role' => $user->role,
                'phone' => $user->phone,
                'has_mpin' => !empty($user->mpin),
                'must_change_password' => (bool) $user->must_change_password,
            ],
            'role' => $user->role,
            'tenant' => $user->tenant ? [
                'id' => $user->tenant->id,
                'code' => $user->tenant->code,
                'name' => $user->tenant->name,
                'data_epoch' => (int) ($user->tenant->data_epoch ?? 1),
            ] : null,
            'min_app_version' => config('app.min_app_version', '1.0.0'),
            'fy_current' => $currentFy ? [
                'fy_code' => $currentFy->fy_code,
                'db_key' => $currentFy->db_key,
                'status' => $currentFy->status,
            ] : null,
        ]);
    }

    /**
     * Refresh / rotate current token for 30 more days.
     */
    public function refresh(Request $request): JsonResponse
    {
        $user = $request->user();
        $request->user()->currentAccessToken()->delete();

        $newToken = $user->createToken(
            name: 'mobile-app',
            abilities: ['*'],
            expiresAt: Carbon::now('UTC')->addDays(30)
        );

        return $this->success([
            'token' => $newToken->plainTextToken,
        ]);
    }

    /**
     * Revoke current token.
     */
    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return $this->success([
            'message' => 'Successfully logged out.',
        ]);
    }

    /**
     * Get authenticated user profile.
     */
    public function me(Request $request): JsonResponse
    {
        $user = $request->user()->load('tenant');

        return $this->success([
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'role' => $user->role,
                'phone' => $user->phone,
                'has_mpin' => !empty($user->mpin),
                'must_change_password' => (bool) $user->must_change_password,
            ],
            'tenant' => $user->tenant ? [
                'id' => $user->tenant->id,
                'code' => $user->tenant->code,
                'name' => $user->tenant->name,
                'data_epoch' => (int) ($user->tenant->data_epoch ?? 1),
            ] : null,
        ]);
    }

    /**
     * Change user password.
     */
    public function changePassword(Request $request): JsonResponse
    {
        $user = $request->user();

        if ($user->isLockedOut()) {
            return $this->lockoutResponse($user);
        }

        $requiresCurrent = !empty($user->password) && !(bool) $user->must_change_password;

        $rules = [
            'new_password' => 'required|string|min:6',
        ];
        if ($requiresCurrent) {
            $rules['current_password'] = 'required|string';
        }

        $validated = $request->validate($rules);

        if ($requiresCurrent && !Hash::check($validated['current_password'], $user->password)) {
            return $this->handleFailedAuth($user, $request, 'change_password', 'Current password is incorrect.', 422);
        }

        $user->password = Hash::make($validated['new_password']);
        $user->must_change_password = false;
        $user->save();
        $user->clearFailedAuthAttempts();

        return $this->success([
            'message' => 'Password updated successfully.',
            'must_change_password' => false,
        ]);
    }
}
