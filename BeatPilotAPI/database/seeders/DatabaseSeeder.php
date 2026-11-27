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
                'password' => Hash::make('Admin@123'),
                'is_active' => true,
                'must_change_password' => false,
            ]
        );

        // 2. Head Office Admin
        $admin = User::updateOrCreate(
            ['username' => 'admin'],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Head Office Admin',
                'role' => 'admin',
                'password' => Hash::make('Admin@123'),
                'is_active' => true,
                'must_change_password' => false,
            ]
        );

        // 3. Demo Tenant (Vendor)
        $tenant = Tenant::updateOrCreate(
            ['code' => 'VND01'],
            [
                'id' => (string) Str::uuid(),
                'name' => 'Acme FMCG Distribution',
                'contact_name' => 'Rajesh Sharma',
                'phone' => '+91 98765 43210',
                'email' => 'rajesh@acmefmcg.com',
                'address' => 'Plot 42, GIDC Phase 2, Ahmedabad, Gujarat',
                'status' => 'active',
            ]
        );

        // 4. Booking Manager for Tenant
        $manager = User::updateOrCreate(
            ['username' => 'manager1'],
            [
                'id' => (string) Str::uuid(),
                'tenant_id' => $tenant->id,
                'name' => 'Amit Patel (Manager)',
                'role' => 'manager',
                'phone' => '+91 98765 43211',
                'password' => Hash::make('Admin@123'),
                'is_active' => true,
                'must_change_password' => false,
                'created_by' => $admin->id,
            ]
        );

        // 5. Booking Executive for Tenant
        $executive = User::updateOrCreate(
            ['username' => 'exec1'],
            [
                'id' => (string) Str::uuid(),
                'tenant_id' => $tenant->id,
                'name' => 'Suresh Kumar (Executive)',
                'role' => 'executive',
                'phone' => '+91 98765 43212',
                'password' => Hash::make('Admin@123'),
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
                'name' => 'Krishna Provision Store',
                'owner' => 'Gopal Bhai',
                'phone' => '9825000001',
                'beat' => $northBeat->id,
                'area' => $northArea1->id,
                'address' => 'Shop 12, Clock Tower Complex',
            ],
            [
                'name' => 'Mahadev Kirana & General',
                'owner' => 'Rameshwar Lal',
                'phone' => '9825000002',
                'beat' => $northBeat->id,
                'area' => $northArea1->id,
                'address' => 'Opposite Town Hall',
            ],
            [
                'name' => 'Shree Ram Supermarket',
                'owner' => 'Kishore Seth',
                'phone' => '9825000003',
                'beat' => $northBeat->id,
                'area' => $northArea2->id,
                'address' => '45 Station Road',
            ],
            [
                'name' => 'Laxmi Traders',
                'owner' => 'Dinesh Patel',
                'phone' => '9825000004',
                'beat' => $southBeat->id,
                'area' => $southArea1->id,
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
            ['name' => 'Basmati Rice 5kg Box', 'unit' => 'box', 'sort' => 1],
            ['name' => 'Sun Premium Refined Oil 1L Pouch', 'unit' => 'box', 'sort' => 2],
            ['name' => 'Classic Chai Tea 250g Jar', 'unit' => 'case', 'sort' => 3],
            ['name' => 'Pure Desi Ghee 500ml Tin', 'unit' => 'tin', 'sort' => 4],
            ['name' => 'Crispy Marie Biscuits 300g Pack', 'unit' => 'carton', 'sort' => 5],
            ['name' => 'Organic Tur Dal 1kg Bag', 'unit' => 'bag', 'sort' => 6],
            ['name' => 'Natural Rock Salt 1kg Pack', 'unit' => 'box', 'sort' => 7],
        ];

        foreach ($products as $prod) {
            Product::updateOrCreate(
                ['tenant_id' => $tenant->id, 'name' => $prod['name']],
                [
                    'id' => (string) Str::uuid(),
                    'unit' => $prod['unit'],
                    'sort_order' => $prod['sort'],
                    'is_active' => true,
                    'has_bookings' => false,
                ]
            );
        }
    }
}
