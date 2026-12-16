<?php

namespace Tests\Feature;

use App\Models\Notification;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Str;
use Tests\TestCase;

class DashboardAndReportsApiTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    protected function getManagerToken(): string
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'demo_manager',
            'password' => 'password',
            'device_uid' => 'mgr-dev-001',
        ]);

        return (string) $response->json('data.token');
    }

    protected function getExecutiveUser(): User
    {
        $tenantId = User::where('username', 'demo_manager')->value('tenant_id');
        return User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'role' => 'executive',
            'name' => 'Dash Test Exec',
            'username' => 'dash_exec_' . Str::random(5),
            'password' => \Illuminate\Support\Facades\Hash::make('Secret@123'),
            'is_active' => true,
        ]);
    }

    public function test_dashboard_summary_and_top_products(): void
    {
        $token = $this->getManagerToken();

        $summaryResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/dashboard/summary');

        $summaryResp->assertStatus(200)
            ->assertJsonStructure([
                'status',
                'data' => [
                    'summary_date',
                    'today_bookings',
                    'today_cancelled',
                    'today_qty',
                    'active_executives',
                    'pending_syncs',
                ],
            ]);

        $topResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/dashboard/top-products?period=week');

        $topResp->assertStatus(200)
            ->assertJsonStructure([
                'status',
                'data',
            ]);
    }

    public function test_executive_forbidden_from_dashboard(): void
    {
        $exec = $this->getExecutiveUser();

        $resp = $this->actingAs($exec)
            ->getJson('/api/v1/dashboard/summary');

        $resp->assertStatus(403);
    }

    public function test_dashboard_overview_returns_analytics_for_manager_and_executive(): void
    {
        $token = $this->getManagerToken();

        foreach (['day', 'week', 'month'] as $period) {
            $resp = $this->withHeader('Authorization', "Bearer {$token}")
                ->getJson("/api/v1/dashboard/overview?period={$period}");

            $resp->assertStatus(200)
                ->assertJsonPath('status', 'success')
                ->assertJsonPath('data.period', $period)
                ->assertJsonStructure([
                    'data' => [
                        'period',
                        'summary_date',
                        'summary' => [
                            'today_orders',
                            'today_units',
                            'today_cancelled',
                            'week_orders',
                            'week_units',
                            'month_orders',
                            'month_units',
                            'active_executives',
                            'pending_syncs',
                        ],
                        'chart',
                        'today_orders',
                        'top_products',
                        'top_retailers',
                    ],
                ]);
        }

        // Executive can access their own scoped overview
        $exec = $this->getExecutiveUser();
        $execResp = $this->actingAs($exec)->getJson('/api/v1/dashboard/overview?period=week');
        $execResp->assertStatus(200)
            ->assertJsonPath('status', 'success')
            ->assertJsonPath('data.summary.active_executives', 0);
    }

    public function test_reports_bookings_and_export_lifecycle(): void
    {
        $token = $this->getManagerToken();

        $bookingsResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/reports/bookings');

        $bookingsResp->assertStatus(200)
            ->assertJsonStructure([
                'status',
                'data',
                'meta' => ['current_page', 'last_page', 'total'],
            ]);

        // Request export
        $exportResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/reports/export', [
                'format' => 'csv',
            ]);

        $exportResp->assertStatus(200)
            ->assertJsonPath('status', 'success');

        $exportId = $exportResp->json('data.export_id');
        $this->assertNotEmpty($exportId);

        // Check export status
        $statusResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson("/api/v1/reports/export/{$exportId}");

        $statusResp->assertStatus(200);
        $this->assertEquals('completed', $statusResp->json('data.status'));
        $this->assertNotEmpty($statusResp->json('data.download_url'));

        // Download export
        $downloadResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->get("/api/v1/reports/export/{$exportId}/download");

        $downloadResp->assertStatus(200);
        $this->assertStringContainsString('text/csv', $downloadResp->headers->get('content-type'));
    }

    public function test_notifications_read_and_read_all(): void
    {
        $token = $this->getManagerToken();
        $user = User::withoutTenantScope()->where('username', 'demo_manager')->first();

        // Create a notification for manager
        $nId = (string) Str::uuid();
        Notification::withoutTenantScope()->create([
            'id' => $nId,
            'tenant_id' => $user->tenant_id,
            'type' => 'booking.created',
            'title' => 'Test Notification',
            'body' => 'A test order was placed',
            'audience' => 'manager',
            'created_at' => now(),
        ]);

        // List notifications
        $listResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/notifications');

        $listResp->assertStatus(200);
        $items = $listResp->json('data');
        $this->assertNotEmpty($items);

        // Mark single as read
        $readResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson("/api/v1/notifications/{$nId}/read");
        $readResp->assertStatus(200);

        // Mark all as read
        $readAllResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->postJson('/api/v1/notifications/read-all');
        $readAllResp->assertStatus(200);
    }

    public function test_financial_years_api(): void
    {
        $token = $this->getManagerToken();

        $fyResp = $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/v1/fy');

        $fyResp->assertStatus(200)
            ->assertJsonPath('status', 'success');

        $fys = $fyResp->json('data');
        $this->assertGreaterThanOrEqual(1, count($fys));
        $fyCodes = collect($fys)->pluck('fy_code')->all();
        $this->assertContains('2026-27', $fyCodes);
    }
}
