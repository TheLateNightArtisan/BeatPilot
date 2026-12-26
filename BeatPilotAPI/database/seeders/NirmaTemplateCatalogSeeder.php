<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\FeatureDefinition;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Tenant;
use Illuminate\Database\Seeder;

class NirmaTemplateCatalogSeeder extends Seeder
{
    public function run(): void
    {
        // 1. Seed default feature definitions (global defaults = false => opt-in per vendor)
        $features = [
            [
                'key' => 'category_master',
                'name' => 'Category Master & Grouped Reports',
                'description' => 'Enables hierarchical Category Master and category-grouped PDF/Excel order sheets.',
                'category' => 'catalog',
                'is_global_default' => true,
            ],
            [
                'key' => 'product_aliases',
                'name' => 'Product SKU & Alias Mapping',
                'description' => 'Enables vendor-specific product aliases and SKU lookup/mapping.',
                'category' => 'catalog',
                'is_global_default' => true,
            ],
            [
                'key' => 'custom_nirma_order_sheet',
                'name' => 'Nirma Wholesale Order Sheet Export',
                'description' => 'Enables the 2-sheet Excel and category-grouped PDF wholesale order sheet template.',
                'category' => 'reports',
                'is_global_default' => false,
            ],
            [
                'key' => 'bulk_upload_xlsx',
                'name' => 'Excel Bulk Upload & Error Reports',
                'description' => 'Enables Excel (.xlsx) bulk import with row-wise validation and downloadable error reports.',
                'category' => 'operations',
                'is_global_default' => false,
            ],
        ];

        foreach ($features as $f) {
            FeatureDefinition::updateOrCreate(['key' => $f['key']], array_merge($f, ['is_active' => true]));
        }

        $tenant = Tenant::where('status', 'active')->first();
        if (!$tenant) {
            return;
        }

        $this->seedForTenant($tenant->id);
    }

    public function seedForTenant(string $tenantId): void
    {
        $categories = [
            ['name' => 'Detergent Powder', 'code' => 'DET_POW', 'color_hex' => '#2B4C7E', 'sort_order' => 1],
            ['name' => 'Soda', 'code' => 'SODA', 'color_hex' => '#3B5998', 'sort_order' => 2],
            ['name' => 'Detergent Cake', 'code' => 'DET_CAKE', 'color_hex' => '#2E6B62', 'sort_order' => 3],
            ['name' => 'Bathing Soap', 'code' => 'BATH_SOAP', 'color_hex' => '#5B4B8A', 'sort_order' => 4],
            ['name' => 'Salt', 'code' => 'SALT', 'color_hex' => '#7C5C3E', 'sort_order' => 5],
            ['name' => 'Liquid', 'code' => 'LIQUID', 'color_hex' => '#2A6F97', 'sort_order' => 6],
        ];

        $catIds = [];
        foreach ($categories as $c) {
            $cat = Category::withoutTenantScope()->firstOrCreate(
                ['tenant_id' => $tenantId, 'code' => $c['code']],
                [
                    'name' => $c['name'],
                    'color_hex' => $c['color_hex'],
                    'sort_order' => $c['sort_order'],
                    'is_active' => true,
                ]
            );
            $catIds[$c['code']] = $cat->id;
        }

        $catalog = [
            ['DET_POW', 'Nirma Yellow Washing Powder 2 kg', 'NRM-YP-2K', 'Yellow Powder', '2 kg', 'Yellow Powder - 2 K', 'Bag', 10, 'Pkt', 1, null],
            ['DET_POW', 'Nirma Yellow Washing Powder 1 kg', 'NRM-YP-1K', 'Yellow Powder', '1 kg', 'Yellow Powder - 1 K', 'Bag', 25, 'Pkt', 2, null],
            ['DET_POW', 'Nirma Yellow Washing Powder 500 g', 'NRM-YP-500', 'Yellow Powder', '500 g', 'Yellow Powder - 500 GM', 'Bag', 50, 'Pkt', 3, null],
            ['DET_POW', 'Nirma Super Detergent Powder 500 g', 'NRM-SP-500', 'Super Powder', '500 g', 'S POW - 500 GM', 'Bag', 50, 'Pkt', 4, 'Moved from soap section'],
            ['SODA', 'Nirma Washing / Baking Soda 50 g', 'NRM-SD-50', 'Washing Soda', '50 g', 'Yellow Powder - soda 50g', 'Box', 100, 'Pkt', 5, 'Separated from Yellow Powder'],
            ['SODA', 'Nirma Washing Soda / Soda Ash 1 kg', 'NRM-SD-1K', 'Washing Soda', '1 kg', 'Yellow Powder - soda 1k', 'Bag', 25, 'Pkt', 6, 'Separated from Yellow Powder'],
            ['DET_CAKE', 'Nirma Super Detergent Cake 150 g', 'NRM-SC-150', 'Super Cake', '150 g', 'super - 150 GM', 'Box', 48, 'Bar', 7, null],
            ['DET_CAKE', 'Nirma Super Detergent Cake (Jota)', 'NRM-SC-JOTA', 'Super Jota', 'Pack', 'S CAKE - JOTA', 'Box', 24, 'Pack', 8, 'Grouped with Super Cake'],
            ['DET_CAKE', 'Nirma Shakti Detergent Cake 200 g', 'NRM-SH-200', 'Shakti Cake', '200 g', 'SHAKTI - 200 GM', 'Box', 48, 'Bar', 9, null],
            ['DET_CAKE', 'Nirma Shakti Detergent Cake 250 g', 'NRM-SH-250', 'Shakti Cake', '250 g', 'SHAKTI - 250 GM', 'Box', 36, 'Bar', 10, null],
            ['BATH_SOAP', 'Nirma Beauty Soap (Pink/Regular) 50 g', 'NRM-BS-P50', 'Beauty (Pink)', '50 g', 'BTY - 50 GM', 'Box', 144, 'Nos', 11, null],
            ['BATH_SOAP', 'Nirma Beauty White Soap 50 g', 'NRM-BS-W50', 'White Beauty', '50 g', 'W BTY - 50 GM', 'Box', 144, 'Nos', 12, null],
            ['BATH_SOAP', 'Nirma Lime Fresh Soap 50 g', 'NRM-BS-L50', 'Lime Fresh', '50 g', 'Lime - 50 GM', 'Box', 144, 'Nos', 13, null],
            ['BATH_SOAP', 'Nirma Lime Fresh Soap 125 g', 'NRM-BS-L125', 'Lime Fresh', '125 g', 'Lime - 125 GM', 'Box', 72, 'Nos', 14, null],
            ['BATH_SOAP', 'Nirma Beauty Turmeric Soap 100 g', 'NRM-BS-T100', 'Soap T (Turmeric)', '100 g', 'T - 100 GM', 'Box', 72, 'Nos', 15, "Code 'T' mapped to Turmeric (confirm with distributor)"],
            ['BATH_SOAP', 'Nirma Beauty White Soap 100 g', 'NRM-BS-W100', 'Soap W (White)', '100 g', 'W - 100 GM', 'Box', 72, 'Nos', 16, null],
            ['BATH_SOAP', 'Nirma Beauty Green Soap 100 g', 'NRM-BS-G100', 'Soap G (Green)', '100 g', 'G - 100 GM', 'Box', 72, 'Nos', 17, null],
            ['BATH_SOAP', 'Nirma Beauty Sandal Soap 100 g', 'NRM-BS-S100', 'Soap S (Sandal)', '100 g', 'S - 100 GM', 'Box', 72, 'Nos', 18, null],
            ['SALT', 'Nirma Shudh Salt 1 kg', 'NRM-SL-1K', 'Shudh Salt', '1 kg', 'SALT - 1 K', 'Bag', 25, 'Pkt', 19, null],
            ['SALT', 'Nirma Shudh Salt 2 kg', 'NRM-SL-2K', 'Shudh Salt', '2 kg', 'SALT - 2 K', 'Bag', 12, 'Pkt', 20, null],
            ['LIQUID', 'Nirma Liquid Detergent Sachet 50 ml', 'NRM-LQ-50', 'Liquid Det.', '50 ml', 'LQ - 50 ML', 'Box', 100, 'Pouch', 21, null],
            ['LIQUID', 'Nirma Liquid Detergent Bottle 1 Ltr', 'NRM-LQ-1L', 'Liquid Det.', '1 Ltr', 'LQ - 1 LT', 'Case', 12, 'Btl', 22, null],
        ];

        foreach ($catalog as [$catCode, $name, $sku, $group, $variant, $alias, $unit, $packSize, $secUnit, $sort, $notes]) {
            $product = Product::withoutTenantScope()->firstOrCreate(
                ['tenant_id' => $tenantId, 'sku' => $sku],
                [
                    'category_id' => $catIds[$catCode] ?? null,
                    'name' => $name,
                    'short_name' => $group . ' ' . $variant,
                    'report_group_label' => $group,
                    'variant_label' => $variant,
                    'report_notes' => $notes,
                    'unit' => $unit,
                    'pack_size' => $packSize,
                    'secondary_unit' => $secUnit,
                    'sort_order' => $sort,
                    'is_active' => true,
                ]
            );

            ProductAlias::withoutTenantScope()->firstOrCreate(
                ['tenant_id' => $tenantId, 'alias_code' => $alias],
                [
                    'product_id' => $product->id,
                    'alias_name' => $name,
                    'source' => 'report_template',
                    'is_primary' => true,
                    'is_active' => true,
                ]
            );
        }
    }
}
