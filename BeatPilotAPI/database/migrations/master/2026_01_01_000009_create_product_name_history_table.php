<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('product_name_history', function (Blueprint $table) {
            $table->id();
            $table->char('tenant_id', 36);
            $table->char('product_id', 36);
            $table->string('old_name', 150);
            $table->string('new_name', 150);
            $table->char('changed_by', 36)->nullable();
            $table->dateTime('changed_at', 6);

            $table->index(['tenant_id', 'product_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('product_name_history');
    }
};
