<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('booking_items', function (Blueprint $table) {
            $table->unsignedInteger('loose_quantity')->default(0)->after('quantity');
            $table->unsignedInteger('pack_size_snapshot')->default(1)->after('loose_quantity');
            $table->string('secondary_unit_snapshot', 20)->default('Nos')->after('pack_size_snapshot');
            $table->unsignedInteger('total_pieces')->default(0)->after('secondary_unit_snapshot');
        });

        Schema::table('bookings', function (Blueprint $table) {
            $table->unsignedInteger('total_loose_qty')->default(0)->after('total_qty');
            $table->unsignedInteger('total_pieces')->default(0)->after('total_loose_qty');
        });
    }

    public function down(): void
    {
        Schema::table('booking_items', function (Blueprint $table) {
            $table->dropColumn(['loose_quantity', 'pack_size_snapshot', 'secondary_unit_snapshot', 'total_pieces']);
        });

        Schema::table('bookings', function (Blueprint $table) {
            $table->dropColumn(['total_loose_qty', 'total_pieces']);
        });
    }
};
