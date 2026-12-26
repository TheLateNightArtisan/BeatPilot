<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Tenant;
use App\Models\User;
use App\Services\BookingRegisterExportService;
use App\Support\BinaryUuid;
use Database\Seeders\NirmaTemplateCatalogSeeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use PhpOffice\PhpSpreadsheet\IOFactory;
use Tests\TestCase;

class EnhancedBulkUploadAndTemplateReportTest extends TestCase
{
    private function makeTenant(string $prefix): Tenant
    {
        return Tenant::create([
            'code' => strtoupper($prefix . '_' . Str::random(6)),
            'name' => "Tenant {$prefix}",
            'status' => 'active',
        ]);
    }

    private function makeUser(Tenant $tenant, string $role = 'admin'): User
    {
        return User::create([
            'tenant_id' => $tenant->id,
            'role' => $role,
            'name' => ucfirst($role),
            'username' => 'eb_' . Str::random(8),
            'password' => Hash::make('StrongPass@123'),
            'is_active' => true,
        ]);
    }

    public function test_sample_xlsx_templates_downloadable_for_all_bulk_sections(): void
    {
        $tenant = $this->makeTenant('TPL');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        foreach (['beats', 'products', 'parties', 'executives'] as $section) {
            $res = $this->get("/api/v1/master/{$section}/sample-xlsx");
            $res->assertStatus(200);
            $this->assertStringContainsString(
                'spreadsheetml.sheet',
                (string) $res->headers->get('Content-Type')
            );
        }
    }

    public function test_bulk_upload_products_validates_category_sku_alias_and_generates_error_report(): void
    {
        $tenantA = $this->makeTenant('BUPA');
        $tenantB = $this->makeTenant('BUPB');
        $adminA = $this->makeUser($tenantA, 'admin');
        $adminB = $this->makeUser($tenantB, 'admin');

        Category::create([
            'tenant_id' => $tenantA->id,
            'name' => 'Detergent Powder',
            'code' => 'DET_POW',
            'is_active' => true,
        ]);

        Sanctum::actingAs($adminA);

        $csv = implode("\n", [
            'Product Name,SKU,Category,Report Group,Variant Label,Alias Code,Unit,Pack Size,Secondary Unit,Display Order',
            'Valid Yellow Powder 2kg,YP-2K-01,Detergent Powder,Yellow Powder,2 kg,Yellow Powder - 2 K,Bag,10,Pkt,1',
            'Bad Category Product,BAD-CAT-1,Unknown Category,Bad,1 kg,BAD-AL-1,Bag,10,Pkt,2',
            'Duplicate SKU Product,YP-2K-01,Detergent Powder,Yellow Powder,2 kg,ALT-2K,Bag,10,Pkt,3',
            'Invalid Pack Size Item,BAD-PK-1,Detergent Powder,Yellow Powder,1 kg,BAD-PK-AL,Bag,0,Pkt,4',
        ]);

        $res = $this->postJson('/api/v1/master/products/bulk-upload', [
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $res->json('data.imported'));
        $this->assertEquals(3, $res->json('data.skipped'));
        $errorReportId = $res->json('data.error_report_id');
        $this->assertNotEmpty($errorReportId);

        // Product + Alias created atomically for the valid row
        $product = Product::where('tenant_id', $tenantA->id)->where('sku', 'YP-2K-01')->first();
        $this->assertNotNull($product);
        $this->assertTrue(ProductAlias::where('tenant_id', $tenantA->id)->where('product_id', $product->id)->where('alias_code', 'Yellow Powder - 2 K')->exists());

        // Download error report succeeds for Vendor A
        $dl = $this->get("/api/v1/master/bulk-upload/errors/{$errorReportId}")->assertStatus(200);
        $this->assertStringContainsString('Unknown Category', $dl->getContent());

        // Vendor B MUST NOT access Vendor A's error report
        Sanctum::actingAs($adminB);
        $this->get("/api/v1/master/bulk-upload/errors/{$errorReportId}")->assertStatus(403);
    }

    public function test_nirma_order_sheet_excel_and_pdf_exports_match_template_structure(): void
    {
        $tenant = $this->makeTenant('NIRMA');
        (new NirmaTemplateCatalogSeeder())->seedForTenant($tenant->id);

        $service = app(BookingRegisterExportService::class);
        $today = now('Asia/Kolkata')->toDateString();
        $dataset = $service->buildDataset([
            'tenant_id' => $tenant->id,
            'period' => 'daily',
            'from_date' => $today,
            'to_date' => $today,
            'include_zero_items' => true,
        ]);

        // Verify 22 catalog SKUs across 6 categories
        $this->assertCount(22, $dataset['columns']);
        $spans = $service->buildCategorySpans($dataset['columns']);
        $this->assertCount(6, $spans);
        $this->assertEquals(
            ['Detergent Powder', 'Soda', 'Detergent Cake', 'Bathing Soap', 'Salt', 'Liquid'],
            array_column($spans, 'name')
        );

        // Inject one mock day order to verify Excel live formulas & PDF output
        $firstProdId = $dataset['columns'][0]['id'];
        $dataset['days'] = [[
            'date' => $today,
            'rows' => [[
                'booking_id' => (string) Str::uuid(),
                'booking_no' => 1,
                'area_name' => 'Market Area',
                'beat_name' => 'North Beat',
                'party_name' => 'Shree Ganesh Traders',
                'collection_amount' => 12500.0,
                'items' => [$firstProdId => ['main' => 5, 'loose' => 0]],
                'row_total_qty' => 5,
                'row_total_loose' => 0,
            ]],
            'total_amount' => 12500.0,
            'total_qty' => 5,
            'totals' => [$firstProdId => ['main' => 5, 'loose' => 0]],
        ]];
        $dataset['total_orders'] = 1;
        $dataset['grand_amount'] = 12500.0;
        $dataset['grand_qty'] = 5;

        // Render Excel & inspect sheets, headers, and formulas
        $xlsxPath = sys_get_temp_dir() . '/nirma_test_' . Str::random(6) . '.xlsx';
        $service->renderXlsx($dataset, $xlsxPath);
        $this->assertFileExists($xlsxPath);

        $spreadsheet = IOFactory::load($xlsxPath);
        $this->assertEquals(['Order Sheet', 'Product Reference & Summary'], $spreadsheet->getSheetNames());

        $orderSheet = $spreadsheet->getSheet(0);
        $this->assertStringContainsString('WHOLESALE ORDER SHEET', (string) $orderSheet->getCell('A1')->getValue());
        $this->assertEquals('Party / Shop Name', $orderSheet->getCell('A4')->getValue());
        $this->assertEquals('DETERGENT POWDER', $orderSheet->getCell('C4')->getValue());
        $this->assertEquals('=SUM(B7:B7)', $orderSheet->getCell('B8')->getValue());

        $summarySheet = $spreadsheet->getSheet(1);
        $this->assertEquals("='Order Sheet'!C8", $summarySheet->getCell('F4')->getValue());
        $this->assertStringContainsString('COUNTIF', (string) $summarySheet->getCell('C31')->getValue());
        $this->assertStringContainsString('SUMIF', (string) $summarySheet->getCell('D31')->getValue());
        @unlink($xlsxPath);

        // Render PDF & verify valid PDF bytes
        $pdfPath = sys_get_temp_dir() . '/nirma_test_' . Str::random(6) . '.pdf';
        $service->renderPdf($dataset, $pdfPath);
        $this->assertFileExists($pdfPath);
        $pdfHeader = file_get_contents($pdfPath, false, null, 0, 5);
        $this->assertEquals('%PDF-', $pdfHeader);
        @unlink($pdfPath);
    }

    public function test_vendor_admin_cannot_read_other_tenant_counts_or_bookings(): void
    {
        $tenantA = $this->makeTenant('SECA');
        $tenantB = $this->makeTenant('SECB');
        $adminA = $this->makeUser($tenantA, 'admin');

        // Seed 1 product in Tenant B only
        Product::create([
            'tenant_id' => $tenantB->id,
            'name' => 'Secret Vendor B Product ' . Str::random(4),
            'is_active' => true,
        ]);

        Sanctum::actingAs($adminA);
        $counts = $this->getJson('/api/v1/master/counts')->assertStatus(200);
        $this->assertEquals(0, $counts->json('data.products'));

        // Tenant A admin passing ?tenant_id=<Tenant B> must still be scoped to Tenant A
        $dash = $this->getJson("/api/v1/dashboard/summary?tenant_id={$tenantB->id}")->assertStatus(200);
        $this->assertEquals(0, $dash->json('data.today_bookings'));
    }

    public function test_bulk_upload_products_rejects_overlong_secondary_unit_without_500(): void
    {
        $tenant = $this->makeTenant('LEN');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        // JSON array branch
        $resJson = $this->postJson('/api/v1/master/products/bulk-upload', [
            'products' => [[
                'name' => 'Test Long Secondary Unit',
                'unit' => 'box',
                'pack_size' => 1,
                'secondary_unit' => 'Nirma Active Detergent Powder 500g',
            ]],
        ])->assertStatus(200);

        $this->assertEquals(0, $resJson->json('data.imported'));
        $this->assertEquals(1, $resJson->json('data.skipped'));
        $this->assertNotEmpty($resJson->json('data.errors'));

        // CSV branch
        $csv = implode("\n", [
            'Product Name,Unit,Pack Size,Secondary Unit,Display Order',
            'Valid Product,box,1,Nos,1',
            'Bad Unit Length,box,1,Nirma Active Detergent Powder 500g,2',
        ]);
        $resCsv = $this->postJson('/api/v1/master/products/bulk-upload', [
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $resCsv->json('data.imported'));
        $this->assertEquals(1, $resCsv->json('data.skipped'));
    }

    public function test_super_admin_can_bulk_upload_products_to_explicit_tenant(): void
    {
        $tenantA = $this->makeTenant('SUPA');
        $tenantB = $this->makeTenant('SUPB');
        $superAdmin = User::create([
            'tenant_id' => null,
            'role' => 'super_admin',
            'name' => 'Super Admin',
            'username' => 'sa_' . Str::random(8),
            'password' => Hash::make('StrongPass@123'),
            'is_active' => true,
        ]);

        Category::create([
            'tenant_id' => $tenantB->id,
            'name' => 'Detergent Powder',
            'code' => 'DET_POW',
            'is_active' => true,
        ]);

        Sanctum::actingAs($superAdmin);

        $csv = implode("\n", [
            'SKU_Code,Category,Brand,Product_Name,Variant,Pack_Size,Pack_Type',
            'NRM-DP-500G,Detergent Powder,Nirma,Nirma Active Powder 500g,Active,500g,Pouch',
        ]);

        $res = $this->postJson('/api/v1/master/products/bulk-upload', [
            'tenant_id' => $tenantB->id,
            'csv_text' => $csv,
        ])->assertStatus(200);

        $this->assertEquals(1, $res->json('data.imported'));
        $this->assertTrue(Product::where('tenant_id', $tenantB->id)->where('sku', 'NRM-DP-500G')->exists());
        $this->assertFalse(Product::where('tenant_id', $tenantA->id)->where('sku', 'NRM-DP-500G')->exists());
    }
}
