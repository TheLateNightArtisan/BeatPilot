<?php

namespace Tests\Feature;

use Tests\TestCase;

class HealthCheckTest extends TestCase
{
    public function test_health_check_returns_healthy_status(): void
    {
        $response = $this->getJson('/api/v1/health');

        $response->assertStatus(200)
            ->assertJsonPath('status', 'healthy')
            ->assertJsonStructure([
                'status',
                'services' => [
                    'master_database',
                    'fy_database',
                    'storage',
                ],
                'system' => [
                    'php_version',
                    'environment',
                    'server_time_utc',
                    'business_time_ist',
                ],
            ]);
    }
}
