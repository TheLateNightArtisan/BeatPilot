<?php

namespace Tests\Feature;

use App\Models\Area;
use App\Models\Beat;
use App\Models\Device;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class ForceLogoutAndQuarantineTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    protected function createFixture(): array
    {
        $tenant = Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'QL' . strtoupper(Str::random(5)),
            'name' => 'Quarantine Test Vendor',
            'status' => 'active',
            'data_epoch' => 1,
        ]);

        $admin = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'admin',
            'name' => 'Vendor Admin',
            'username' => 'q_adm_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $exec = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'executive',
            'name' => 'Field Exec',
            'username' => 'q_exec_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $beat = Beat::create([
            'tenant_id' => $tenant->id,
            'name' => 'Q Beat ' . Str::random(4),
            'is_active' => true,
        ]);
        $area = Area::create([
            'tenant_id' => $tenant->id,
            'beat_id' => $beat->id,
            'name' => 'Q Area ' . Str::random(4),
            'is_active' => true,
        ]);
        $party = Party::create([
            'tenant_id' => $tenant->id,
            'beat_id' => $beat->id,
            'area_id' => $area->id,
            'name' => 'Q Shop ' . Str::random(4),
            'is_active' => true,
        ]);
        $product = Product::create([
            'tenant_id' => $tenant->id,
            'name' => 'Q Rice ' . Str::random(4),
            'unit' => 'box',
            'pack_size' => 12,
            'secondary_unit' => 'Nos',
            'sort_order' => 1,
            'is_active' => true,
        ]);

        return compact('tenant', 'admin', 'exec', 'beat', 'area', 'party', 'product');
    }

    public function test_force_logout_revokes_executive_and_tenant_sessions(): void
    {
        $f = $this->createFixture();
        $execToken = $f['exec']->createToken('mobile-app')->plainTextToken;
        $adminToken = $f['admin']->createToken('mobile-app')->plainTextToken;

        $this->withHeader('Authorization', "Bearer {$execToken}")
            ->getJson('/api/v1/me')
            ->assertStatus(200)
            ->assertJsonPath('data.tenant.data_epoch', 1);

        // Force logout single executive
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', "Bearer {$adminToken}")
            ->postJson("/api/v1/master/executives/{$f['exec']->id}/force-logout")
            ->assertStatus(200);

        // Old token is rejected with 401
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', "Bearer {$execToken}")
            ->getJson('/api/v1/me')
            ->assertStatus(401);

        // Fresh token works, then force-logout-all revokes it while keeping admin caller active
        $execToken2 = $f['exec']->createToken('mobile-app')->plainTextToken;
        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', "Bearer {$adminToken}")
            ->postJson('/api/v1/master/force-logout-all')
            ->assertStatus(200);

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', "Bearer {$execToken2}")
            ->getJson('/api/v1/me')
            ->assertStatus(401);

        $this->app['auth']->forgetGuards();
        $this->withHeader('Authorization', "Bearer {$adminToken}")
            ->getJson('/api/v1/me')
            ->assertStatus(200);
    }

    public function test_option_b_quarantine_rescue_and_admin_approve_or_discard(): void
    {
        $f = $this->createFixture();
        $deviceUid = 'DEV-Q-' . Str::random(6);

        Device::create([
            'id' => (string) Str::uuid(),
            'user_id' => $f['exec']->id,
            'device_uid' => $deviceUid,
            'platform' => 'android',
        ]);

        // Pre-deactivation offline order timestamp (10 minutes ago)
        $preTime = Carbon::now('UTC')->subMinutes(10)->toIso8601String();
        // Post-deactivation forged timestamp (10 minutes in future)
        $postTime = Carbon::now('UTC')->addMinutes(10)->toIso8601String();

        // Deactivate executive (sets deactivated_at & revokes tokens)
        $f['exec']->update(['is_active' => false]);
        $f['exec']->refresh();

        $preBookingId = (string) Str::uuid();
        $discardBookingId = (string) Str::uuid();
        $postBookingId = (string) Str::uuid();

        $rescueRes = $this->postJson('/api/v1/sync/quarantine-rescue', [
            'user_id' => $f['exec']->id,
            'device_uid' => $deviceUid,
            'ops' => [
                [
                    'op_id' => (string) Str::uuid(),
                    'type' => 'booking.create',
                    'booking_id' => $preBookingId,
                    'device_created_at' => $preTime,
                    'payload' => [
                        'party_id' => $f['party']->id,
                        'items' => [[
                            'product_id' => $f['product']->id,
                            'quantity' => 3,
                            'loose_quantity' => 2,
                        ]],
                    ],
                ],
                [
                    'op_id' => (string) Str::uuid(),
                    'type' => 'booking.create',
                    'booking_id' => $discardBookingId,
                    'device_created_at' => $preTime,
                    'payload' => [
                        'party_id' => $f['party']->id,
                        'items' => [[
                            'product_id' => $f['product']->id,
                            'quantity' => 1,
                        ]],
                    ],
                ],
                [
                    'op_id' => (string) Str::uuid(),
                    'type' => 'booking.create',
                    'booking_id' => $postBookingId,
                    'device_created_at' => $postTime,
                    'payload' => [
                        'party_id' => $f['party']->id,
                        'items' => [[
                            'product_id' => $f['product']->id,
                            'quantity' => 5,
                        ]],
                    ],
                ],
            ],
        ]);

        $rescueRes->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied')
            ->assertJsonPath('data.results.1.status', 'applied')
            ->assertJsonPath('data.results.2.status', 'rejected')
            ->assertJsonPath('data.results.2.error_code', 'CREATED_AFTER_DEACTIVATION');

        // Quarantined orders are NOT visible in normal active /bookings, ONLY in /bookings/quarantined
        $adminToken = $f['admin']->createToken('mobile-app')->plainTextToken;
        $activeIds = collect($this->withHeader('Authorization', "Bearer {$adminToken}")
            ->getJson('/api/v1/bookings?tenant_id=' . $f['tenant']->id)
            ->assertStatus(200)
            ->json('data.items'))->pluck('id')->all();
        $this->assertNotContains($preBookingId, $activeIds);

        $quarantineIds = collect($this->withHeader('Authorization', "Bearer {$adminToken}")
            ->getJson('/api/v1/bookings/quarantined')
            ->assertStatus(200)
            ->json('data.items'))->pluck('id')->all();
        $this->assertContains($preBookingId, $quarantineIds);
        $this->assertContains($discardBookingId, $quarantineIds);

        // Admin received quarantine notification
        $notifTypes = collect($this->withHeader('Authorization', "Bearer {$adminToken}")
            ->getJson('/api/v1/notifications')
            ->assertStatus(200)
            ->json('data'))->pluck('type')->all();
        $this->assertContains('booking.quarantined', $notifTypes);

        // Admin approves preBookingId -> becomes active and appears in /bookings
        $this->withHeader('Authorization', "Bearer {$adminToken}")
            ->postJson("/api/v1/bookings/{$preBookingId}/approve-quarantine")
            ->assertStatus(200)
            ->assertJsonPath('data.status', 'active');

        $activeAfter = collect($this->withHeader('Authorization', "Bearer {$adminToken}")
            ->getJson('/api/v1/bookings?tenant_id=' . $f['tenant']->id)
            ->assertStatus(200)
            ->json('data.items'))->pluck('id')->all();
        $this->assertContains($preBookingId, $activeAfter);

        // Admin discards discardBookingId -> becomes cancelled
        $this->withHeader('Authorization', "Bearer {$adminToken}")
            ->postJson("/api/v1/bookings/{$discardBookingId}/discard-quarantine")
            ->assertStatus(200)
            ->assertJsonPath('data.status', 'cancelled');
    }

    public function test_whole_vendor_removal_blocks_admin_exec_and_quarantine_rescue(): void
    {
        $f = $this->createFixture();
        $deviceUid = 'DEV-GONE-' . Str::random(5);
        Device::create([
            'id' => (string) Str::uuid(),
            'user_id' => $f['exec']->id,
            'device_uid' => $deviceUid,
            'platform' => 'android',
        ]);

        // Soft-delete whole tenant (vendor + admin removed)
        $f['tenant']->delete();

        // Quarantine rescue MUST be refused with 403 TENANT_INACTIVE
        $this->postJson('/api/v1/sync/quarantine-rescue', [
            'user_id' => $f['exec']->id,
            'device_uid' => $deviceUid,
            'ops' => [[
                'op_id' => (string) Str::uuid(),
                'type' => 'booking.create',
                'booking_id' => (string) Str::uuid(),
                'device_created_at' => Carbon::now('UTC')->subMinutes(5)->toIso8601String(),
                'payload' => [
                    'party_id' => $f['party']->id,
                    'items' => [['product_id' => $f['product']->id, 'quantity' => 1]],
                ],
            ]],
        ])->assertStatus(403)
          ->assertJsonPath('error.code', 'TENANT_INACTIVE');
    }
}
