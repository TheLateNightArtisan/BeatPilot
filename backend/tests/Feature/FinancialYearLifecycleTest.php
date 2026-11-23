<?php

namespace Tests\Feature;

use App\Models\FyDatabase;
use App\Models\Party;
use App\Models\Product;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class FinancialYearLifecycleTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    public function test_booking_routes_dynamically_to_correct_fy_database(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $user->createToken('test')->plainTextToken;

        $party = Party::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $prod = Product::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();

        // 1. Booking for FY 2026-27 (Date: 2026-07-15)
        $bookingId26 = (string) Str::uuid();
        $resp26 = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-FY-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId26,
                        'booking_date' => '2026-07-15',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 10]],
                        ],
                    ],
                ],
            ]);

        $resp26->assertStatus(200);
        $this->assertEquals('applied', $resp26->json('data.results.0.status'));
        $this->assertStringStartsWith('BB-2627-', $resp26->json('data.results.0.booking_no'));

        // 2. Set FY 2027-28 to open so we can test routing to it
        FyDatabase::where('fy_code', '2027-28')->update(['status' => 'open']);

        $bookingId27 = (string) Str::uuid();
        $resp27 = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-FY-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingId27,
                        'booking_date' => '2027-05-20',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 5]],
                        ],
                    ],
                ],
            ]);

        $resp27->assertStatus(200);
        $this->assertEquals('applied', $resp27->json('data.results.0.status'));
        $this->assertStringStartsWith('BB-2728-', $resp27->json('data.results.0.booking_no'));
    }

    public function test_grace_period_accepts_and_closed_fy_rejects_booking(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->first();
        $token = $user->createToken('test')->plainTextToken;

        $party = Party::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();
        $prod = Product::withoutTenantScope()->where('tenant_id', $user->tenant_id)->first();

        // Set FY 2026-27 to grace status with writable_until in future
        FyDatabase::where('fy_code', '2026-27')->update([
            'status' => 'grace',
            'writable_until' => Carbon::now('UTC')->addDays(7),
        ]);

        $bookingGraceId = (string) Str::uuid();
        $respGrace = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-FY-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingGraceId,
                        'booking_date' => '2027-03-31', // Last day of FY 2026-27
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 1]],
                        ],
                    ],
                ],
            ]);

        $respGrace->assertStatus(200);
        $this->assertEquals('applied', $respGrace->json('data.results.0.status'));

        // Now set FY 2026-27 to readonly
        FyDatabase::where('fy_code', '2026-27')->update([
            'status' => 'readonly',
        ]);

        $bookingClosedId = (string) Str::uuid();
        $respClosed = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-FY-01',
                'ops' => [
                    [
                        'op_id' => (string) Str::uuid(),
                        'type' => 'booking.create',
                        'booking_id' => $bookingClosedId,
                        'booking_date' => '2026-10-10',
                        'payload' => [
                            'party_id' => $party->id,
                            'items' => [['product_id' => $prod->id, 'quantity' => 2]],
                        ],
                    ],
                ],
            ]);

        $respClosed->assertStatus(200);
        $this->assertEquals('rejected', $respClosed->json('data.results.0.status'));
        $this->assertEquals('FY_CLOSED', $respClosed->json('data.results.0.error_code'));
    }
}
