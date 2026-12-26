<?php

namespace Tests\Feature;

use App\Models\FeatureAuditLog;
use App\Models\FeatureDefinition;
use App\Models\Tenant;
use App\Models\User;
use App\Services\FeatureFlagService;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class VendorFeatureFlagsTest extends TestCase
{
    private function makeTenant(string $prefix): Tenant
    {
        return Tenant::create([
            'code' => strtoupper($prefix . '_' . Str::random(6)),
            'name' => "Vendor {$prefix}",
            'status' => 'active',
        ]);
    }

    private function makeUser(?Tenant $tenant, string $role): User
    {
        return User::create([
            'tenant_id' => $tenant?->id,
            'role' => $role,
            'name' => ucfirst($role),
            'username' => 'fv_' . Str::random(8),
            'password' => Hash::make('StrongPass@123'),
            'is_active' => true,
        ]);
    }

    public function test_vendor_feature_request_approval_isolation_and_audit_trail(): void
    {
        $vendorA = $this->makeTenant('VA');
        $vendorB = $this->makeTenant('VB');
        $adminA = $this->makeUser($vendorA, 'admin');
        $adminB = $this->makeUser($vendorB, 'admin');
        $superAdmin = $this->makeUser(null, 'super_admin');

        FeatureDefinition::updateOrCreate(
            ['key' => 'custom_nirma_order_sheet'],
            [
                'name' => 'Nirma Wholesale Order Sheet Export',
                'category' => 'reports',
                'is_global_default' => false,
                'is_active' => true,
            ]
        );

        // Register a temporary feature-gated endpoint for server-side enforcement verification
        Route::middleware(['api', 'auth:sanctum', 'feature:custom_nirma_order_sheet'])
            ->get('/api/v1/__test/nirma-feature-check', fn () => response()->json(['ok' => true]));

        // Vendor A submits feature request
        Sanctum::actingAs($adminA);
        $reqRes = $this->postJson('/api/v1/feature-requests', [
            'feature_key' => 'custom_nirma_order_sheet',
            'title' => 'Need Nirma Order Sheet',
            'business_justification' => 'Distributor requires grouped PDF/Excel sheet.',
        ])->assertStatus(201);
        $requestId = $reqRes->json('data.id');

        // Duplicate pending request rejected
        $this->postJson('/api/v1/feature-requests', [
            'feature_key' => 'custom_nirma_order_sheet',
            'title' => 'Duplicate',
        ])->assertStatus(422);

        // Vendor A cannot access gated endpoint before approval
        $this->getJson('/api/v1/__test/nirma-feature-check')->assertStatus(403);

        // Vendor Admin cannot self-approve
        $this->postJson("/api/v1/admin/feature-requests/{$requestId}/review", [
            'decision' => 'approved',
        ])->assertStatus(403);

        // Super Admin approves ONLY for Vendor A
        Sanctum::actingAs($superAdmin);
        $this->postJson("/api/v1/admin/feature-requests/{$requestId}/review", [
            'decision' => 'approved',
            'review_notes' => 'Approved for Vendor A pilot.',
        ])->assertStatus(200);

        // Vendor A now has feature enabled and passes backend middleware
        Sanctum::actingAs($adminA);
        $this->assertTrue($this->getJson('/api/v1/features')->json('data.features.custom_nirma_order_sheet'));
        $this->getJson('/api/v1/__test/nirma-feature-check')->assertStatus(200);

        // Vendor B MUST NOT see Vendor A's request or access the gated endpoint
        Sanctum::actingAs($adminB);
        $this->assertFalse($this->getJson('/api/v1/features')->json('data.features.custom_nirma_order_sheet'));
        $this->getJson('/api/v1/__test/nirma-feature-check')->assertStatus(403);
        $this->getJson('/api/v1/feature-requests')->assertStatus(200)->assertJsonCount(0, 'data');

        // Super Admin deactivates feature for Vendor A
        Sanctum::actingAs($superAdmin);
        $this->postJson('/api/v1/admin/features/toggle', [
            'tenant_id' => $vendorA->id,
            'feature_key' => 'custom_nirma_order_sheet',
            'is_enabled' => false,
            'notes' => 'Pilot ended.',
        ])->assertStatus(200);

        Sanctum::actingAs($adminA);
        $this->getJson('/api/v1/__test/nirma-feature-check')->assertStatus(403);

        // Verify complete audit history (requested -> approved -> activated -> deactivated)
        $actions = FeatureAuditLog::withoutTenantScope()
            ->where('tenant_id', $vendorA->id)
            ->where('feature_key', 'custom_nirma_order_sheet')
            ->pluck('action')
            ->all();
        $this->assertContains('requested', $actions);
        $this->assertContains('approved', $actions);
        $this->assertContains('activated', $actions);
        $this->assertContains('deactivated', $actions);
    }
}
