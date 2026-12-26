<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->create('categories', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->char('parent_id', 36)->nullable();
            $table->string('name', 120);
            $table->string('code', 40)->nullable();
            $table->string('color_hex', 7)->nullable();
            $table->smallInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);
            $table->dateTime('deleted_at', 6)->nullable();

            $table->unique(['tenant_id', 'name', 'parent_id'], 'categories_tenant_name_parent_unique');
            $table->unique(['tenant_id', 'code'], 'categories_tenant_code_unique');
            $table->index(['tenant_id', 'parent_id']);
            $table->index(['tenant_id', 'is_active', 'sort_order']);
            $table->index(['tenant_id', 'updated_at']);
        });
    }

    public function down(): void
    {
        Schema::connection('master')->dropIfExists('categories');
    }
};
