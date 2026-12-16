<?php

namespace Database\Seeders;

use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        // 1. Super Admin
        $superAdmin = User::updateOrCreate(
            ['username' => 'superadmin'],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Super Administrator',
                'role' => 'super_admin',
                'password' => Hash::make('password'),
                'mpin' => Hash::make('123456'),
                'is_active' => true,
                'must_change_password' => false,
            ]
        );

        // 2. Head Office Admin
        $admin = User::updateOrCreate(
            ['username' => 'demo_admin'],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Demo Admin',
                'role' => 'admin',
                'phone' => '+00 00000 00001',
                'password' => Hash::make('password'),
                'mpin' => Hash::make('123456'),
                'is_active' => true,
                'must_change_password' => false,
            ]
        );

        // 3. Demo Tenant (Vendor)
        $tenant = Tenant::updateOrCreate(
            ['code' => 'DEMO01'],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Demo FMCG Distributors',
                'contact_name' => 'Demo Contact',
                'phone' => '+00 00000 00000',
                'email' => 'demo@example.com',
                'address' => 'Plot 10, Sample Industrial Estate, Sector 1',
                'status' => 'active',
            ]
        );

        // 4. Booking Manager for Tenant
        $manager = User::updateOrCreate(
            ['username' => 'demo_manager'],
            [
                'id' => (string) Str::uuid(),
                'tenant_id' => $tenant->id,
                'name' => 'Demo Manager',
                'role' => 'manager',
                'phone' => '+00 00000 00002',
                'password' => Hash::make('password'),
                'mpin' => Hash::make('123456'),
                'is_active' => true,
                'must_change_password' => false,
                'created_by' => $admin->id,
            ]
        );

        // 5. Booking Executive for Tenant
        $executive = User::updateOrCreate(
            ['username' => 'demo_exec'],
            [
                'id' => (string) Str::uuid(),
                'tenant_id' => $tenant->id,
                'name' => 'Demo Executive',
                'role' => 'executive',
                'phone' => '+00 00000 00003',
                'password' => Hash::make('password'),
                'mpin' => Hash::make('123456'),
                'is_active' => true,
                'must_change_password' => false,
                'created_by' => $manager->id,
            ]
        );

        // 6. Beats, Areas & Parties
        $northBeat = Beat::updateOrCreate(
            ['tenant_id' => $tenant->id, 'name' => 'North Market Beat'],
            ['id' => (string) Str::uuid(), 'code' => 'BT-N01', 'is_active' => true]
        );

        $southBeat = Beat::updateOrCreate(
            ['tenant_id' => $tenant->id, 'name' => 'South Market Beat'],
            ['id' => (string) Str::uuid(), 'code' => 'BT-S01', 'is_active' => true]
        );

        $northArea1 = Area::updateOrCreate(
            ['tenant_id' => $tenant->id, 'beat_id' => $northBeat->id, 'name' => 'Clock Tower Circle'],
            ['id' => (string) Str::uuid(), 'is_active' => true]
        );

        $northArea2 = Area::updateOrCreate(
            ['tenant_id' => $tenant->id, 'beat_id' => $northBeat->id, 'name' => 'Station Road Market'],
            ['id' => (string) Str::uuid(), 'is_active' => true]
        );

        $southArea1 = Area::updateOrCreate(
            ['tenant_id' => $tenant->id, 'beat_id' => $southBeat->id, 'name' => 'Main Bazaar South'],
            ['id' => (string) Str::uuid(), 'is_active' => true]
        );

        $partiesData = [
            [
                'name' => 'Demo Retail Store 1',
                'owner' => 'Demo Owner 1',
                'phone' => '0000000001',
                'beat' => $northBeat->id,
                'area' => $northArea1->id,
                'address' => 'Shop 12, Sector 1 Market',
            ],
            [
                'name' => 'Demo General Mart 2',
                'owner' => 'Demo Owner 2',
                'phone' => '0000000002',
                'beat' => $northBeat->id,
                'area' => $northArea1->id,
                'address' => 'Opposite Civic Center',
            ],
            [
                'name' => 'Demo Supermarket 3',
                'owner' => 'Demo Owner 3',
                'phone' => '0000000003',
                'beat' => $northBeat->id,
                'area' => $northArea2->id,
                'address' => '45 Station Road',
            ],
            [
                'name' => 'Demo Wholesale Traders 4',
                'owner' => 'Demo Owner 4',
                'phone' => '0000000004',
                'beat' => $southBeat->id,
                'area' => null,
                'address' => '102 Main Bazaar',
            ],
        ];

        foreach ($partiesData as $p) {
            Party::updateOrCreate(
                ['tenant_id' => $tenant->id, 'area_id' => $p['area'], 'name' => $p['name']],
                [
                    'id' => (string) Str::uuid(),
                    'beat_id' => $p['beat'],
                    'owner_name' => $p['owner'],
                    'phone' => $p['phone'],
                    'address' => $p['address'],
                    'is_active' => true,
                ]
            );
        }

        // 7. Products
        $products = [
            ['name' => 'Yellow Wash Powder 1kg', 'short' => 'Y-PWD 1K', 'unit' => 'bag', 'pack' => 25, 'sec' => 'Pkt', 'sort' => 1],
            ['name' => 'Yellow Wash Powder 2kg', 'short' => 'Y-PWD 2K', 'unit' => 'bag', 'pack' => 15, 'sec' => 'Pkt', 'sort' => 2],
            ['name' => 'Super Cake Bar 150g', 'short' => 'S-CAKE', 'unit' => 'box', 'pack' => 48, 'sec' => 'Bar', 'sort' => 3],
            ['name' => 'Classic Beauty Soap 100g', 'short' => 'BTY 100G', 'unit' => 'box', 'pack' => 72, 'sec' => 'Nos', 'sort' => 4],
            ['name' => 'Pure Rock Salt 1kg', 'short' => 'SALT 1K', 'unit' => 'bag', 'pack' => 25, 'sec' => 'Pkt', 'sort' => 5],
            ['name' => 'Liquid Detergent 1Ltr', 'short' => 'LIQ 1L', 'unit' => 'carton', 'pack' => 12, 'sec' => 'Btl', 'sort' => 6],
            ['name' => 'Liquid Detergent 50ml Pouch', 'short' => 'LIQ 50M', 'unit' => 'box', 'pack' => 96, 'sec' => 'Pouch', 'sort' => 7],
        ];

        foreach ($products as $prod) {
            Product::updateOrCreate(
                ['tenant_id' => $tenant->id, 'name' => $prod['name']],
                [
                    'id' => (string) Str::uuid(),
                    'short_name' => $prod['short'],
                    'unit' => $prod['unit'],
                    'pack_size' => $prod['pack'],
                    'secondary_unit' => $prod['sec'],
                    'sort_order' => $prod['sort'],
                    'is_active' => true,
                    'has_bookings' => false,
                ]
            );
        }
    }
}
