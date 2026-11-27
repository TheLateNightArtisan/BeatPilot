<?php

namespace Tests\Feature;

use App\Models\Party;
use App\Models\Product;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Str;
use Tests\TestCase;

class OfflineSyncEdgeCasesTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    public function test_of_12_deactivated_party_accepted_with_flag(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $user->createToken('test')->plainTextToken;

        $beat = \App\Models\Beat::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $area = \App\Models\Area::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();

        // Create an inactive party (deactivated while executive was offline)
        $inactiveParty = Party::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $user->tenant_id,
            'beat_id' => $beat->id,
            'area_id' => $area->id,
            'name' => 'Inactive Shop ' . Str::random(5),
            'is_active' => false,
        ]);

        $prod = Product::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $bookingId = (string) Str::uuid();

        $response = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'payload' => [
                            'party_id' => $inactiveParty->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 4]],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('applied', $response->json('data.results.0.status'));
        $flags = $response->json('data.results.0.flags');
        $this->assertContains('party_inactive', $flags);
    }

    public function test_of_16_deactivated_user_rejected_with_user_inactive(): void
    {
        $existingUser = User::withoutTenantScope()->where('username', 'exec1')->first();
        $tenantId = $existingUser->tenant_id;
        $party = Party::withoutTenantScope()->where('tenant_id', $tenantId)->first();
        $prod = Product::withoutTenantScope()->where('tenant_id', $tenantId)->first();

        // Create an executive and deactivate them
        $deactivatedExec = User::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'name' => 'Deactivated Executive',
            'username' => 'deact_exec_' . Str::random(5),
            'password' => bcrypt('Admin@123'),
            'role' => 'executive',
            'is_active' => false,
        ]);

        $token = $deactivatedExec->createToken('test')->plainTextToken;

        $response = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-02',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => (string) Str::uuid(),
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 2]],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('rejected', $response->json('data.results.0.status'));
        $this->assertEquals('USER_INACTIVE', $response->json('data.results.0.error_code'));
    }

    public function test_of_17_device_clock_far_in_future_replaced_with_server_date(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $user->createToken('test')->plainTextToken;

        $party = Party::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $prod = Product::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();

        $futureDate = Carbon::now('UTC')->addDays(10)->toISOString();
        $expectedServerDate = Carbon::now('Asia/Kolkata')->toDateString();

        $response = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-03',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => (string) Str::uuid(),
                        'device_created_at' => $futureDate, // 10 days in future!
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 3]],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('applied', $response->json('data.results.0.status'));
        $this->assertEquals($expectedServerDate, $response->json('data.results.0.booking_date'));
    }

    public function test_of_09_edit_after_cancelled_rejected(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $user->createToken('test')->plainTextToken;

        $party = Party::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $prod = Product::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();

        $bookingId = (string) Str::uuid();

        // 1. Create booking
        $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-04',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 1]],
                        ],
                    ],
                ],
            ]);

        // 2. Cancel booking
        $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-04',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.cancel',
                        'booking_id' => $bookingId,
                        'payload' => ['reason' => 'Customer cancelled order'],
                    ],
                ],
            ]);

        // 3. Try editing the cancelled booking
        $editResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-EDGE-04',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'base_version' => 1,
                        'payload' => [
                            'items' => [['product_id' => $prod->id, 'quantity' => 5]],
                        ],
                    ],
                ],
            ]);

        $editResp->assertStatus(200);
        $this->assertEquals('rejected', $editResp->json('data.results.0.status'));
        $this->assertEquals('BOOKING_CANCELLED', $editResp->json('data.results.0.error_code'));
    }
}
