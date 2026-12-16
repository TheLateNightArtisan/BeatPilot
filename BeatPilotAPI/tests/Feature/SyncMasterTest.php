<?php

namespace Tests\Feature;

use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Str;
use Tests\TestCase;

class SyncMasterTest extends TestCase
{
    use DatabaseTransactions;
    public function test_executive_pulls_master_data(): void
    {
        $exec = User::where('username', 'demo_exec')->first();
        $this->assertNotNull($exec);

        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'username' => 'demo_exec',
            'password' => 'password',
        ]);
        $token = $loginResponse->json('data.token');

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/v1/sync/master');

        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => [
                    'beats' => ['items', 'cursor'],
                    'areas' => ['items', 'cursor'],
                    'parties' => ['items', 'cursor'],
                    'products' => ['items', 'cursor'],
                    'users' => ['items'],
                    'has_more',
                ],
                'meta' => ['server_time'],
            ]);

        // Executives should not receive the users list
        $this->assertEmpty($response->json('data.users.items'));

        // Should receive products
        $this->assertNotEmpty($response->json('data.products.items'));
        // Should receive beats
        $this->assertNotEmpty($response->json('data.beats.items'));
    }

    public function test_manager_pulls_master_data_including_executives(): void
    {
        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'username' => 'demo_manager',
            'password' => 'password',
        ]);
        $token = $loginResponse->json('data.token');

        $response = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/v1/sync/master');

        $response->assertStatus(200);

        // Manager should see the executive (demo_exec)
        $users = $response->json('data.users.items');
        $this->assertNotEmpty($users);
        $execUsernames = array_column($users, 'username');
        $this->assertContains('demo_exec', $execUsernames);
    }
}
