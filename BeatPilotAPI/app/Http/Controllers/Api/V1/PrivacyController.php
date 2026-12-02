<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Device;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class PrivacyController extends Controller
{
    use ApiResponseTrait;

    /**
     * Get DPDP Act 2023 & Google Play compliant Privacy Policy.
     * Returns JSON for API requests / Accept: application/json, and full HTML for web browsers.
     * GET /api/v1/privacy-policy
     * GET /privacy-policy
     */
    public function getPolicy(Request $request): Response|JsonResponse
    {
        // If accessed directly from browser without JSON preference or api prefix, serve full HTML page
        if (!$request->wantsJson() && !$request->is('api/*')) {
            return $this->webPolicy($request);
        }

        return $this->success([
            'app_name' => 'BeatPilot',
            'effective_date' => '2026-11-24',
            'jurisdiction' => 'India (Digital Personal Data Protection Act, 2023 - DPDP Act)',
            'data_fiduciary' => [
                'name' => 'BeatPilot Field Sales Platform',
                'service' => 'B2B Field Order Booking & Route Navigation SaaS',
                'contact_email' => 'privacy@beatpilot.app',
                'grievance_officer' => [
                    'name' => 'Data Protection & Grievance Officer',
                    'email' => 'grievance@beatpilot.app',
                    'address' => 'BeatPilot Compliance Cell, India',
                    'statutory_response_days' => 30,
                ],
            ],
            'purposes_of_processing' => [
                'Field sales order booking and daily route management',
                'Inventory dispatch, fulfillment, and customer invoice generation',
                'Offline synchronization between mobile client and enterprise backend',
                'Multi-tenant distributor operations and statutory GST tax audit records',
            ],
            'categories_collected' => [
                'Identity Data' => ['Name', 'Username', 'Role', 'Assigned Vendor ID'],
                'Contact Data' => ['Mobile Phone Number', 'Retailer Shop Address'],
                'Technical & Device Data' => ['Device UID', 'Platform/OS', 'App Version', 'FCM Push Token'],
                'Transactional Data' => ['Booking numbers', 'Order timestamps', 'Item quantities'],
            ],
            'retention_policy' => [
                'account_data' => 'Retained for active employment duration; purged/anonymized upon verified deletion request.',
                'statutory_financial_records' => 'Preserved for 72 months (6 years) as mandated under Indian Goods and Services Tax (GST) Act, 2017.',
            ],
            'data_principal_rights' => [
                'Right to Access (Section 11)' => 'Available via GET /api/v1/me/export-data',
                'Right to Correction (Section 12)' => 'Available via Admin Portal and User Profile Settings',
                'Right to Erasure (Section 12)' => 'Available via DELETE /api/v1/me/account and public web deletion portal',
                'Right of Grievance Redressal (Section 13)' => 'Direct submission to grievance@beatpilot.app',
            ],
            'security_safeguards' => [
                'Transit Encryption' => 'TLS 1.2 / TLS 1.3 enforced for all network communications',
                'At-Rest Encryption' => 'AES-256 / SQLCipher device database encryption; EncryptedSharedPreferences on Android',
                'Access Control' => 'Strict tenant-isolated databases with role-based access control',
            ],
            'account_deletion_url' => url('/privacy-policy#deletion'),
        ]);
    }

    /**
     * Get current user's data profile summary.
     * GET /api/v1/me/privacy
     */
    public function getUserPrivacySummary(Request $request): JsonResponse
    {
        $user = $request->user();

        $deviceCount = Device::where('user_id', $user->id)->count();

        return $this->success([
            'user_id' => $user->id,
            'data_principal' => $user->name,
            'phone' => $user->phone,
            'username' => $user->username,
            'role' => $user->role,
            'registered_devices' => $deviceCount,
            'account_created_at' => $user->created_at?->toISOString(),
            'last_login_at' => $user->last_login_at,
            'rights' => [
                'can_export' => true,
                'can_delete' => true,
            ],
        ]);
    }

    /**
     * Export all personal data associated with the user (DPDP Section 11 - Right to Access).
     * GET /api/v1/me/export-data
     */
    public function exportUserData(Request $request): JsonResponse
    {
        $user = $request->user()->load('tenant');
        $devices = Device::where('user_id', $user->id)->get();

        return $this->success([
            'exported_at' => Carbon::now('UTC')->toISOString(),
            'profile' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'phone' => $user->phone,
                'role' => $user->role,
                'tenant' => $user->tenant?->name,
                'is_active' => (bool) $user->is_active,
                'created_at' => $user->created_at?->toISOString(),
            ],
            'devices' => $devices->map(fn ($d) => [
                'device_uid' => $d->device_uid,
                'platform' => $d->platform,
                'app_version' => $d->app_version,
                'last_seen_at' => $d->last_seen_at,
            ]),
        ]);
    }

    /**
     * Request account deletion and anonymization (DPDP Section 12 & Google Play Policy).
     * DELETE /api/v1/me/account
     */
    public function deleteAccount(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isLockedOut()) {
            return $this->error('ACCOUNT_LOCKED', 'Account verification temporarily locked due to repeated failed attempts.', [], 423);
        }

        $validated = $request->validate([
            'password' => 'required|string',
            'confirmation' => 'required|in:DELETE,CONFIRM',
        ]);

        if (empty($user->password) || !Hash::check($validated['password'], $user->password)) {
            $user->recordFailedAuthAttempt();
            return $this->error('AUTH_FAILED', 'Password verification failed. Account deletion aborted.', [], 403);
        }

        $user->clearFailedAuthAttempts();

        DB::beginTransaction();
        try {
            // Revoke all API tokens
            $user->tokens()->delete();

            // Deregister devices
            Device::where('user_id', $user->id)->delete();

            // Anonymize personal profile attributes while retaining transactional foreign keys for audit
            $user->is_active = false;
            $user->name = 'Deleted User ' . substr($user->id, 0, 8);
            $user->phone = null;
            $user->mpin = null;
            $user->username = 'deleted_' . bin2hex(random_bytes(6));
            $user->password = Hash::make(bin2hex(random_bytes(16)));
            $user->save();

            DB::commit();

            return $this->success([
                'message' => 'Account successfully deactivated and personal data anonymized in compliance with DPDP Act 2023.',
            ]);
        } catch (\Throwable $e) {
            DB::rollBack();
            return $this->error('DELETION_FAILED', 'Failed to process account deletion.', [], 500);
        }
    }

    /**
     * Public responsive Web Privacy Policy page (for Google Play Console URL requirement).
     * GET /privacy-policy
     */
    public function webPolicy(Request $request): Response|JsonResponse
    {
        if ($request->wantsJson()) {
            return $this->getPolicy($request);
        }

        $html = view('privacy-policy')->render();
        return response($html, 200, ['Content-Type' => 'text/html; charset=UTF-8']);
    }
}
