<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->table('tenants', function (Blueprint $table) {
            if (!Schema::connection('master')->hasColumn('tenants', 'force_logout_at')) {
                $table->dateTime('force_logout_at', 6)->nullable()->after('status');
            }
            if (!Schema::connection('master')->hasColumn('tenants', 'data_epoch')) {
                $table->unsignedInteger('data_epoch')->default(1)->after('force_logout_at');
            }
        });

        Schema::connection('master')->table('users', function (Blueprint $table) {
            if (!Schema::connection('master')->hasColumn('users', 'force_logout_at')) {
                $table->dateTime('force_logout_at', 6)->nullable()->after('is_active');
            }
            if (!Schema::connection('master')->hasColumn('users', 'deactivated_at')) {
                $table->dateTime('deactivated_at', 6)->nullable()->after('force_logout_at');
            }
        });
    }

    public function down(): void
    {
        Schema::connection('master')->table('tenants', function (Blueprint $table) {
            foreach (['force_logout_at', 'data_epoch'] as $col) {
                if (Schema::connection('master')->hasColumn('tenants', $col)) {
                    $table->dropColumn($col);
                }
            }
        });

        Schema::connection('master')->table('users', function (Blueprint $table) {
            foreach (['force_logout_at', 'deactivated_at'] as $col) {
                if (Schema::connection('master')->hasColumn('users', $col)) {
                    $table->dropColumn($col);
                }
            }
        });
    }
};
