<?php

namespace Tests\Feature;

use App\Models\Tenant;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Tests\TestCase;

class AuthApiTest extends TestCase
{
    use DatabaseTransactions;

    protected function makeTestUser(array $overrides = []): User
    {
        $tenant = Tenant::first() ?? Tenant::create([
            'id' => (string) Str::uuid(),
            'code' => 'TST' . Str::random(4),
            'name' => 'Test Distributor',
            'status' => 'active',
        ]);

        return User::create(array_merge([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenant->id,
            'role' => 'executive',
            'name' => 'Test User',
            'username' => 'test_user_' . Str::random(6),
            'password' => Hash::make('Secret@123'),
            'mpin' => null,
            'is_active' => true,
            'must_change_password' => false,
        ], $overrides));
    }

    public function test_login_fails_with_invalid_credentials(): void
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'username' => 'nonexistent_' . Str::random(6),
            'password' => 'wrongpass',
        ]);

        $response->assertStatus(401)
            ->assertJsonPath('error.code', 'AUTH_INVALID');
    }

    public function test_login_succeeds_and_returns_tenant_and_token(): void
    {
        $user = $this->makeTestUser(['role' => 'manager']);

        $response = $this->postJson('/api/v1/auth/login', [
            'username' => $user->username,
            'password' => 'Secret@123',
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
        $user = $this->makeTestUser(['role' => 'executive']);

        // Login first
        $loginResponse = $this->postJson('/api/v1/auth/login', [
            'username' => $user->username,
            'password' => 'Secret@123',
            'device_uid' => 'test-device-uuid-2',
        ]);

        $loginResponse->assertStatus(200);
        $token = $loginResponse->json('data.token');

        // Test GET /me
        $meResponse = $this->withHeader('Authorization', 'Bearer ' . $token)
            ->getJson('/api/v1/me');

        $meResponse->assertStatus(200)
            ->assertJsonPath('data.user.username', $user->username)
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

    public function test_login_rate_limited_to_2_attempts_per_minute(): void
    {
        $user = $this->makeTestUser();
        $ip = '10.20.30.40';

        for ($i = 0; $i < 2; $i++) {
            $res = $this->withServerVariables(['REMOTE_ADDR' => $ip])
                ->postJson('/api/v1/auth/login', [
                    'username' => $user->username,
                    'password' => 'WrongPass1',
                ]);
            $res->assertStatus(401);
        }

        // 3rd request within 1 minute is blocked by 2/min throttle
        $blocked = $this->withServerVariables(['REMOTE_ADDR' => $ip])
            ->postJson('/api/v1/auth/login', [
                'username' => $user->username,
                'password' => 'Secret@123',
            ]);
        $blocked->assertStatus(429)
            ->assertJsonPath('error.code', 'RATE_LIMITED');
    }

    public function test_account_locks_after_3_wrong_attempts_for_15_minutes_and_escalates_by_5(): void
    {
        $user = $this->makeTestUser(['mpin' => Hash::make('482913')]);

        // Attempt 1 (wrong MPIN)
        $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.1'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '111111'])
            ->assertStatus(401)
            ->assertJsonPath('error.details.attempts_remaining', 2);

        // Attempt 2 (wrong MPIN)
        $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.2'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '222222'])
            ->assertStatus(401)
            ->assertJsonPath('error.details.attempts_remaining', 1);

        // Attempt 3 -> locked for 15 minutes
        $lockRes = $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.3'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '333333']);
        $lockRes->assertStatus(423)
            ->assertJsonPath('error.code', 'ACCOUNT_LOCKED')
            ->assertJsonPath('error.details.lock_minutes', 15);

        // Even valid credentials must be blocked while locked
        $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.4'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '482913'])
            ->assertStatus(423)
            ->assertJsonPath('error.code', 'ACCOUNT_LOCKED');

        // Simulate 15m expiry and wrong attempt #4 -> escalates +5m to 20 minutes
        $user->refresh();
        $user->locked_until = Carbon::now('UTC')->subMinute();
        $user->save();

        $escalated = $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.5'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '999999']);
        $escalated->assertStatus(423)
            ->assertJsonPath('error.code', 'ACCOUNT_LOCKED')
            ->assertJsonPath('error.details.lock_minutes', 20);

        // Simulate expiry and correct login -> resets failed_login_attempts
        $user->refresh();
        $user->locked_until = Carbon::now('UTC')->subMinute();
        $user->save();

        $this->withServerVariables(['REMOTE_ADDR' => '10.1.1.6'])
            ->postJson('/api/v1/auth/login', ['username' => $user->username, 'mpin' => '482913'])
            ->assertStatus(200);

        $user->refresh();
        $this->assertEquals(0, $user->failed_login_attempts);
        $this->assertNull($user->locked_until);
    }

    public function test_unauthenticated_set_mpin_cannot_overwrite_existing_mpin(): void
    {
        $user = $this->makeTestUser(['mpin' => Hash::make('654321')]);

        $res = $this->withServerVariables(['REMOTE_ADDR' => '10.2.2.1'])
            ->postJson('/api/v1/auth/set-mpin', [
                'username' => $user->username,
                'mpin' => '123456',
            ]);

        $res->assertStatus(403)
            ->assertJsonPath('error.code', 'MPIN_ALREADY_SET');

        $user->refresh();
        $this->assertTrue(Hash::check('654321', $user->mpin));
    }

    public function test_me_password_and_mpin_verify_endpoints_enforced_at_2_per_minute(): void
    {
        $user = $this->makeTestUser(['mpin' => Hash::make('246810')]);
        $ip = '10.3.3.1';

        // Password verification errors count toward 2/min limit
        $this->actingAs($user)
            ->withServerVariables(['REMOTE_ADDR' => $ip])
            ->postJson('/api/v1/me/password', [
                'current_password' => 'Wrong1',
                'new_password' => 'NewSecret@123',
            ])->assertStatus(422);

        $this->actingAs($user)
            ->withServerVariables(['REMOTE_ADDR' => $ip])
            ->postJson('/api/v1/me/password', [
                'current_password' => 'Wrong2',
                'new_password' => 'NewSecret@123',
            ])->assertStatus(422);

        // 3rd call within 1 minute hits 429 RATE_LIMITED
        $this->actingAs($user)
            ->withServerVariables(['REMOTE_ADDR' => $ip])
            ->postJson('/api/v1/me/password', [
                'current_password' => 'Secret@123',
                'new_password' => 'NewSecret@123',
            ])->assertStatus(429)
            ->assertJsonPath('error.code', 'RATE_LIMITED');
    }
}
