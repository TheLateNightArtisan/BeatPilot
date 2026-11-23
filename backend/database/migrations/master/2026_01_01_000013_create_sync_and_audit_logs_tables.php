<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('sync_logs', function (Blueprint $table) {
            $table->id();
            $table->char('tenant_id', 36)->nullable();
            $table->char('user_id', 36)->nullable();
            $table->string('device_uid', 64)->nullable();
            $table->char('op_id', 36)->nullable();
            $table->string('op_type', 60);
            $table->char('booking_id', 36)->nullable();
            $table->string('result', 30);
            $table->string('error_code', 50)->nullable();
            $table->dateTime('created_at', 6);

            $table->index(['tenant_id', 'created_at']);
            $table->index('op_id');
        });

        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->char('tenant_id', 36)->nullable();
            $table->char('user_id', 36)->nullable();
            $table->string('action', 60);
            $table->string('entity_type', 80);
            $table->char('entity_id', 36);
            $table->json('before')->nullable();
            $table->json('after')->nullable();
            $table->string('ip', 45)->nullable();
            $table->dateTime('created_at', 6);

            $table->index(['entity_type', 'entity_id']);
            $table->index(['tenant_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
        Schema::dropIfExists('sync_logs');
    }
};
