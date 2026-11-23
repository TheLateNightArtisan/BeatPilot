<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class DailySummariesAndNotificationsTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    public function test_booking_create_edit_cancel_updates_summaries_and_notifications(): void
    {
        $user = User::withoutTenantScope()->where('username', 'exec1')->firstOrFail();
        $token = $user->createToken('test-device')->plainTextToken;

        $party = Party::withoutTenantScope()->where('tenant_id', $user->tenant_id)->firstOrFail();
        $product = Product::withoutTenantScope()->create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $user->tenant_id,
            'name' => 'Summary Test Product ' . Str::random(8),
            'unit' => 'pcs',
            'is_active' => true,
        ]);

        $bookingId = (string) Str::uuid();
        $opId = (string) Str::uuid();
        $today = now('Asia/Kolkata')->toDateString();

        $initialB = DB::connection('master')->table('summary_beat_daily')
            ->where('tenant_id', $user->tenant_id)
            ->where('summary_date', $today)
            ->where('beat_id', $party->beat_id)
            ->first();
        $initialBookings = $initialB ? (int) $initialB->bookings : 0;
        $initialQty = $initialB ? (int) $initialB->qty : 0;
        $initialCancelled = $initialB ? (int) $initialB->cancelled : 0;

        // 1. Create booking with quantity 10
        $response = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-SUM-TEST-01',
                'app_version' => '1.0.0',
                'schema_version' => 1,
                'ops' => [
                    [
                        'op_id' => $opId,
                        'type' => 'booking.create',
                        'booking_id' => $bookingId,
                        'device_created_at' => now('UTC')->toISOString(),
                        'payload' => [
                            'party_id' => $party->id,
                            'remarks' => 'Summary test order',
                            'items' => [
                                [
                                    'item_id' => (string) Str::uuid(),
                                    'product_id' => $product->id,
                                    'quantity' => 10,
                                ],
                            ],
                        ],
                    ],
                ],
            ]);

        $response->assertStatus(200);
        $this->assertEquals('applied', $response->json('data.results.0.status'));

        // Check summaries
        $pSummary = DB::connection('master')->table('summary_product_daily')
            ->where('tenant_id', $user->tenant_id)
            ->where('summary_date', $today)
            ->where('product_id', $product->id)
            ->first();
        $this->assertNotNull($pSummary);
        $this->assertEquals(1, $pSummary->bookings);
        $this->assertEquals(10, $pSummary->qty);

        $bSummary = DB::connection('master')->table('summary_beat_daily')
            ->where('tenant_id', $user->tenant_id)
            ->where('summary_date', $today)
            ->where('beat_id', $party->beat_id)
            ->first();
        $this->assertNotNull($bSummary);
        $this->assertEquals($initialBookings + 1, $bSummary->bookings);
        $this->assertEquals($initialQty + 10, $bSummary->qty);
        $this->assertEquals($initialCancelled, $bSummary->cancelled);

        // Check notification created
        $notification = DB::connection('master')->table('notifications')
            ->where('tenant_id', $user->tenant_id)
            ->where('booking_id', $bookingId)
            ->where('type', 'booking.created')
            ->first();
        $this->assertNotNull($notification);
        $this->assertEquals('manager', $notification->audience);

        // 2. Edit booking to quantity 15
        $editOpId = (string) Str::uuid();
        $editResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-SUM-TEST-01',
                'app_version' => '1.0.0',
                'schema_version' => 1,
                'ops' => [
                    [
                        'op_id' => $editOpId,
                        'type' => 'booking.edit',
                        'booking_id' => $bookingId,
                        'base_version' => 1,
                        'payload' => [
                            'remarks' => 'Updated qty',
                            'items' => [
                                [
                                    'item_id' => (string) Str::uuid(),
                                    'product_id' => $product->id,
                                    'quantity' => 15,
                                ],
                            ],
                        ],
                    ],
                ],
            ]);

        $editResp->assertStatus(200);
        $this->assertEquals('applied', $editResp->json('data.results.0.status'));

        $pSummaryAfterEdit = DB::connection('master')->table('summary_product_daily')
            ->where('tenant_id', $user->tenant_id)
            ->where('summary_date', $today)
            ->where('product_id', $product->id)
            ->first();
        $this->assertEquals(15, $pSummaryAfterEdit->qty);

        // 3. Cancel booking
        $cancelOpId = (string) Str::uuid();
        $cancelResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/sync/push', [
                'device_uid' => 'DEV-SUM-TEST-01',
                'app_version' => '1.0.0',
                'schema_version' => 1,
                'ops' => [
                    [
                        'op_id' => $cancelOpId,
                        'type' => 'booking.cancel',
                        'booking_id' => $bookingId,
                        'payload' => [
                            'reason' => 'Store out of stock for now',
                        ],
                    ],
                ],
            ]);

        $cancelResp->assertStatus(200);
        $this->assertEquals('applied', $cancelResp->json('data.results.0.status'));

        $bSummaryAfterCancel = DB::connection('master')->table('summary_beat_daily')
            ->where('tenant_id', $user->tenant_id)
            ->where('summary_date', $today)
            ->where('beat_id', $party->beat_id)
            ->first();
        $this->assertEquals($initialCancelled + 1, $bSummaryAfterCancel->cancelled);
        $this->assertEquals($initialQty, $bSummaryAfterCancel->qty);

        $cancelNotification = DB::connection('master')->table('notifications')
            ->where('tenant_id', $user->tenant_id)
            ->where('booking_id', $bookingId)
            ->where('type', 'booking.cancelled')
            ->first();
        $this->assertNotNull($cancelNotification);
    }
}
