<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\FeatureAuditLog;
use App\Models\FeatureDefinition;
use App\Models\VendorFeatureRequest;
use App\Services\FeatureFlagService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class FeatureRequestController extends Controller
{
    public function __construct(
        protected FeatureFlagService $featureFlags
    ) {}

    /**
     * GET /api/v1/features
     * Returns enabled feature flags for the authenticated user's vendor tenant only.
     */
    public function myFeatures(Request $request): JsonResponse
    {
        $user = $request->user();
        if (empty($user->tenant_id)) {
            return response()->json([
                'status' => 'success',
                'data' => [
                    'features' => [],
                    'definitions' => FeatureDefinition::where('is_active', true)->orderBy('key')->get(),
                ],
            ]);
        }

        return response()->json([
            'status' => 'success',
            'data' => [
                'features' => $this->featureFlags->getTenantFeatures($user->tenant_id),
                'definitions' => FeatureDefinition::where('is_active', true)->orderBy('key')->get(),
            ],
        ]);
    }

    /**
     * GET /api/v1/feature-requests
     * Vendors see ONLY their own requests. Super Admin sees all requests.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = VendorFeatureRequest::withoutTenantScope()
            ->with(['tenant:id,name,code', 'requester:id,name,username', 'reviewer:id,name,username'])
            ->orderByDesc('created_at');

        if (!$user->isSuperAdmin()) {
            $query->where('tenant_id', $user->tenant_id);
        } elseif ($request->filled('tenant_id')) {
            $query->where('tenant_id', $request->input('tenant_id'));
        }

        if ($request->filled('status')) {
            $query->where('status', $request->input('status'));
        }

        return response()->json([
            'status' => 'success',
            'data' => $query->get(),
        ]);
    }

    /**
     * POST /api/v1/feature-requests
     * Submit a vendor-specific feature request (manager/admin of a vendor).
     */
    public function store(Request $request): JsonResponse
    {
        $user = $request->user();
        if (!in_array($user->role, ['super_admin', 'admin', 'manager'], true)) {
            return response()->json([
                'status' => 'error',
                'message' => 'Only Vendor Admin or Manager can submit feature requests.',
            ], 403);
        }
        if (empty($user->tenant_id)) {
            return response()->json([
                'status' => 'error',
                'message' => 'No vendor tenant associated with this account.',
            ], 422);
        }

        $validated = $request->validate([
            'feature_key' => ['required', 'string', 'max:64', 'regex:/^[a-z0-9_]+$/'],
            'title' => 'required|string|max:150',
            'description' => 'nullable|string|max:2000',
            'business_justification' => 'nullable|string|max:2000',
        ]);

        // Prevent duplicate pending request for same tenant + feature_key
        $existingPending = VendorFeatureRequest::withoutTenantScope()
            ->where('tenant_id', $user->tenant_id)
            ->where('feature_key', $validated['feature_key'])
            ->where('status', 'pending')
            ->exists();
        if ($existingPending) {
            return response()->json([
                'status' => 'error',
                'message' => 'A pending request for this feature already exists for your organization.',
            ], 422);
        }

        $featureRequest = VendorFeatureRequest::create([
            'tenant_id' => $user->tenant_id,
            'requested_by' => $user->id,
            'feature_key' => $validated['feature_key'],
            'title' => trim($validated['title']),
            'description' => isset($validated['description']) ? trim($validated['description']) : null,
            'business_justification' => isset($validated['business_justification']) ? trim($validated['business_justification']) : null,
            'status' => 'pending',
        ]);

        $this->featureFlags->logAction(
            $user->tenant_id,
            $featureRequest->feature_key,
            'requested',
            $user->id,
            $featureRequest->id,
            null,
            ['status' => 'pending', 'title' => $featureRequest->title],
            $request->ip()
        );

        return response()->json([
            'status' => 'success',
            'message' => 'Feature request submitted for admin review.',
            'data' => $featureRequest,
        ], 201);
    }

    /**
     * POST /api/v1/admin/feature-requests/{id}/review
     * Super Admin approves or rejects a vendor feature request.
     * Approved features are enabled ONLY for the requesting vendor tenant.
     */
    public function review(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if (!$user->isSuperAdmin()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Forbidden. Super Admin role required to review feature requests.',
            ], 403);
        }

        $featureRequest = VendorFeatureRequest::withoutTenantScope()->find($id);
        if (!$featureRequest) {
            return response()->json(['status' => 'error', 'message' => 'Feature request not found.'], 404);
        }

        if ($featureRequest->status !== 'pending') {
            return response()->json([
                'status' => 'error',
                'message' => "Feature request has already been {$featureRequest->status}.",
            ], 422);
        }

        $validated = $request->validate([
            'decision' => 'required|string|in:approved,rejected',
            'review_notes' => 'nullable|string|max:1000',
        ]);

        $now = Carbon::now('UTC');
        $before = ['status' => $featureRequest->status];

        $featureRequest->update([
            'status' => $validated['decision'],
            'reviewed_by' => $user->id,
            'reviewed_at' => $now,
            'review_notes' => isset($validated['review_notes']) ? trim($validated['review_notes']) : null,
        ]);

        $this->featureFlags->logAction(
            $featureRequest->tenant_id,
            $featureRequest->feature_key,
            $validated['decision'],
            $user->id,
            $featureRequest->id,
            $before,
            ['status' => $validated['decision'], 'review_notes' => $featureRequest->review_notes],
            $request->ip()
        );

        $flag = null;
        if ($validated['decision'] === 'approved') {
            $flag = $this->featureFlags->setFlag(
                $featureRequest->tenant_id,
                $featureRequest->feature_key,
                true,
                $user->id,
                $featureRequest->id,
                $featureRequest->review_notes,
                $request->ip()
            );
        }

        return response()->json([
            'status' => 'success',
            'message' => "Feature request {$validated['decision']} successfully.",
            'data' => [
                'request' => $featureRequest->fresh(),
                'flag' => $flag,
            ],
        ]);
    }

    /**
     * POST /api/v1/admin/features/toggle
     * Super Admin activates or deactivates a feature flag for ONE specific vendor tenant.
     */
    public function toggleFlag(Request $request): JsonResponse
    {
        $user = $request->user();
        if (!$user->isSuperAdmin()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Forbidden. Super Admin role required.',
            ], 403);
        }

        $validated = $request->validate([
            'tenant_id' => 'required|string|max:36',
            'feature_key' => ['required', 'string', 'max:64', 'regex:/^[a-z0-9_]+$/'],
            'is_enabled' => 'required|boolean',
            'notes' => 'nullable|string|max:1000',
        ]);

        $flag = $this->featureFlags->setFlag(
            $validated['tenant_id'],
            $validated['feature_key'],
            (bool) $validated['is_enabled'],
            $user->id,
            null,
            $validated['notes'] ?? null,
            $request->ip()
        );

        return response()->json([
            'status' => 'success',
            'message' => $flag->is_enabled ? 'Feature activated for vendor.' : 'Feature deactivated for vendor.',
            'data' => $flag,
        ]);
    }

    /**
     * GET /api/v1/feature-requests/audit-logs
     * Audit trail scoped to requesting vendor (or all for Super Admin).
     */
    public function auditLogs(Request $request): JsonResponse
    {
        $user = $request->user();
        $query = FeatureAuditLog::withoutTenantScope()->orderByDesc('created_at');

        if (!$user->isSuperAdmin()) {
            $query->where('tenant_id', $user->tenant_id);
        } elseif ($request->filled('tenant_id')) {
            $query->where('tenant_id', $request->input('tenant_id'));
        }

        if ($request->filled('feature_key')) {
            $query->where('feature_key', $request->input('feature_key'));
        }

        return response()->json([
            'status' => 'success',
            'data' => $query->limit(200)->get(),
        ]);
    }
}
