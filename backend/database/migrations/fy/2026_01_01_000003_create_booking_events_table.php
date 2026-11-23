<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('booking_events', function (Blueprint $table) {
            $table->id();
            $table->binary('booking_id', 16);
            $table->binary('tenant_id', 16);
            $table->enum('event_type', ['created', 'edited', 'cancelled', 'processed', 'reopened', 'flagged']);
            $table->binary('actor_user_id', 16);
            $table->enum('actor_role', ['executive', 'manager', 'admin', 'super_admin']);
            $table->unsignedInteger('version_after');
            $table->json('changes')->nullable();
            $table->dateTime('device_time', 6)->nullable();
            $table->dateTime('created_at', 6);

            $table->index(['booking_id', 'id']);
            $table->index(['tenant_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('booking_events');
    }
};
