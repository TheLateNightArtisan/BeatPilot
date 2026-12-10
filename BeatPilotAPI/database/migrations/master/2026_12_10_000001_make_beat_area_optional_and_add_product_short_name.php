<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->table('parties', function (Blueprint $table) {
            $table->char('area_id', 36)->nullable()->change();
        });

        Schema::connection('master')->table('products', function (Blueprint $table) {
            if (!Schema::connection('master')->hasColumn('products', 'short_name')) {
                $table->string('short_name', 40)->nullable()->after('name');
            }
        });
    }

    public function down(): void
    {
        Schema::connection('master')->table('products', function (Blueprint $table) {
            if (Schema::connection('master')->hasColumn('products', 'short_name')) {
                $table->dropColumn('short_name');
            }
        });
    }
};
