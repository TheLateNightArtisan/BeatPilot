<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class AuthApiTest extends TestCase
{
    use DatabaseTransactions;
    public function test_login_fails_with_invalid_credentials(): void
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'nonexistent',
            'password' => 'wrongpass',
        ]);

        $response->assertStatus(401)
            ->assertJsonPath('error.code', 'AUTH_INVALID');
    }

    public function test_login_succeeds_for_seeded_manager(): void
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'manager1',
            'password' => 'Admin@123',
            'device_uid' => 'test-device-uuid-1',
            'platform' => 'android',
            'app_version' => '1.0.0',
        ]);

        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => [
                    'token',
                    'user' => ['id', 'name', 'username', 'role'],
                    'role',
                    'tenant' => ['id', 'code', 'name'],
                    'min_app_version',
                    'fy_current' => ['fy_code', 'db_key', 'status'],
                ],
                'meta' => ['server_time'],
            ]);
    }

    public function test_authenticated_me_and_refresh_and_logout_flow(): void
    {
        // Login first
        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'username' => 'exec1',
            'password' => 'Admin@123',
            'device_uid' => 'test-device-uuid-2',
        ]);

        $loginResponse->assertStatus(200);
        $token = $loginResponse->json('data.token');

        // Test GET /me
        $meResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/v1/me');

        $meResponse->assertStatus(200)
            ->assertJsonPath('data.user.username', 'exec1')
            ->assertJsonPath('data.user.role', 'executive');

        // Test POST /auth/refresh
        $refreshResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->postJson('/api/v1/auth/refresh');

        $refreshResponse->assertStatus(200)
            ->assertJsonStructure(['data' => ['token']]);

        $newToken = $refreshResponse->json('data.token');

        // Test POST /auth/logout with new token
        $logoutResponse = $this->withHeader('Authorization', 'Bearer ' . $newToken)
            ->postJson('/api/v1/auth/logout');

        $logoutResponse->assertStatus(200)
            ->assertJsonPath('data.message', 'Successfully logged out.');
    }
}
