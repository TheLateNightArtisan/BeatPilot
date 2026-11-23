<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sync_operations', function (Blueprint $table) {
            $table->binary('op_id', 16)->primary();
            $table->binary('tenant_id', 16);
            $table->binary('booking_id', 16);
            $table->string('op_type', 50);
            $table->enum('result', ['applied', 'conflict', 'rejected']);
            $table->json('response')->nullable();
            $table->dateTime('created_at', 6);

            $table->index('booking_id');
            $table->index('created_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('sync_operations');
    }
};
