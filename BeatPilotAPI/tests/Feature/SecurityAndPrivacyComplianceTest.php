<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class SecurityAndPrivacyComplianceTest extends TestCase
{
    use DatabaseTransactions;

    /**
     * Test security headers on all responses.
     */
    public function test_security_headers_are_present_on_responses(): void
    {
        $response = $this->get('/api/v1/health');

        $response->assertStatus(200);
        $response->assertHeader('X-Content-Type-Options', 'nosniff');
        $response->assertHeader('X-Frame-Options', 'SAMEORIGIN');
        $response->assertHeader('X-XSS-Protection', '1; mode=block');
        $response->assertHeader('Referrer-Policy', 'strict-origin-when-cross-origin');

        // Test authorized hosted domain origin
        $hostedResponse = $this->withHeaders([
            'Origin' => 'https://beatpilothost.yagneshbhanani.com',
        ])->get('/api/v1/health');
        $hostedResponse->assertStatus(200);

        // Test unauthorized foreign origin is blocked
        $forbiddenResponse = $this->withHeaders([
            'Origin' => 'https://unauthorized-evil-site.com',
        ])->getJson('/api/v1/health');
        $forbiddenResponse->assertStatus(403)
            ->assertJsonPath('error.code', 'FORBIDDEN_ORIGIN');
    }

    /**
     * Test public Privacy Policy web page and API endpoint.
     */
    public function test_public_privacy_policy_web_page_and_api(): void
    {
        // 1. Web Policy HTML
        $webResponse = $this->get('/privacy-policy');
        $webResponse->assertStatus(200);
        $webResponse->assertSee('Privacy Policy &amp; Data Protection', false);
        $webResponse->assertSee('Digital Personal Data Protection Act, 2023');
        $webResponse->assertSee('grievance@beatpilot.app');

        // 2. API Policy JSON
        $apiResponse = $this->getJson('/api/v1/privacy-policy');
        $apiResponse->assertStatus(200)
            ->assertJsonPath('data.app_name', 'BeatPilot')
            ->assertJsonPath('data.jurisdiction', 'India (Digital Personal Data Protection Act, 2023 - DPDP Act)')
            ->assertJsonStructure([
                'data' => [
                    'app_name',
                    'effective_date',
                    'data_fiduciary' => [
                        'name',
                        'contact_email',
                        'grievance_officer' => ['name', 'email', 'statutory_response_days'],
                    ],
                    'purposes_of_processing',
                    'categories_collected',
                    'retention_policy',
                    'data_principal_rights',
                    'security_safeguards',
                ],
            ]);
    }

    /**
     * Test user privacy summary and data export (DPDP Section 11 - Right to Access).
     */
    public function test_data_principal_privacy_summary_and_export(): void
    {
        $user = User::where('username', 'exec1')->first();
        $this->assertNotNull($user);

        // Privacy summary
        $summaryResponse = $this->actingAs($user)->getJson('/api/v1/me/privacy');
        $summaryResponse->assertStatus(200)
            ->assertJsonPath('data.data_principal', $user->name)
            ->assertJsonPath('data.rights.can_export', true)
            ->assertJsonPath('data.rights.can_delete', true);

        // Data export
        $exportResponse = $this->actingAs($user)->getJson('/api/v1/me/export-data');
        $exportResponse->assertStatus(200)
            ->assertJsonStructure([
                'data' => [
                    'exported_at',
                    'profile' => ['id', 'name', 'username', 'role', 'phone'],
                    'devices',
                ],
            ]);
    }

    /**
     * Test account deletion with DPDP Act Section 12 & Google Play compliance.
     */
    public function test_account_deletion_anonymizes_profile_and_revokes_tokens(): void
    {
        $user = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => User::where('username', 'manager1')->value('tenant_id'),
            'name' => 'Temporary Test Executive',
            'username' => 'temp_exec_' . Str::random(6),
            'password' => Hash::make('Secret@123'),
            'role' => 'executive',
            'phone' => '9999988888',
            'is_active' => true,
        ]);

        $token = $user->createToken('test-token');

        // Deletion fails with incorrect password
        $failResponse = $this->actingAs($user)->deleteJson('/api/v1/me/account', [
            'password' => 'WrongPassword',
            'confirmation' => 'CONFIRM',
        ]);
        $failResponse->assertStatus(403)
            ->assertJsonPath('error.code', 'AUTH_FAILED');

        // Deletion succeeds with correct password
        $successResponse = $this->actingAs($user)->deleteJson('/api/v1/me/account', [
            'password' => 'Secret@123',
            'confirmation' => 'CONFIRM',
        ]);
        $successResponse->assertStatus(200);

        // Verify user profile is deactivated and personal data anonymized
        $user->refresh();
        $this->assertFalse((bool) $user->is_active);
        $this->assertNull($user->phone);
        $this->assertStringStartsWith('Deleted User', $user->name);
        $this->assertStringStartsWith('deleted_', $user->username);

        // Verify tokens are revoked
        $this->assertEquals(0, $user->tokens()->count());
    }

    /**
     * Test BOLA / IDOR protection on report export download.
     */
    public function test_cross_tenant_report_export_access_is_forbidden(): void
    {
        $tenant1User = User::where('username', 'manager1')->first();
        $this->assertNotNull($tenant1User);

        $otherTenantUser = User::where('tenant_id', '!=', $tenant1User->tenant_id)->first();
        if (!$otherTenantUser) {
            $foreignTenant = \App\Models\Tenant::create([
                'id' => (string) Str::uuid(),
                'code' => 'FRG' . strtoupper(Str::random(4)),
                'name' => 'Foreign Vendor Corp',
                'status' => 'active',
            ]);
            $otherTenantUser = User::create([
                'id' => (string) Str::uuid(),
                'tenant_id' => $foreignTenant->id,
                'name' => 'Foreign Vendor Manager',
                'username' => 'foreign_manager_' . Str::random(4),
                'password' => Hash::make('Admin@123'),
                'role' => 'manager',
                'is_active' => true,
            ]);
        }

        $exportId = (string) Str::uuid();
        Cache::put("export_{$exportId}", [
            'status' => 'completed',
            'format' => 'csv',
            'user_id' => $tenant1User->id,
            'tenant_id' => $tenant1User->tenant_id,
            'completed_at' => now()->toISOString(),
        ], 3600);

        // Tenant 1 user can access
        $allowedResponse = $this->actingAs($tenant1User)->getJson("/api/v1/reports/export/{$exportId}");
        $allowedResponse->assertStatus(200);

        // Tenant 2 user is forbidden (403 BOLA/IDOR protection)
        $forbiddenResponse = $this->actingAs($otherTenantUser)->getJson("/api/v1/reports/export/{$exportId}");
        $forbiddenResponse->assertStatus(403);
    }
}
