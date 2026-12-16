<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Tests\TestCase;

class FilamentWebAdminTest extends TestCase
{
    use DatabaseTransactions;

    public function test_admin_login_page_loads_successfully(): void
    {
        $response = $this->get('/admin/login');
        $response->assertStatus(200);
    }

    public function test_manager_and_executive_cannot_access_admin_panel(): void
    {
        $manager = User::where('username', 'demo_manager')->first();
        $this->assertNotNull($manager);

        // Manager should fail canAccessPanel
        $this->actingAs($manager);
        $response = $this->get('/admin');
        $this->assertTrue(in_array($response->status(), [403, 302], true));

        $executive = User::where('username', 'demo_exec')->first();
        $this->assertNotNull($executive);

        $this->actingAs($executive);
        $response = $this->get('/admin');
        $this->assertTrue(in_array($response->status(), [403, 302], true));
    }

    public function test_admin_can_access_dashboard_and_resources(): void
    {
        $admin = User::where('username', 'demo_admin')->first();
        $this->assertNotNull($admin);

        $this->actingAs($admin);

        // Dashboard
        $response = $this->get('/admin');
        $response->assertStatus(200);

        // Products resource
        $productsResponse = $this->get('/admin/products');
        $productsResponse->assertStatus(200);

        // Tenants resource
        $tenantsResponse = $this->get('/admin/tenants');
        $tenantsResponse->assertStatus(200);

        // FY Databases resource
        $fyResponse = $this->get('/admin/fy-databases');
        $fyResponse->assertStatus(200);
    }
}
