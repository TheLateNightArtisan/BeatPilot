<?php

namespace Tests\Feature;

use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class BookingSubmitAndVisibilityTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    public function test_booking_submit_and_cancelled_booking_is_hidden_from_lists_and_overview(): void
    {
        $tenantId = User::where('username', 'manager1')->value('tenant_id');
        $exec = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'role' => 'executive',
            'name' => 'Submit Test Exec',
            'username' => 'sub_exec_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $beat = Beat::create([
            'tenant_id' => $tenantId,
            'name' => 'Submit Beat ' . Str::random(4),
            'is_active' => true,
        ]);
        $area = Area::create([
            'tenant_id' => $tenantId,
            'beat_id' => $beat->id,
            'name' => 'Submit Area ' . Str::random(4),
            'is_active' => true,
        ]);
        $party = Party::create([
            'tenant_id' => $tenantId,
            'beat_id' => $beat->id,
            'area_id' => $area->id,
            'name' => 'Submit Mart ' . Str::random(4),
            'is_active' => true,
        ]);
        $product = Product::create([
            'tenant_id' => $tenantId,
            'name' => 'Submit Rice ' . Str::random(4),
            'unit' => 'box',
            'pack_size' => 12,
            'secondary_unit' => 'Nos',
            'sort_order' => 1,
            'is_active' => true,
        ]);

        $bookingId = (string) Str::uuid();
        $opId = (string) Str::uuid();

        $createRes = $this->actingAs($exec)->postJson('/api/v1/sync/push', [
            'ops' => [[
                'op_id' => $opId,
                'type' => 'booking.create',
                'booking_id' => $bookingId,
                'payload' => [
                    'party_id' => $party->id,
                    'remarks' => 'Deliver today',
                    'items' => [[
                        'product_id' => $product->id,
                        'quantity' => 2,
                        'loose_quantity' => 5,
                    ]],
                ],
            ]],
        ]);

        $createRes->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied');

        // Active booking is visible in bookings list and dashboard overview today_orders
        $listBefore = $this->actingAs($exec)->getJson('/api/v1/bookings');
        $listBefore->assertStatus(200);
        $idsBefore = collect($listBefore->json('data.items'))->pluck('id')->all();
        $this->assertContains($bookingId, $idsBefore);

        $overviewBefore = $this->actingAs($exec)->getJson('/api/v1/dashboard/overview?period=day');
        $overviewBefore->assertStatus(200);
        $todayIdsBefore = collect($overviewBefore->json('data.today_orders'))->pluck('id')->all();
        $this->assertContains($bookingId, $todayIdsBefore);

        // Cancel the booking
        $cancelRes = $this->actingAs($exec)->postJson('/api/v1/sync/push', [
            'ops' => [[
                'op_id' => (string) Str::uuid(),
                'type' => 'booking.cancel',
                'booking_id' => $bookingId,
                'base_version' => 1,
                'payload' => [
                    'reason' => 'Retailer cancelled',
                ],
            ]],
        ]);

        $cancelRes->assertStatus(200)
            ->assertJsonPath('data.results.0.status', 'applied');

        // Cancelled booking must NOT appear in /bookings or dashboard overview today_orders
        $listAfter = $this->actingAs($exec)->getJson('/api/v1/bookings');
        $listAfter->assertStatus(200);
        $idsAfter = collect($listAfter->json('data.items'))->pluck('id')->all();
        $this->assertNotContains($bookingId, $idsAfter);

        $overviewAfter = $this->actingAs($exec)->getJson('/api/v1/dashboard/overview?period=day');
        $overviewAfter->assertStatus(200);
        $todayIdsAfter = collect($overviewAfter->json('data.today_orders'))->pluck('id')->all();
        $this->assertNotContains($bookingId, $todayIdsAfter);

        // Manager/Admin views & reports also exclude the cancelled booking
        $mgr = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'role' => 'admin',
            'name' => 'Visibility Admin',
            'username' => 'vis_adm_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $adminBookings = $this->actingAs($mgr)->getJson('/api/v1/bookings');
        $adminBookings->assertStatus(200);
        $this->assertNotContains($bookingId, collect($adminBookings->json('data.items'))->pluck('id')->all());

        $today = now('Asia/Kolkata')->toDateString();
        $reports = $this->actingAs($mgr)->getJson("/api/v1/reports/bookings?from_date={$today}&to_date={$today}");
        $reports->assertStatus(200);
        $this->assertNotContains($bookingId, collect($reports->json('data'))->pluck('id')->all());

        // Tenant admin receives both booking.created and booking.cancelled notifications
        $notifRes = $this->actingAs($mgr)->getJson('/api/v1/notifications');
        $notifRes->assertStatus(200);
        $notifs = collect($notifRes->json('data'))->where('booking_id', $bookingId);
        $types = $notifs->pluck('type')->all();
        $this->assertContains('booking.created', $types);
        $this->assertContains('booking.cancelled', $types);
        $this->assertGreaterThanOrEqual(2, (int) $notifRes->json('meta.unread_count'));
    }
}
