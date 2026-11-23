<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('booking_items', function (Blueprint $table) {
            $table->binary('id', 16)->primary();
            $table->binary('booking_id', 16);
            $table->binary('tenant_id', 16);
            $table->binary('product_id', 16);
            $table->string('product_name_snapshot', 150);
            $table->string('unit_snapshot', 20)->nullable();
            $table->unsignedInteger('quantity');
            $table->unsignedTinyInteger('line_no');

            $table->unique(['booking_id', 'product_id'], 'uq_booking_product');
            $table->index(['tenant_id', 'product_id'], 'idx_tenant_product');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('booking_items');
    }
};
