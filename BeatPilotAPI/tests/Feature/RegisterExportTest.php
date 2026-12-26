<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use App\Services\BookingRegisterExportService;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use PhpOffice\PhpSpreadsheet\IOFactory;
use Tests\TestCase;

class RegisterExportTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    protected function createCatalogAndUsers(): array
    {
        $tenant = Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'RG' . strtoupper(Str::random(5)),
            'name' => 'Nirma Dist Test',
            'status' => 'active',
            'data_epoch' => 1,
        ]);

        $admin = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'admin',
            'name' => 'Head Admin',
            'username' => 'rg_adm_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $execA = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'executive',
            'name' => 'Exec A',
            'username' => 'rg_exa_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $execB = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'executive',
            'name' => 'Exec B',
            'username' => 'rg_exb_' . Str::random(5),
            'password' => Hash::make('Secret@123'),
            'is_active' => true,
        ]);

        $beat = Beat::create([
            'tenant_id' => $tenant->id,
            'name' => 'Station Beat',
            'is_active' => true,
        ]);

        $party1 = Party::create([
            'tenant_id' => $tenant->id,
            'beat_id' => $beat->id,
            'area_id' => null,
            'name' => 'Ganesh Provision',
            'is_active' => true,
        ]);

        $party2 = Party::create([
            'tenant_id' => $tenant->id,
            'beat_id' => $beat->id,
            'area_id' => null,
            'name' => 'Patel Mart',
            'is_active' => true,
        ]);

        $prodYellow = Product::create([
            'tenant_id' => $tenant->id,
            'name' => 'Nirma Yellow Powder 2kg',
            'unit' => 'Bag',
            'pack_size' => 12,
            'secondary_unit' => 'Nos',
            'sort_order' => 1,
            'is_active' => true,
        ]);

        $prodSalt = Product::create([
            'tenant_id' => $tenant->id,
            'name' => 'Nirma Salt 1kg',
            'unit' => 'Bag',
            'pack_size' => 25,
            'secondary_unit' => 'Nos',
            'sort_order' => 2,
            'is_active' => true,
        ]);

        return compact('tenant', 'admin', 'execA', 'execB', 'beat', 'party1', 'party2', 'prodYellow', 'prodSalt');
    }

    protected function submitOrder(User $actor, string $partyId, string $date, float $amount, array $items): void
    {
        $this->actingAs($actor, 'sanctum');
        $this->postJson('/api/v1/sync/push', [
            'device_uid' => 'DEV-RG-01',
            'ops' => [[
                'op_id' => (string) Str::uuid(),
                'type' => 'booking.create',
                'booking_id' => (string) Str::uuid(),
                'booking_date' => $date,
                'payload' => [
                    'party_id' => $partyId,
                    'collection_amount' => $amount,
                    'items' => $items,
                ],
            ]],
        ])->assertStatus(200);
        $this->app['auth']->forgetGuards();
    }

    public function test_daily_and_weekly_a4_pdf_and_xlsx_register_exports_with_main_loose_and_exec_scoping(): void
    {
        $fx = $this->createCatalogAndUsers();
        $today = Carbon::now('Asia/Kolkata')->toDateString();
        $yesterday = Carbon::now('Asia/Kolkata')->subDay()->toDateString();

        // Exec A orders for Ganesh Provision: 0+3L Yellow Powder, 1 Bag Salt, ₹1450
        $this->submitOrder($fx['execA'], $fx['party1']->id, $today, 1450.00, [
            ['product_id' => $fx['prodYellow']->id, 'quantity' => 0, 'loose_quantity' => 3],
            ['product_id' => $fx['prodSalt']->id, 'quantity' => 1, 'loose_quantity' => 0],
        ]);

        // Exec B orders for Patel Mart: 1 Bag Yellow Powder, 0+12L Salt, ₹980 (yesterday)
        $this->submitOrder($fx['execB'], $fx['party2']->id, $yesterday, 980.00, [
            ['product_id' => $fx['prodYellow']->id, 'quantity' => 1, 'loose_quantity' => 0],
            ['product_id' => $fx['prodSalt']->id, 'quantity' => 0, 'loose_quantity' => 12],
        ]);

        // Verify dataset helper math: Grand Amount = 2430, Yellow = 1.3, Salt = 1.12
        $service = app(BookingRegisterExportService::class);
        $dataset = $service->buildDataset([
            'tenant_id' => $fx['tenant']->id,
            'period' => 'weekly',
            'from_date' => $yesterday,
            'to_date' => $today,
            'include_zero_items' => true,
        ]);

        $this->assertFalse($dataset['has_area']); // No area set -> AREA column hidden cleanly
        $this->assertCount(2, $dataset['days']);
        $this->assertEquals(2430.00, $dataset['grand_amount']);
        $this->assertSame('1.3', $service->formatMainLoose(
            $dataset['grand_totals'][$fx['prodYellow']->id]['main'],
            $dataset['grand_totals'][$fx['prodYellow']->id]['loose']
        ));
        $this->assertSame('1.12', $service->formatMainLoose(
            $dataset['grand_totals'][$fx['prodSalt']->id]['main'],
            $dataset['grand_totals'][$fx['prodSalt']->id]['loose']
        ));

        // Admin downloads Weekly A4 Landscape PDF
        $this->actingAs($fx['admin'], 'sanctum');
        $pdfExport = $this->postJson('/api/v1/reports/export', [
            'format' => 'pdf',
            'period' => 'weekly',
            'from_date' => $yesterday,
            'to_date' => $today,
            'page_mode' => 'auto_pack',
        ]);
        $pdfExport->assertStatus(200)
            ->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.format', 'pdf');

        $pdfId = $pdfExport->json('data.export_id');
        $pdfDl = $this->get("/api/v1/reports/export/{$pdfId}/download");
        $pdfDl->assertStatus(200);
        $this->assertStringContainsString('application/pdf', $pdfDl->headers->get('content-type'));
        $pdfBytes = file_get_contents($pdfDl->baseResponse->getFile()->getPathname());
        $this->assertStringStartsWith('%PDF-', $pdfBytes);

        // Admin downloads Weekly Excel (.xlsx) Matrix
        $xlsxExport = $this->postJson('/api/v1/reports/export', [
            'format' => 'xlsx',
            'period' => 'weekly',
            'from_date' => $yesterday,
            'to_date' => $today,
        ]);
        $xlsxExport->assertStatus(200)->assertJsonPath('data.status', 'completed');
        $xlsxId = $xlsxExport->json('data.export_id');
        $xlsxDl = $this->get("/api/v1/reports/export/{$xlsxId}/download");
        $xlsxDl->assertStatus(200);
        $xlsxFile = $xlsxDl->baseResponse->getFile()->getPathname();
        $spreadsheet = IOFactory::load($xlsxFile);
        $sheet = $spreadsheet->getActiveSheet();
        $this->assertSame('Order Sheet', $sheet->getTitle());
        $this->assertSame(['Order Sheet', 'Product Reference & Summary'], $spreadsheet->getSheetNames());

        $this->app['auth']->forgetGuards();

        // Exec A exports attempting to spoof executive_id = Exec B -> strictly scoped to Exec A only!
        $this->actingAs($fx['execA'], 'sanctum');
        $execRep = $this->getJson("/api/v1/reports/bookings?from_date={$yesterday}&to_date={$today}&executive_id={$fx['execB']->id}");
        $execRep->assertStatus(200);
        $this->assertCount(1, $execRep->json('data'));
        $this->assertSame('Ganesh Provision', $execRep->json('data.0.party_name'));

        $execExport = $this->postJson('/api/v1/reports/export', [
            'format' => 'pdf',
            'period' => 'weekly',
            'from_date' => $yesterday,
            'to_date' => $today,
            'executive_id' => $fx['execB']->id,
        ]);
        $execExport->assertStatus(200)->assertJsonPath('data.status', 'completed');

        // Exec A cannot download Admin's multi-exec export
        $this->get("/api/v1/reports/export/{$pdfId}/download")->assertStatus(403);
    }
}
