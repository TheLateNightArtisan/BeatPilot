<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Device;
use App\Models\FyDatabase;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    use ApiResponseTrait;

    /**
     * Check user status and whether 6-digit MPIN is configured.
     */
    public function checkUser(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'required|string',
        ]);

        $user = User::with('tenant')->where('username', $validated['username'])->first();
        if (!$user) {
            return $this->error('USER_NOT_FOUND', 'User account not found.', [], 404);
        }

        if (!$user->is_active) {
            return $this->error('USER_INACTIVE', 'This user account has been deactivated.', [], 403);
        }

        return $this->success([
            'username' => $user->username,
            'name' => $user->name,
            'role' => $user->role,
            'has_mpin' => !empty($user->mpin),
            'has_password' => !empty($user->password),
            'tenant' => $user->tenant ? [
                'id' => $user->tenant->id,
                'name' => $user->tenant->name,
            ] : null,
        ]);
    }

    /**
     * Authenticate user via 6-digit MPIN or Password and issue Sanctum token.
     */
    public function login(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'required|string',
            'password' => 'nullable|string',
            'mpin' => 'nullable|string|digits:6',
            'device_uid' => 'nullable|string|max:64',
            'platform' => 'nullable|string|max:20',
            'app_version' => 'nullable|string|max:20',
            'fcm_token' => 'nullable|string|max:255',
        ]);

        $user = User::with('tenant')->where('username', $validated['username'])->first();

        if (!$user) {
            return $this->error('AUTH_INVALID', 'Invalid username or credentials.', [], 401);
        }

        if (!$user->is_active) {
            return $this->error('USER_INACTIVE', 'This user account has been deactivated.', [], 403);
        }

        if ($user->tenant && $user->tenant->status === 'inactive') {
            return $this->error('TENANT_INACTIVE', 'This vendor account has been deactivated.', [], 403);
        }

        $mpin = $validated['mpin'] ?? null;
        $password = $validated['password'] ?? null;

        if ($mpin !== null && $mpin !== '') {
            if (empty($user->mpin)) {
                return $this->error('MPIN_NOT_SET', 'No 6-digit MPIN set for this account yet. Please set your MPIN.', [
                    'username' => $user->username,
                    'name' => $user->name,
                    'has_mpin' => false,
                ], 400);
            }
            if (!Hash::check($mpin, $user->mpin)) {
                return $this->error('AUTH_INVALID', 'Invalid 6-digit MPIN.', [], 401);
            }
        } elseif ($password !== null && $password !== '') {
            if (empty($user->password)) {
                if (!empty($user->mpin)) {
                    return $this->error('USE_MPIN', 'This account uses 6-digit MPIN login. Please enter your 6-digit MPIN.', [], 400);
                } else {
                    return $this->error('MPIN_NOT_SET', 'No password or MPIN configured. Please set your 6-digit MPIN.', [
                        'username' => $user->username,
                        'name' => $user->name,
                        'has_mpin' => false,
                    ], 400);
                }
            }
            if (!Hash::check($password, $user->password)) {
                return $this->error('AUTH_INVALID', 'Invalid username or password.', [], 401);
            }
        } else {
            // Neither provided
            if (empty($user->mpin)) {
                return $this->error('MPIN_NOT_SET', 'Please set your 6-digit MPIN to log in.', [
                    'username' => $user->username,
                    'name' => $user->name,
                    'has_mpin' => false,
                ], 400);
            }
            return $this->error('AUTH_CREDENTIALS_REQUIRED', 'Please enter your 6-digit MPIN or password.', [], 422);
        }

        return $this->issueLoginResponse($user, $validated, $request);
    }

    /**
     * Set or reset 6-digit MPIN (individual user sets own code via app).
     */
    public function setMpin(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'username' => 'nullable|string',
            'mpin' => 'required|string|digits:6',
            'device_uid' => 'nullable|string|max:64',
            'platform' => 'nullable|string|max:20',
            'app_version' => 'nullable|string|max:20',
            'fcm_token' => 'nullable|string|max:255',
        ]);

        $user = $request->user();
        if (!$user) {
            if (empty($validated['username'])) {
                return $this->error('USERNAME_REQUIRED', 'Username is required to set 6-digit MPIN.', [], 422);
            }
            $user = User::with('tenant')->where('username', $validated['username'])->first();
            if (!$user) {
                return $this->error('USER_NOT_FOUND', 'User account not found.', [], 404);
            }
        }

        if (!$user->is_active) {
            return $this->error('USER_INACTIVE', 'This user account has been deactivated.', [], 403);
        }

        // Save hashed 6-digit MPIN
        $user->mpin = Hash::make($validated['mpin']);
        $user->save();

        return $this->issueLoginResponse($user, $validated, $request, '6-Digit MPIN saved successfully.');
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
            ] : null,
        ]);
    }

    /**
     * Change user password.
     */
    public function changePassword(Request $request): JsonResponse
    {
        $user = $request->user();
        $requiresCurrent = !empty($user->password) && !(bool) $user->must_change_password;

        $rules = [
            'new_password' => 'required|string|min:6',
        ];
        if ($requiresCurrent) {
            $rules['current_password'] = 'required|string';
        }

        $validated = $request->validate($rules);

        if ($requiresCurrent && !Hash::check($validated['current_password'], $user->password)) {
            return $this->error('VALIDATION_FAILED', 'Current password is incorrect.', [
                'current_password' => ['Incorrect current password.'],
            ], 422);
        }

        $user->password = Hash::make($validated['new_password']);
        $user->must_change_password = false;
        $user->save();

        return $this->success([
            'message' => 'Password updated successfully.',
            'must_change_password' => false,
        ]);
    }
}
