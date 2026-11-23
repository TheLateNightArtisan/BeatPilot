<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use App\Services\FinancialYearService;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Str;
use Tests\TestCase;

class TenantIsolationAndProductLockTest extends TestCase
{
    use DatabaseTransactions;
    public function test_tenant_scope_isolates_records_between_vendors(): void
    {
        // Create Vendor 2
        $vendor2 = Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'VND02',
            'name' => 'Second Vendor Ltd',
            'status' => 'active',
        ]);

        $beat2 = Beat::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $vendor2->id,
            'name' => 'Vendor 2 Exclusive Beat',
            'is_active' => true,
        ]);

        // Login as manager1 (from Vendor 1)
        $manager1 = User::where('username', 'manager1')->first();
        Auth::login($manager1);

        // Fetch beats as manager1 - should NOT see vendor2's beat
        $visibleBeats = Beat::pluck('id')->toArray();
        $this->assertNotContains($beat2->id, $visibleBeats);

        // Fetch with explicit bypass should contain it
        $allBeats = Beat::withoutTenantScope()->pluck('id')->toArray();
        $this->assertContains($beat2->id, $allBeats);

        Auth::logout();
    }

    public function test_product_lock_flag(): void
    {
        $product = Product::first();
        $this->assertNotNull($product);

        // Initially not locked
        $this->assertFalse($product->isLocked());

        // Simulate booking applied
        $product->has_bookings = true;
        $product->save();

        $this->assertTrue($product->fresh()->isLocked());
    }

    public function test_financial_year_service_routes_dates_to_correct_database(): void
    {
        $fyService = app(FinancialYearService::class);

        // Route for 2026-06-15 -> should route to fy_2026_27
        $fy = $fyService->resolveForDate('2026-06-15');
        $this->assertEquals('2026-27', $fy->fy_code);
        $this->assertEquals('beatbook_fy_2026_27', $fy->db_name);
        $this->assertTrue($fyService->isWritable($fy));

        // Connection should be pointing to beatbook_fy_2026_27
        $this->assertEquals('beatbook_fy_2026_27', config('database.connections.fy.database'));
    }
}
