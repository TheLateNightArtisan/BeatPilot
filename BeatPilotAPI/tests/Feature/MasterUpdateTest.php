<?php

namespace Tests\Feature;

use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class MasterUpdateTest extends TestCase
{
    use DatabaseTransactions;

    protected function makeManager(?string $tenantId = null): User
    {
        $tenantId ??= User::where('username', 'manager1')->value('tenant_id');
        return User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'role' => 'manager',
            'name' => 'Update Manager',
            'username' => 'upd_mgr_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);
    }

    public function test_manager_can_update_beat_and_area(): void
    {
        $mgr = $this->makeManager();

        $beat1 = Beat::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Beat One ' . Str::random(4),
            'code' => 'B1',
            'is_active' => true,
        ]);
        $beat2 = Beat::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Beat Two ' . Str::random(4),
            'code' => 'B2',
            'is_active' => true,
        ]);
        $area = Area::create([
            'tenant_id' => $mgr->tenant_id,
            'beat_id' => $beat1->id,
            'name' => 'Old Area ' . Str::random(4),
            'is_active' => true,
        ]);

        $newBeatName = 'Updated Beat ' . Str::random(4);
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/beats/{$beat1->id}", [
                'name' => $newBeatName,
                'code' => 'B1-NEW',
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', $newBeatName)
            ->assertJsonPath('data.code', 'B1-NEW');

        $newAreaName = 'Moved Area ' . Str::random(4);
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/areas/{$area->id}", [
                'beat_id' => $beat2->id,
                'name' => $newAreaName,
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', $newAreaName)
            ->assertJsonPath('data.beat_id', $beat2->id);
    }

    public function test_manager_can_update_product_and_locked_name_is_protected(): void
    {
        $mgr = $this->makeManager();

        $unlocked = Product::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Unlocked Item ' . Str::random(4),
            'unit' => 'box',
            'pack_size' => 1,
            'secondary_unit' => 'Nos',
            'sort_order' => 1,
            'has_bookings' => false,
            'is_active' => true,
        ]);

        $renamed = 'Renamed Item ' . Str::random(4);
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/products/{$unlocked->id}", [
                'name' => $renamed,
                'unit' => 'case',
                'pack_size' => 12,
                'secondary_unit' => 'Pcs',
                'sort_order' => 5,
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', $renamed)
            ->assertJsonPath('data.unit', 'case')
            ->assertJsonPath('data.pack_size', 12)
            ->assertJsonPath('data.sort_order', 5);

        $locked = Product::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Locked Item ' . Str::random(4),
            'unit' => 'box',
            'pack_size' => 1,
            'secondary_unit' => 'Nos',
            'sort_order' => 2,
            'has_bookings' => true,
            'is_active' => true,
        ]);

        // Attempted rename must fail with 422
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/products/{$locked->id}", [
                'name' => 'Hacked Rename',
                'unit' => 'bag',
                'sort_order' => 9,
            ])
            ->assertStatus(422);

        // Non-name update keeps existing name and succeeds
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/products/{$locked->id}", [
                'name' => $locked->name,
                'unit' => 'tin',
                'sort_order' => 9,
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.unit', 'tin')
            ->assertJsonPath('data.sort_order', 9);
    }

    public function test_manager_can_update_party_and_executive(): void
    {
        $mgr = $this->makeManager();
        $beat = Beat::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Party Beat ' . Str::random(4),
            'is_active' => true,
        ]);
        $area = Area::create([
            'tenant_id' => $mgr->tenant_id,
            'beat_id' => $beat->id,
            'name' => 'Party Area ' . Str::random(4),
            'is_active' => true,
        ]);
        $party = Party::create([
            'tenant_id' => $mgr->tenant_id,
            'beat_id' => $beat->id,
            'area_id' => $area->id,
            'name' => 'Old Mart',
            'owner_name' => 'Old Owner',
            'phone' => '9999900001',
            'address' => 'Old Lane',
            'is_active' => true,
        ]);

        $this->actingAs($mgr)
            ->putJson("/api/v1/master/parties/{$party->id}", [
                'beat_id' => $beat->id,
                'area_id' => $area->id,
                'name' => 'New Super Mart',
                'owner_name' => 'New Owner',
                'phone' => '9999900002',
                'address' => 'Main Market Road',
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', 'New Super Mart')
            ->assertJsonPath('data.owner_name', 'New Owner')
            ->assertJsonPath('data.phone', '9999900002');

        $exec = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $mgr->tenant_id,
            'role' => 'executive',
            'name' => 'Old Exec',
            'username' => 'old_exec_' . Str::random(4),
            'phone' => '8888800001',
            'is_active' => true,
        ]);

        $newUsername = 'new_exec_' . Str::random(4);
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/executives/{$exec->id}", [
                'name' => 'Updated Exec',
                'username' => $newUsername,
                'phone' => '8888800002',
                'is_active' => false,
            ])
            ->assertStatus(200)
            ->assertJsonPath('data.name', 'Updated Exec')
            ->assertJsonPath('data.username', $newUsername)
            ->assertJsonPath('data.is_active', false);
    }

    public function test_cross_tenant_and_executive_role_updates_are_blocked(): void
    {
        $mgr = $this->makeManager();

        $otherTenant = Tenant::create([
            'id' => (string) Str::uuid(),
            'name' => 'Other Vendor ' . Str::random(4),
            'code' => 'OTH' . strtoupper(Str::random(4)),
            'status' => 'active',
        ]);
        $otherBeat = Beat::create([
            'tenant_id' => $otherTenant->id,
            'name' => 'Other Beat ' . Str::random(4),
            'is_active' => true,
        ]);

        // Manager cannot update another tenant's beat
        $this->actingAs($mgr)
            ->putJson("/api/v1/master/beats/{$otherBeat->id}", [
                'name' => 'Tampered Beat',
            ])
            ->assertStatus(404);

        // Executive role cannot update master items
        $exec = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $mgr->tenant_id,
            'role' => 'executive',
            'name' => 'Field Exec',
            'username' => 'field_exec_' . Str::random(4),
            'is_active' => true,
        ]);
        $ownBeat = Beat::create([
            'tenant_id' => $mgr->tenant_id,
            'name' => 'Own Beat ' . Str::random(4),
            'is_active' => true,
        ]);

        $this->actingAs($exec)
            ->putJson("/api/v1/master/beats/{$ownBeat->id}", [
                'name' => 'Exec Tamper',
            ])
            ->assertStatus(403);
    }
}
