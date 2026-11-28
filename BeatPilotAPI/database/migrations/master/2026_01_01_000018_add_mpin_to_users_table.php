<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        if (Schema::connection('master')->hasTable('users')) {
            Schema::connection('master')->table('users', function (Blueprint $table) {
                if (!Schema::connection('master')->hasColumn('users', 'mpin')) {
                    $table->string('mpin', 255)->nullable()->after('password');
                }
            });

            // Make password column nullable so users created by admin without passwords can login with 6-digit MPIN
            DB::connection('master')->statement("ALTER TABLE `users` MODIFY `password` VARCHAR(255) NULL");
        }
    }

    public function down(): void
    {
        if (Schema::connection('master')->hasTable('users')) {
            Schema::connection('master')->table('users', function (Blueprint $table) {
                if (Schema::connection('master')->hasColumn('users', 'mpin')) {
                    $table->dropColumn('mpin');
                }
            });
        }
    }
};
