<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('users', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36)->nullable();
            $table->enum('role', ['super_admin', 'admin', 'manager', 'executive']);
            $table->string('name', 120);
            $table->string('username', 60)->unique();
            $table->string('phone', 20)->nullable();
            $table->string('password', 255);
            $table->rememberToken();
            $table->boolean('must_change_password')->default(false);
            $table->boolean('is_active')->default(true);
            $table->dateTime('last_login_at', 6)->nullable();
            $table->char('created_by', 36)->nullable();
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);
            $table->dateTime('deleted_at', 6)->nullable();

            $table->index(['tenant_id', 'role', 'is_active']);
            $table->index('updated_at');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('users');
    }
};
