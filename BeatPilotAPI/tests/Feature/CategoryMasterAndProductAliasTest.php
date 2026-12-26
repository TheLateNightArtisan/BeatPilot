<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CategoryMasterAndProductAliasTest extends TestCase
{
    private function makeTenant(string $prefix): Tenant
    {
        return Tenant::create([
            'code' => strtoupper($prefix . '_' . Str::random(6)),
            'name' => "Tenant {$prefix}",
            'status' => 'active',
        ]);
    }

    private function makeUser(Tenant $tenant, string $role = 'admin'): User
    {
        return User::create([
            'tenant_id' => $tenant->id,
            'role' => $role,
            'name' => ucfirst($role) . ' User',
            'username' => 'u_' . Str::random(8),
            'password' => Hash::make('StrongPass@123'),
            'is_active' => true,
        ]);
    }

    public function test_category_master_crud_hierarchy_and_duplicate_protection(): void
    {
        $tenant = $this->makeTenant('CAT');
        $admin = $this->makeUser($tenant, 'admin');
        Sanctum::actingAs($admin);

        // Create root category
        $res = $this->postJson('/api/v1/master/categories', [
            'name' => 'Detergent Powder',
            'code' => 'det_pow',
            'color_hex' => '#2B4C7E',
            'sort_order' => 1,
        ])->assertStatus(201);

        $parentId = $res->json('data.id');
        $this->assertEquals('DET_POW', $res->json('data.code'));

        // Duplicate sibling rejected
        $this->postJson('/api/v1/master/categories', [
            'name' => 'detergent powder',
        ])->assertStatus(422);

        // Create child category
        $childRes = $this->postJson('/api/v1/master/categories', [
            'name' => 'Yellow Powder',
            'code' => 'YP_SUB',
            'parent_id' => $parentId,
            'sort_order' => 1,
        ])->assertStatus(201);
        $childId = $childRes->json('data.id');

        // Prevent circular hierarchy
        $this->putJson("/api/v1/master/categories/{$parentId}", [
            'parent_id' => $childId,
        ])->assertStatus(422);

        // Tree endpoint returns nested child
        $tree = $this->getJson('/api/v1/master/categories?tree=1')->assertStatus(200);
        $this->assertCount(1, $tree->json('data.0.children'));

        // Deactivating parent with active child requires force=true
        $this->postJson("/api/v1/master/categories/{$parentId}/deactivate")->assertStatus(422);
        $this->postJson("/api/v1/master/categories/{$parentId}/deactivate", ['force' => true])
            ->assertStatus(200);
        $this->assertFalse($this->getJson('/api/v1/master/categories')->json('data.0.is_active'));
    }

    public function test_product_sku_alias_mapping_conflict_validation_and_lookup(): void
    {
        $tenantA = $this->makeTenant('SKUA');
        $tenantB = $this->makeTenant('SKUB');
        $adminA = $this->makeUser($tenantA, 'admin');
        $adminB = $this->makeUser($tenantB, 'admin');

        Sanctum::actingAs($adminA);

        $cat = Category::create([
            'tenant_id' => $tenantA->id,
            'name' => 'Bathing Soap',
            'code' => 'BATH_SOAP',
            'color_hex' => '#5B4B8A',
            'is_active' => true,
        ]);

        // Create Product 1 with SKU
        $p1 = $this->postJson('/api/v1/master/products', [
            'name' => 'Nirma Lime Fresh Soap 125 g',
            'sku' => 'nrm-bs-l125',
            'category_id' => $cat->id,
            'report_group_label' => 'Lime Fresh',
            'variant_label' => '125 g',
            'unit' => 'Box',
            'pack_size' => 72,
        ])->assertStatus(201);
        $p1Id = $p1->json('data.id');
        $this->assertEquals('NRM-BS-L125', $p1->json('data.sku'));

        // Duplicate SKU rejected
        $this->postJson('/api/v1/master/products', [
            'name' => 'Duplicate SKU Product',
            'sku' => 'NRM-BS-L125',
        ])->assertStatus(422);

        // Add alias matching template sheet code
        $alias = $this->postJson("/api/v1/master/products/{$p1Id}/aliases", [
            'alias_code' => 'Lime - 125 GM',
            'alias_name' => 'Lime Fresh 125g Sheet',
            'source' => 'report_template',
            'is_primary' => true,
        ])->assertStatus(201);
        $aliasId = $alias->json('data.id');

        // Duplicate alias rejected
        $this->postJson("/api/v1/master/products/{$p1Id}/aliases", [
            'alias_code' => 'lime - 125 gm',
        ])->assertStatus(422);

        // Lookup by alias code finds product
        $lookup = $this->getJson('/api/v1/master/products/lookup?q=Lime+-+125+GM')
            ->assertStatus(200);
        $this->assertEquals($p1Id, $lookup->json('data.0.id'));

        // Lookup by SKU finds product
        $lookupSku = $this->getJson('/api/v1/master/products/lookup?q=NRM-BS-L125')
            ->assertStatus(200);
        $this->assertEquals($p1Id, $lookupSku->json('data.0.id'));

        // Tenant B isolation: cannot see Tenant A's product, category, or delete alias
        Sanctum::actingAs($adminB);
        $this->getJson('/api/v1/master/products/lookup?q=NRM-BS-L125')
            ->assertStatus(200)
            ->assertJsonCount(0, 'data');
        $this->deleteJson("/api/v1/master/products/{$p1Id}/aliases/{$aliasId}")
            ->assertStatus(404);
        $this->putJson("/api/v1/master/categories/{$cat->id}", ['name' => 'Hijacked'])
            ->assertStatus(404);
    }
}
