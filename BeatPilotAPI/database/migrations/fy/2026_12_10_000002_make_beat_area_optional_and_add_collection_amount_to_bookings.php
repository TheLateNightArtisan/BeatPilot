<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'fy';

    public function up(): void
    {
        Schema::connection('fy')->table('bookings', function (Blueprint $table) {
            $table->binary('area_id', 16)->nullable()->change();
            $table->string('area_name', 150)->nullable()->change();

            if (!Schema::connection('fy')->hasColumn('bookings', 'collection_amount')) {
                $table->decimal('collection_amount', 12, 2)->default(0);
            }
        });
    }

    public function down(): void
    {
        Schema::connection('fy')->table('bookings', function (Blueprint $table) {
            if (Schema::connection('fy')->hasColumn('bookings', 'collection_amount')) {
                $table->dropColumn('collection_amount');
            }
        });
    }
};
