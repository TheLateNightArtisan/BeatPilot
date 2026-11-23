<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('parties', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->char('beat_id', 36);
            $table->char('area_id', 36);
            $table->string('name', 150);
            $table->string('owner_name', 120)->nullable();
            $table->string('phone', 20)->nullable();
            $table->text('address')->nullable();
            $table->text('notes')->nullable();
            $table->boolean('is_active')->default(true);
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);
            $table->dateTime('deleted_at', 6)->nullable();

            $table->index(['tenant_id', 'area_id', 'is_active']);
            $table->index(['tenant_id', 'updated_at']);
            $table->index(['tenant_id', 'beat_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('parties');
    }
};
