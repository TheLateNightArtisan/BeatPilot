<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->create('product_aliases', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->char('product_id', 36);
            $table->string('alias_code', 100);
            $table->string('alias_name', 150)->nullable();
            $table->string('source', 40)->default('vendor'); // report_template, vendor, legacy
            $table->boolean('is_primary')->default(false);
            $table->boolean('is_active')->default(true);
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);
            $table->dateTime('deleted_at', 6)->nullable();

            $table->unique(['tenant_id', 'alias_code'], 'product_aliases_tenant_code_unique');
            $table->index(['tenant_id', 'product_id']);
            $table->index(['tenant_id', 'alias_name']);
            $table->index(['tenant_id', 'is_active']);
        });
    }

    public function down(): void
    {
        Schema::connection('master')->dropIfExists('product_aliases');
    }
};
