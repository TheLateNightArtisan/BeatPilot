<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::connection('master')->create('feature_definitions', function (Blueprint $table) {
            $table->string('key', 64)->primary();
            $table->string('name', 120);
            $table->text('description')->nullable();
            $table->string('category', 60)->default('general');
            $table->boolean('is_global_default')->default(false);
            $table->boolean('is_active')->default(true);
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);
        });

        Schema::connection('master')->create('tenant_feature_flags', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->string('feature_key', 64);
            $table->boolean('is_enabled')->default(false);
            $table->char('enabled_by', 36)->nullable();
            $table->dateTime('enabled_at', 6)->nullable();
            $table->char('disabled_by', 36)->nullable();
            $table->dateTime('disabled_at', 6)->nullable();
            $table->char('source_request_id', 36)->nullable();
            $table->text('notes')->nullable();
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);

            $table->unique(['tenant_id', 'feature_key'], 'tenant_feature_flags_unique');
            $table->index(['tenant_id', 'is_enabled']);
            $table->index('feature_key');
        });

        Schema::connection('master')->create('vendor_feature_requests', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->char('requested_by', 36);
            $table->string('feature_key', 64);
            $table->string('title', 150);
            $table->text('description')->nullable();
            $table->text('business_justification')->nullable();
            $table->string('status', 24)->default('pending'); // pending, approved, rejected, cancelled
            $table->char('reviewed_by', 36)->nullable();
            $table->dateTime('reviewed_at', 6)->nullable();
            $table->text('review_notes')->nullable();
            $table->dateTime('created_at', 6);
            $table->dateTime('updated_at', 6);

            $table->index(['tenant_id', 'status']);
            $table->index(['feature_key', 'status']);
            $table->index(['tenant_id', 'feature_key']);
        });

        Schema::connection('master')->create('feature_audit_logs', function (Blueprint $table) {
            $table->char('id', 36)->primary();
            $table->char('tenant_id', 36);
            $table->string('feature_key', 64);
            $table->char('request_id', 36)->nullable();
            $table->char('actor_id', 36)->nullable();
            $table->string('action', 60); // requested, approved, rejected, activated, deactivated, cancelled
            $table->json('before_state')->nullable();
            $table->json('after_state')->nullable();
            $table->string('ip', 45)->nullable();
            $table->dateTime('created_at', 6);

            $table->index(['tenant_id', 'feature_key']);
            $table->index(['tenant_id', 'created_at']);
            $table->index('request_id');
        });
    }

    public function down(): void
    {
        Schema::connection('master')->dropIfExists('feature_audit_logs');
        Schema::connection('master')->dropIfExists('vendor_feature_requests');
        Schema::connection('master')->dropIfExists('tenant_feature_flags');
        Schema::connection('master')->dropIfExists('feature_definitions');
    }
};
