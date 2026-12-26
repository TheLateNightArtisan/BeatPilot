<?php

namespace Database\Seeders;

use App\Models\FyDatabase;
use Illuminate\Database\Seeder;

class ProductionSeeder extends Seeder
{
    /**
     * Run the production database seeds.
     * Seeds ONLY essential financial year database routing entries.
     * Administrative user accounts are NOT seeded here; they must be created manually
     * by the developer directly in MySQL or via 'php artisan beatpilot:create-admin'.
     */
    public function run(): void
    {
        // 1. Register Current Active Financial Year (2026-27)
        FyDatabase::updateOrCreate(
            ['db_key' => 'fy_2026_27'],
            [
                'fy_code' => '2026-27',
                'db_name' => env('FY_DB_NAME_2026_27', env('FY_DB_DATABASE', 'beatbook_fy_2026_27')),
                'start_date' => '2026-04-01',
                'end_date' => '2027-03-31',
                'status' => 'open',
                'writable_until' => null,
            ]
        );

        // 2. Register Upcoming Financial Year (2027-28)
        FyDatabase::updateOrCreate(
            ['db_key' => 'fy_2027_28'],
            [
                'fy_code' => '2027-28',
                'db_name' => env('FY_DB_NAME_2027_28', env('FY_DB_DATABASE', 'beatbook_fy_2027_28')),
                'start_date' => '2027-04-01',
                'end_date' => '2028-03-31',
                'status' => 'upcoming',
                'writable_until' => null,
            ]
        );
    }
}
