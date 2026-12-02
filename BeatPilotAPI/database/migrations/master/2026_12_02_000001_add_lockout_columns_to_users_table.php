<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        if (Schema::connection('master')->hasTable('users')) {
            Schema::connection('master')->table('users', function (Blueprint $table) {
                if (!Schema::connection('master')->hasColumn('users', 'failed_login_attempts')) {
                    $table->unsignedTinyInteger('failed_login_attempts')->default(0)->after('is_active');
                }
                if (!Schema::connection('master')->hasColumn('users', 'lockout_count')) {
                    $table->unsignedTinyInteger('lockout_count')->default(0)->after('failed_login_attempts');
                }
                if (!Schema::connection('master')->hasColumn('users', 'locked_until')) {
                    $table->dateTime('locked_until', 6)->nullable()->after('lockout_count');
                }
                if (!Schema::connection('master')->hasColumn('users', 'last_failed_login_at')) {
                    $table->dateTime('last_failed_login_at', 6)->nullable()->after('locked_until');
                }
            });
        }
    }

    public function down(): void
    {
        if (Schema::connection('master')->hasTable('users')) {
            Schema::connection('master')->table('users', function (Blueprint $table) {
                $cols = array_filter([
                    Schema::connection('master')->hasColumn('users', 'failed_login_attempts') ? 'failed_login_attempts' : null,
                    Schema::connection('master')->hasColumn('users', 'lockout_count') ? 'lockout_count' : null,
                    Schema::connection('master')->hasColumn('users', 'locked_until') ? 'locked_until' : null,
                    Schema::connection('master')->hasColumn('users', 'last_failed_login_at') ? 'last_failed_login_at' : null,
                ]);
                if (!empty($cols)) {
                    $table->dropColumn($cols);
                }
            });
        }
    }
};
