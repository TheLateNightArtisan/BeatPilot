<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Notification;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class E2EComprehensiveFlowTest extends TestCase
{
    private function makeTenant(string $prefix, string $status = 'active'): Tenant
    {
        return Tenant::create([
            'code' => strtoupper($prefix . '_' . Str::random(6)),
            'name' => "Tenant {$prefix}",
            'status' => $status,
        ]);
    }

    private function makeUser(?Tenant $tenant, string $role = 'admin'): User
    {
        return User::create([
            'tenant_id' => $tenant?->id,
            'role' => $role,
            'name' => ucfirst($role),
            'username' => 'e2e_' . Str::random(8),
            'password' => Hash::make('StrongPass@123'),
            'is_active' => true,
        ]);
    }

    public function test_bulk_upload_beats_rejects_overlong_fields_cleanly(): void
    {
        $tenant = $this->makeTenant('BT');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        $csv = implode("\n", [
            'Beat Name,Beat Code,Area Name',
            'Valid Beat,BT-01,Valid Area',
            str_repeat('B', 160) . ',BT-02,Area',
            'Code Too Long,' . str_repeat('C', 60) . ',Area',
            'Area Too Long,BT-04,' . str_repeat('A', 160),
        ]);

        $res = $this->postJson('/api/v1/master/beats/bulk-upload', [
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $res->json('data.beats_created'));
        $this->assertEquals(1, $res->json('data.areas_created'));
        $this->assertEquals(3, $res->json('data.skipped'));
        $this->assertCount(3, $res->json('data.errors'));
    }

    public function test_bulk_upload_parties_json_and_csv_reject_overlong_fields_without_500_or_sql_leak(): void
    {
        $tenant = $this->makeTenant('PT');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        // JSON branch with one valid row and one overlong phone (previous all-or-nothing 500 bug)
        $resJson = $this->postJson('/api/v1/master/parties/bulk-upload', [
            'parties' => [
                ['name' => 'Good Store JSON', 'beat_name' => 'North Beat', 'area_name' => '', 'phone' => '9876543210'],
                ['name' => 'Bad Phone JSON', 'beat_name' => 'North Beat', 'phone' => '9876543210 / 9876543211'],
                ['name' => 'Bad Address JSON', 'beat_name' => 'North Beat', 'address' => str_repeat('X', 270)],
            ],
        ])->assertStatus(200);

        $this->assertEquals(1, $resJson->json('data.imported'));
        $this->assertEquals(2, $resJson->json('data.skipped'));
        $this->assertStringNotContainsString('SQLSTATE', implode(' ', $resJson->json('data.errors')));
        $this->assertTrue(Party::where('tenant_id', $tenant->id)->where('name', 'Good Store JSON')->exists());

        // CSV branch
        $csv = implode("\n", [
            'Shop Name,Beat Name,Area Name,Owner Name,Phone,Address',
            'Good Store CSV,South Beat,,Owner A,9000000001,Main Road',
            'Bad Phone CSV,South Beat,,Owner B,9876543210 / 9876543211,Main Road',
        ]);

        $resCsv = $this->postJson('/api/v1/master/parties/bulk-upload', [
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $resCsv->json('data.imported'));
        $this->assertEquals(1, $resCsv->json('data.skipped'));
        $this->assertStringNotContainsString('SQLSTATE', implode(' ', $resCsv->json('data.errors')));
    }

    public function test_bulk_upload_executives_rejects_overlong_fields_without_sql_leak(): void
    {
        $tenant = $this->makeTenant('EX');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        $csv = implode("\n", [
            'Full Name,Username,Phone',
            'Valid Executive,e2e_exec_' . Str::random(5) . ',9000000001',
            str_repeat('N', 130) . ',e2e_long_name_' . Str::random(4) . ',9000000002',
            'Long Phone Exec,e2e_long_ph_' . Str::random(4) . ',9876543210 / 9876543211',
        ]);

        $res = $this->postJson('/api/v1/master/executives/bulk-upload', [
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $res->json('data.imported'));
        $this->assertEquals(2, $res->json('data.skipped'));
        $this->assertStringNotContainsString('SQLSTATE', implode(' ', $res->json('data.errors')));
    }

    public function test_notification_mark_read_is_idempotent_on_composite_pk(): void
    {
        $tenant = $this->makeTenant('NT');
        $admin = $this->makeUser($tenant, 'admin');
        $notification = Notification::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'type' => 'booking_created',
            'title' => 'New Order',
            'body' => 'Order created',
            'target_role' => 'admin',
            'created_at' => now(),
        ]);

        Sanctum::actingAs($admin);

        // First mark-read creates the row
        $this->postJson("/api/v1/notifications/{$notification->id}/read")->assertStatus(200);
        // Second mark-read previously crashed with HTTP 500 "Unknown column 'id' in 'WHERE'"
        $this->postJson("/api/v1/notifications/{$notification->id}/read")->assertStatus(200);
        // Mark-all-read should also remain 200
        $this->postJson('/api/v1/notifications/read-all')->assertStatus(200);
    }

    public function test_super_admin_explicit_tenant_id_validated_on_categories_and_aliases(): void
    {
        $inactiveTenant = $this->makeTenant('INACT', 'inactive');
        $activeTenant = $this->makeTenant('ACTV', 'active');
        $superAdmin = $this->makeUser(null, 'super_admin');
        Sanctum::actingAs($superAdmin);

        // Inactive/invalid tenant must return empty/422 instead of leaking or 500
        $this->getJson("/api/v1/master/categories?tenant_id={$inactiveTenant->id}")
            ->assertStatus(200)
            ->assertJson(['data' => []]);

        $this->postJson('/api/v1/master/categories', [
            'tenant_id' => $inactiveTenant->id,
            'name' => 'Should Fail',
        ])->assertStatus(422);

        $this->getJson("/api/v1/master/products/lookup?tenant_id={$inactiveTenant->id}&q=test")
            ->assertStatus(200)
            ->assertJson(['data' => []]);

        // Valid active tenant works cleanly
        $this->postJson('/api/v1/master/categories', [
            'tenant_id' => $activeTenant->id,
            'name' => 'Detergent Powder',
            'code' => 'DET_' . Str::random(4),
        ])->assertStatus(201);
    }

    public function test_super_admin_can_bulk_upload_beats_and_parties_to_target_tenant(): void
    {
        $tenantA = $this->makeTenant('TMA');
        $tenantB = $this->makeTenant('TMB');
        $superAdmin = $this->makeUser(null, 'super_admin');
        Sanctum::actingAs($superAdmin);

        $this->postJson('/api/v1/master/beats/bulk-upload', [
            'tenant_id' => $tenantB->id,
            'csv_text' => "Beat Name,Beat Code,Area Name\nTarget Beat,TB-1,Target Area",
        ])->assertStatus(200);

        $this->postJson('/api/v1/master/parties/bulk-upload', [
            'tenant_id' => $tenantB->id,
            'csv_text' => "Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\nTarget Party,Target Beat,Target Area,Owner,9000000001,Addr",
        ])->assertStatus(200);

        $this->assertTrue(Beat::where('tenant_id', $tenantB->id)->where('name', 'Target Beat')->exists());
        $this->assertFalse(Beat::where('tenant_id', $tenantA->id)->where('name', 'Target Beat')->exists());
        $this->assertTrue(Party::where('tenant_id', $tenantB->id)->where('name', 'Target Party')->exists());
        $this->assertFalse(Party::where('tenant_id', $tenantA->id)->where('name', 'Target Party')->exists());
    }

    public function test_bulk_upload_parties_restores_soft_deleted_beat_and_area(): void
    {
        $tenant = $this->makeTenant('REST');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        $csv = implode("\n", [
            'Shop Name,Beat Name,Area Name,Owner Name,Phone,Address',
            'First Upload Store,MILITARY-HADANAGAR-CHITRA,Chitra,Owner 1,9924613363,"Chitra, Bhavnagar"',
        ]);

        // Initial upload creates beat + area + party
        $this->postJson('/api/v1/master/parties/bulk-upload', ['csv_text' => $csv])
            ->assertStatus(200)
            ->assertJsonPath('data.imported', 1);

        $beat = Beat::where('tenant_id', $tenant->id)->where('name', 'MILITARY-HADANAGAR-CHITRA')->firstOrFail();
        $area = \App\Models\Area::where('tenant_id', $tenant->id)->where('beat_id', $beat->id)->where('name', 'Chitra')->firstOrFail();
        $area->delete();
        $beat->delete();

        // Re-uploading the same CSV must restore soft-deleted Beat & Area instead of failing with duplicate conflict
        $reupload = $this->postJson('/api/v1/master/parties/bulk-upload', ['csv_text' => $csv])
            ->assertStatus(200);

        $this->assertEquals(1, $reupload->json('data.imported'));
        $this->assertEquals(0, $reupload->json('data.skipped'));
        $this->assertNotNull(Beat::where('tenant_id', $tenant->id)->where('name', 'MILITARY-HADANAGAR-CHITRA')->first());
        $this->assertNotNull(\App\Models\Area::where('tenant_id', $tenant->id)->where('beat_id', $beat->id)->where('name', 'Chitra')->first());
    }
}
