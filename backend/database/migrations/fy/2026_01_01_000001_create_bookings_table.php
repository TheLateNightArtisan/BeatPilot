<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('bookings', function (Blueprint $table) {
            $table->binary('id', 16)->primary();
            $table->binary('tenant_id', 16);
            $table->unsignedInteger('booking_no');
            $table->date('booking_date');
            $table->binary('beat_id', 16);
            $table->binary('area_id', 16);
            $table->binary('party_id', 16);
            $table->string('beat_name', 150);
            $table->string('area_name', 150);
            $table->string('party_name', 150);
            $table->binary('created_by_user_id', 16);
            $table->enum('created_by_role', ['executive', 'manager', 'admin']);
            $table->binary('executive_id', 16);
            $table->enum('status', ['active', 'cancelled'])->default('active');
            $table->unsignedInteger('version')->default(1);
            $table->dateTime('processed_at', 6)->nullable();
            $table->binary('processed_by', 16)->nullable();
            $table->string('remarks', 500)->nullable();
            $table->string('cancel_reason', 500)->nullable();
            $table->dateTime('cancelled_at', 6)->nullable();
            $table->binary('cancelled_by', 16)->nullable();
            $table->string('device_uid', 64);
            $table->dateTime('device_created_at', 6);
            $table->dateTime('received_at', 6);
            $table->json('flags')->nullable();
            $table->unsignedSmallInteger('item_count');
            $table->unsignedInteger('total_qty');
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);

            $table->unique(['tenant_id', 'booking_no'], 'uq_booking_no');
            $table->index(['tenant_id', 'booking_date'], 'idx_tenant_date');
            $table->index(['tenant_id', 'status', 'booking_date'], 'idx_tenant_status_date');
            $table->index(['tenant_id', 'executive_id', 'booking_date'], 'idx_tenant_exec_date');
            $table->index(['tenant_id', 'party_id'], 'idx_tenant_party');
            $table->index(['tenant_id', 'beat_id', 'booking_date'], 'idx_tenant_beat_date');
            $table->index(['tenant_id', 'updated_at'], 'idx_tenant_updated');
            $table->index('booking_date', 'idx_date');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('bookings');
    }
};
