<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class AreaOptionalAndCollectionAmountTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    protected function createFixture(): array
    {
        $tenant = Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'AO' . strtoupper(Str::random(5)),
            'name' => 'Area Optional Vendor',
            'status' => 'active',
            'data_epoch' => 1,
        ]);

        $admin = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'admin',
            'name' => 'Vendor Admin',
            'username' => 'ao_adm_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $exec = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'executive',
            'name' => 'Field Exec',
            'username' => 'ao_exec_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $beat = Beat::create([
            'tenant_id' => $tenant->id,
            'name' => 'North Market Beat',
            'is_active' => true,
        ]);

        $product = Product::create([
            'tenant_id' => $tenant->id,
            'name' => 'Nirma Yellow Powder 2kg',
            'short_name' => 'Yellow Pow 2kg',
            'unit' => 'Bag',
            'pack_size' => 12,
            'secondary_unit' => 'Nos',
            'is_active' => true,
        ]);

        return compact('tenant', 'admin', 'exec', 'beat', 'product');
    }

    public function test_party_requires_beat_but_allows_optional_area(): void
    {
        $fx = $this->createFixture();
        $this->actingAs($fx['admin'], 'sanctum');

        // Missing beat_id must fail validation
        $this->postJson('/api/v1/master/parties', [
            'name' => 'No Beat Shop',
        ])->assertStatus(422);

        // Valid beat_id without area_id succeeds cleanly
        $res = $this->postJson('/api/v1/master/parties', [
            'beat_id' => $fx['beat']->id,
            'name' => 'Ganesh Provision',
        ]);
        $res->assertStatus(201);
        $partyId = $res->json('data.id');

        $party = Party::find($partyId);
        $this->assertNotNull($party);
        $this->assertSame($fx['beat']->id, $party->beat_id);
        $this->assertNull($party->area_id);
    }

    public function test_booking_create_and_edit_persist_collection_amount_and_null_area(): void
    {
        $fx = $this->createFixture();

        $party = Party::create([
            'tenant_id' => $fx['tenant']->id,
            'beat_id' => $fx['beat']->id,
            'area_id' => null,
            'name' => 'Patel Mart',
            'is_active' => true,
        ]);

        $this->actingAs($fx['exec'], 'sanctum');

        $bookingId = (string) Str::uuid();
        $opId = (string) Str::uuid();
        $today = Carbon::now('Asia/Kolkata')->toDateString();

        // Negative collection amount rejected cleanly
        $badRes = $this->postJson('/api/v1/sync/push', [
            'device_uid' => 'DEV-TEST-01',
            'ops' => [[
                'op_id' => $opId,
                'type' => 'booking.create',
                'booking_id' => $bookingId,
                'booking_date' => $today,
                'payload' => [
                    'party_id' => $party->id,
                    'collection_amount' => -50,
                    'items' => [[
                        'product_id' => $fx['product']->id,
                        'quantity' => 1,
                        'loose_quantity' => 0,
                    ]],
                ],
            ]],
        ]);
        $badRes->assertStatus(200);
        $this->assertSame('rejected', $badRes->json('data.results.0.status'));

        // Valid area-less order with 1450.50 INR collection
        $okOpId = (string) Str::uuid();
        $res = $this->postJson('/api/v1/sync/push', [
            'device_uid' => 'DEV-TEST-01',
            'ops' => [[
                'op_id' => $okOpId,
                'type' => 'booking.create',
                'booking_id' => $bookingId,
                'booking_date' => $today,
                'payload' => [
                    'party_id' => $party->id,
                    'collection_amount' => 1450.50,
                    'items' => [[
                        'product_id' => $fx['product']->id,
                        'quantity' => 1,
                        'loose_quantity' => 3,
                    ]],
                ],
            ]],
        ]);
        $res->assertStatus(200);
        $this->assertSame('applied', $res->json('data.results.0.status'));
        $this->assertEquals(1450.5, $res->json('data.results.0.collection_amount'));

        $row = DB::connection('fy')->table('bookings')
            ->where('id', BinaryUuid::uuidToBinary($bookingId))
            ->first();
        $this->assertNotNull($row);
        $this->assertNull($row->area_id);
        $this->assertNull($row->area_name);
        $this->assertSame('North Market Beat', $row->beat_name);
        $this->assertEquals(1450.50, (float) $row->collection_amount);

        // Edit collection amount
        $editOpId = (string) Str::uuid();
        $editRes = $this->postJson('/api/v1/sync/push', [
            'device_uid' => 'DEV-TEST-01',
            'ops' => [[
                'op_id' => $editOpId,
                'type' => 'booking.edit',
                'booking_id' => $bookingId,
                'base_version' => 1,
                'payload' => [
                    'collection_amount' => 2000.00,
                    'items' => [[
                        'product_id' => $fx['product']->id,
                        'product_name' => $fx['product']->name,
                        'unit' => $fx['product']->unit,
                        'quantity' => 1,
                        'loose_quantity' => 3,
                        'pack_size' => 12,
                        'secondary_unit' => 'Nos',
                    ]],
                ],
            ]],
        ]);
        $editRes->assertStatus(200);
        $this->assertSame('applied', $editRes->json('data.results.0.status'));

        $detail = $this->getJson("/api/v1/bookings/{$bookingId}?booking_date={$today}");
        $detail->assertStatus(200);
        $this->assertEquals(2000.0, $detail->json('data.booking.collection_amount'));
        $this->assertNull($detail->json('data.booking.area_id'));

        $this->app['auth']->forgetGuards();
        $this->actingAs($fx['admin'], 'sanctum');
        $report = $this->getJson("/api/v1/reports/bookings?from_date={$today}&to_date={$today}");
        $report->assertStatus(200);
        $this->assertEquals(2000.0, $report->json('data.0.collection_amount'));
    }
}
