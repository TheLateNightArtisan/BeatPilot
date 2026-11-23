<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('booking_counters', function (Blueprint $table) {
            $table->binary('tenant_id', 16)->primary();
            $table->unsignedInteger('last_no')->default(0);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('booking_counters');
    }
};
