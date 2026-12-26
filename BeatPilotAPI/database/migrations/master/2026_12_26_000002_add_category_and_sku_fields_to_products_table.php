<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->table('products', function (Blueprint $table) {
            if (!Schema::connection('master')->hasColumn('products', 'category_id')) {
                $table->char('category_id', 36)->nullable()->after('tenant_id');
                $table->index(['tenant_id', 'category_id'], 'products_tenant_category_idx');
            }
            if (!Schema::connection('master')->hasColumn('products', 'sku')) {
                $table->string('sku', 64)->nullable()->after('short_name');
                $table->unique(['tenant_id', 'sku'], 'products_tenant_sku_unique');
            }
            if (!Schema::connection('master')->hasColumn('products', 'report_group_label')) {
                $table->string('report_group_label', 60)->nullable()->after('sku');
            }
            if (!Schema::connection('master')->hasColumn('products', 'variant_label')) {
                $table->string('variant_label', 40)->nullable()->after('report_group_label');
            }
            if (!Schema::connection('master')->hasColumn('products', 'report_notes')) {
                $table->string('report_notes', 255)->nullable()->after('variant_label');
            }
        });
    }

    public function down(): void
    {
        Schema::connection('master')->table('products', function (Blueprint $table) {
            if (Schema::connection('master')->hasColumn('products', 'report_notes')) {
                $table->dropColumn('report_notes');
            }
            if (Schema::connection('master')->hasColumn('products', 'variant_label')) {
                $table->dropColumn('variant_label');
            }
            if (Schema::connection('master')->hasColumn('products', 'report_group_label')) {
                $table->dropColumn('report_group_label');
            }
            if (Schema::connection('master')->hasColumn('products', 'sku')) {
                $table->dropUnique('products_tenant_sku_unique');
                $table->dropColumn('sku');
            }
            if (Schema::connection('master')->hasColumn('products', 'category_id')) {
                $table->dropIndex('products_tenant_category_idx');
                $table->dropColumn('category_id');
            }
        });
    }
};
