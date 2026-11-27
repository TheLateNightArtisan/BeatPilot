<?php

namespace Database\Seeders;

use App\Models\FyDatabase;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class ProductionSeeder extends Seeder
{
    /**
     * Run the production database seeds.
     * Seeds initial administrative accounts and financial year database routing entries.
     */
    public function run(): void
    {
        // 1. Initial Super Administrator
        User::updateOrCreate(
            ['username' => env('SUPERADMIN_INITIAL_USERNAME', 'superadmin')],
            [
                'id' => (string) Str::uuid(),
                'name' => 'System Super Administrator',
                'role' => 'super_admin',
                'password' => Hash::make(env('SUPERADMIN_INITIAL_PASSWORD', 'BeatPilot@2026!')),
                'is_active' => true,
                'must_change_password' => true,
            ]
        );

        // 2. Initial Head Office Administrator
        User::updateOrCreate(
            ['username' => env('ADMIN_INITIAL_USERNAME', 'admin')],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Head Office Operations Admin',
                'role' => 'admin',
                'password' => Hash::make(env('ADMIN_INITIAL_PASSWORD', 'BeatPilot@2026!')),
                'is_active' => true,
                'must_change_password' => true,
            ]
        );

        // 3. Register Current Active Financial Year (2026-27)
        FyDatabase::updateOrCreate(
            ['db_key' => 'fy_2026_27'],
            [
                'fy_code' => '2026-27',
                'db_name' => env('FY_DB_NAME_2026_27', 'beatbook_fy_2026_27'),
                'start_date' => '2026-04-01',
                'end_date' => '2027-03-31',
                'status' => 'open',
                'writable_until' => null,
            ]
        );

        // 4. Register Upcoming Financial Year (2027-28)
        FyDatabase::updateOrCreate(
            ['db_key' => 'fy_2027_28'],
            [
                'fy_code' => '2027-28',
                'db_name' => env('FY_DB_NAME_2027_28', 'beatbook_fy_2027_28'),
                'start_date' => '2027-04-01',
                'end_date' => '2028-03-31',
                'status' => 'upcoming',
                'writable_until' => null,
            ]
        );
    }
}
