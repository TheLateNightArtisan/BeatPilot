<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        $conn = DB::connection('fy');
        if (!Schema::connection('fy')->hasTable('bookings')) {
            return;
        }

        if ($conn->getDriverName() === 'mysql') {
            $conn->statement("ALTER TABLE bookings MODIFY COLUMN status ENUM('active', 'quarantined', 'cancelled') NOT NULL DEFAULT 'active'");
        }
    }

    public function down(): void
    {
        $conn = DB::connection('fy');
        if ($conn->getDriverName() === 'mysql' && Schema::connection('fy')->hasTable('bookings')) {
            $conn->table('bookings')->where('status', 'quarantined')->update(['status' => 'cancelled']);
            $conn->statement("ALTER TABLE bookings MODIFY COLUMN status ENUM('active', 'cancelled') NOT NULL DEFAULT 'active'");
        }
    }
};
