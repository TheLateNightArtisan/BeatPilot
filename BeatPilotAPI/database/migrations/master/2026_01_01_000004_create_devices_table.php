<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('devices', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('user_id', 36);
            $table->char('tenant_id', 36)->nullable();
            $table->string('device_uid', 64);
            $table->string('platform', 20)->default('android');
            $table->string('app_version', 20)->default('1.0.0');
            $table->string('fcm_token', 255)->nullable();
            $table->integer('pending_ops')->default(0);
            $table->dateTime('last_sync_at', 6)->nullable();
            $table->dateTime('last_seen_at', 6)->nullable();
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);

            $table->unique(['user_id', 'device_uid']);
            $table->index(['tenant_id', 'last_sync_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('devices');
    }
};
