<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Str;
use Tests\TestCase;

class TenantIsolationComprehensiveTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    protected function setupSecondTenant(): array
    {
        $tenantB = Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'VND_TEST_B_' . Str::random(4),
            'name' => 'Vendor Beta Distribution',
            'status' => 'active',
        ]);

        $managerB = User::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantB->id,
            'name' => 'Manager B',
            'username' => 'mgr_b_' . Str::random(5),
            'password' => bcrypt('Admin@123'),
            'role' => 'manager',
            'is_active' => true,
        ]);

        $beatB = Beat::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantB->id,
            'name' => 'Beta Beat 1',
        ]);

        $areaB = \App\Models\Area::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantB->id,
            'beat_id' => $beatB->id,
            'name' => 'Beta Area 1',
        ]);

        $partyB = Party::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantB->id,
            'beat_id' => $beatB->id,
            'area_id' => $areaB->id,
            'name' => 'Beta Party 1',
        ]);

        $productB = Product::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantB->id,
            'name' => 'Beta Product 1',
            'unit' => 'box',
        ]);

        return [
            'tenant' => $tenantB,
            'manager' => $managerB,
            'party' => $partyB,
            'product' => $productB,
        ];
    }

    public function test_ti_01_and_02_manager_cannot_view_another_vendor_booking(): void
    {
        $bData = $this->setupSecondTenant();
        $mgrBToken = $bData['manager']->createToken('test')->plainTextToken;

        $userA = User::withoutTenantScope()->where('username', 'manager1')->first();
        $tokenA = $userA->createToken('test')->plainTextToken;

        // Create a booking under Vendor B
        $bookingIdB = (string) Str::uuid();
        $pushB = $this->withHeader('Authorization', "Bearer {$mgrBToken}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-B-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingIdB,
                        'payload' => [
                            'party_id' => $bData['party']->id,
                            'items' => [
                                ['product_id' => $bData['product']->id, 'quantity' => 5],
                            ],
                        ],
                    ],
                ],
            ]);
        $pushB->assertStatus(200);

        // TI-01: Manager A lists bookings -> bookingIdB must NOT be present
        $this->app['auth']->forgetGuards();
        $listA = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->getJson('/api/v1/bookings');
        $listA->assertStatus(200);
        $idsA = collect($listA->json('data.items'))->pluck('id')->all();
        $this->assertNotContains($bookingIdB, $idsA);

        // TI-02: Manager A requests Vendor B booking by ID -> 404
        $this->app['auth']->forgetGuards();
        $showA = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->getJson("/api/v1/bookings/{$bookingIdB}");
        $showA->assertStatus(404);
    }

    public function test_ti_04_executive_cross_tenant_party_rejected_with_tenant_mismatch(): void
    {
        $bData = $this->setupSecondTenant();
        $execA = User::withoutTenantScope()->where('username', 'exec1')->first();
        $tokenA = $execA->createToken('test')->plainTextToken;

        $prodA = Product::withoutTenantScope()->where('tenant_id', $execA->tenant_id)->first();

        // Push booking with party from Tenant B
        $response = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-A-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => (string) Str::uuid(),
                        'payload' => [
                            'party_id' => $bData['party']->id, // Party belongs to Vendor B
                            'items' => [
                                ['product_id' => $prodA->id, 'quantity' => 2],
                            ],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('rejected', $response->json('data.results.0.status'));
        $this->assertEquals('TENANT_MISMATCH', $response->json('data.results.0.error_code'));
    }

    public function test_ti_05_payload_tenant_id_spoof_ignored(): void
    {
        $bData = $this->setupSecondTenant();
        $execA = User::withoutTenantScope()->where('username', 'exec1')->first();
        $tokenA = $execA->createToken('test')->plainTextToken;

        $partyA = Party::withoutTenantScope()->where('tenant_id', $execA->tenant_id)->first();
        $prodA = Product::withoutTenantScope()->where('tenant_id', $execA->tenant_id)->first();

        $bookingId = (string) Str::uuid();

        // Executive A attempts to send tenant_id of Vendor B
        $response = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-A-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'payload' => [
                            'tenant_id' => $bData['tenant']->id, // Spoofed tenant ID
                            'party_id' => $partyA->id,
                            'items' => [
                                ['product_id' => $prodA->id, 'quantity' => 3],
                            ],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('applied', $response->json('data.results.0.status'));

        // Verify booking in database has Executive A's tenant ID, NOT Vendor B's
        $booking = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->getJson("/api/v1/bookings/{$bookingId}");
        $booking->assertStatus(200);
    }

    public function test_ti_06_sync_master_pull_never_returns_other_tenant_records(): void
    {
        $bData = $this->setupSecondTenant();
        $execA = User::withoutTenantScope()->where('username', 'exec1')->first();
        $tokenA = $execA->createToken('test')->plainTextToken;

        $response = $this->withHeader('Authorization', "Bearer {$tokenA}")
            ->getJson('/api/v1/sync/master');

        $response->assertStatus(200);
        $parties = collect($response->json('data.parties'));
        $products = collect($response->json('data.products'));

        $this->assertFalse($parties->contains('id', $bData['party']->id));
        $this->assertFalse($products->contains('id', $bData['product']->id));
    }

    public function test_ti_11_web_login_refuses_manager_and_executive(): void
    {
        $manager = User::withoutTenantScope()->where('username', 'manager1')->first();
        $this->actingAs($manager);
        $respMgr = $this->get('/admin');
        $this->assertTrue(in_array($respMgr->status(), [403, 302], true));

        $exec = User::withoutTenantScope()->where('username', 'exec1')->first();
        $this->actingAs($exec);
        $respExec = $this->get('/admin');
        $this->assertTrue(in_array($respExec->status(), [403, 302], true));
    }

    public function test_ti_12_executive_cannot_call_manager_endpoints(): void
    {
        $exec = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $exec->createToken('test')->plainTextToken;

        // Executive cannot view dashboard summary
        $dashResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/dashboard/summary');
        $dashResp->assertStatus(403);

        // Executive can view and export only their own reports (never 403, strictly self-scoped)
        $repResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/reports/bookings');
        $repResp->assertStatus(200);

        $expResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/reports/export', ['format' => 'pdf', 'period' => 'daily']);
        $expResp->assertStatus(200);
    }
}
