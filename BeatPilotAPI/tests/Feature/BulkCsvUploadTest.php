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

class BulkCsvUploadTest extends TestCase
{
    use DatabaseTransactions;

    protected function makeManager(): User
    {
        $tenantId = User::where('username', 'demo_manager')->value('tenant_id');
        return User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'role' => 'manager',
            'name' => 'Bulk Manager',
            'username' => 'bulk_mgr_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);
    }

    public function test_bulk_upload_beats_areas_and_sanitizes_formula_injection(): void
    {
        $mgr = $this->makeManager();
        $beatName = 'CSV Beat ' . Str::random(4);

        $csv = "Beat Name,Beat Code,Area Name\n"
             . "={$beatName},BT-99,Area Alpha\n"
             . "{$beatName},BT-99,Area Beta\n";

        $res = $this->actingAs($mgr)->postJson('/api/v1/master/beats/bulk-upload', [
            'csv_text' => $csv,
        ]);

        $res->assertStatus(200)
            ->assertJsonPath('data.beats_created', 1)
            ->assertJsonPath('data.areas_created', 2);

        $beat = Beat::where('tenant_id', $mgr->tenant_id)->where('name', $beatName)->first();
        $this->assertNotNull($beat);
        $this->assertEquals(2, Area::where('beat_id', $beat->id)->count());
    }

    public function test_bulk_upload_products_and_parties_csv(): void
    {
        $mgr = $this->makeManager();

        $prodCsv = "Product Name,Unit,Pack Size,Secondary Unit,Display Order\n"
                 . "CSV Oil 1L,box,12,Pouch,10\n"
                 . "=CSV Soap Bar,carton,24,Nos,11\n";

        $prodRes = $this->actingAs($mgr)->postJson('/api/v1/master/products/bulk-upload', [
            'csv_text' => $prodCsv,
        ]);
        $prodRes->assertStatus(200)
            ->assertJsonPath('data.imported', 2);

        $this->assertDatabaseHas('products', [
            'tenant_id' => $mgr->tenant_id,
            'name' => 'CSV Soap Bar',
        ], 'master');

        $partyCsv = "Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\n"
                  . "CSV Shop 1,CSV Route A,CSV Market,Owner A,0000000001,Lane 1\n";

        $partyRes = $this->actingAs($mgr)->postJson('/api/v1/master/parties/bulk-upload', [
            'csv_text' => $partyCsv,
        ]);
        $partyRes->assertStatus(200)
            ->assertJsonPath('data.imported', 1);

        $this->assertTrue(
            Party::where('tenant_id', $mgr->tenant_id)->where('name', 'CSV Shop 1')->exists()
        );
    }

    public function test_bulk_upload_executives_csv_and_executive_forbidden(): void
    {
        $mgr = $this->makeManager();
        $u1 = 'csv_exec_' . Str::random(5);

        $execCsv = "Full Name,Username,Phone\n"
                 . "CSV Exec One,{$u1},0000000005\n"
                 . "Bad Row,invalid user name!,0000000006\n";

        $res = $this->actingAs($mgr)->postJson('/api/v1/master/executives/bulk-upload', [
            'csv_text' => $execCsv,
        ]);

        $res->assertStatus(200)
            ->assertJsonPath('data.imported', 1)
            ->assertJsonPath('data.skipped', 1);

        $created = User::withoutTenantScope()->where('username', $u1)->first();
        $this->assertNotNull($created);
        $this->assertEquals('executive', $created->role);
        $this->assertNull($created->password);

        // Executive cannot call bulk-upload
        $this->actingAs($created)->postJson('/api/v1/master/beats/bulk-upload', [
            'csv_text' => "Beat Name\nUnauthorized Beat\n",
        ])->assertStatus(403);
    }

    public function test_bulk_upload_500_parties_with_optional_area(): void
    {
        $mgr = $this->makeManager();

        $rows = [];
        for ($i = 1; $i <= 500; $i++) {
            $rows[] = [
                'name' => "Bulk Store {$i}",
                'beat_name' => 'Beat ' . (($i % 5) + 1),
                'area_name' => ($i % 2 === 0) ? 'Zone ' . (($i % 10) + 1) : '',
                'owner_name' => "Owner {$i}",
                'phone' => sprintf('00000%05d', $i),
                'address' => "Shop {$i}, Sample Road",
            ];
        }

        $res = $this->actingAs($mgr)->postJson('/api/v1/master/parties/bulk-upload', [
            'parties' => $rows,
        ]);

        $res->assertStatus(200)
            ->assertJsonPath('data.imported', 500);

        $this->assertTrue(
            Party::where('tenant_id', $mgr->tenant_id)
                ->where('name', 'Bulk Store 1')
                ->whereNull('area_id')
                ->exists()
        );
        $this->assertTrue(
            Party::where('tenant_id', $mgr->tenant_id)
                ->where('name', 'Bulk Store 500')
                ->whereNotNull('area_id')
                ->exists()
        );
    }
}
