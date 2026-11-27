<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('notifications', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36)->nullable();
            $table->string('type', 60);
            $table->string('title', 150);
            $table->text('body');
            $table->json('data')->nullable();
            $table->char('booking_id', 36)->nullable();
            $table->date('booking_date')->nullable();
            $table->enum('audience', ['admin', 'manager']);
            $table->dateTime('created_at', 6);

            $table->index(['audience', 'created_at']);
            $table->index(['tenant_id', 'created_at']);
        });

        Schema::create('notification_reads', function (Blueprint $table) {
            $table->char('user_id', 36);
            $table->char('notification_id', 36);
            $table->dateTime('read_at', 6);

            $table->primary(['user_id', 'notification_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notification_reads');
        Schema::dropIfExists('notifications');
    }
};
