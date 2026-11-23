<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('fy_databases', function (Blueprint $table) {
            $table->id();
            $table->string('fy_code', 7);
            $table->string('db_key', 40)->unique();
            $table->string('db_name', 64);
            $table->date('start_date');
            $table->date('end_date');
            $table->enum('status', ['upcoming', 'open', 'grace', 'readonly', 'archived']);
            $table->dateTime('writable_until')->nullable();
            $table->integer('approx_size_mb')->nullable();
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);

            $table->index(['start_date', 'end_date']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('fy_databases');
    }
};
