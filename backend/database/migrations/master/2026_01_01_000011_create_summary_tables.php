<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    protected $connection = 'master';

    public function up(): void
    {
        Schema::create('summary_product_daily', function (Blueprint $table) {
            $table->char('tenant_id', 36);
            $table->date('summary_date');
            $table->char('product_id', 36);
            $table->unsignedInteger('bookings')->default(0);
            $table->unsignedInteger('qty')->default(0);

            $table->primary(['tenant_id', 'summary_date', 'product_id']);
        });

        Schema::create('summary_beat_daily', function (Blueprint $table) {
            $table->char('tenant_id', 36);
            $table->date('summary_date');
            $table->char('beat_id', 36);
            $table->unsignedInteger('bookings')->default(0);
            $table->unsignedInteger('qty')->default(0);
            $table->unsignedInteger('cancelled')->default(0);

            $table->primary(['tenant_id', 'summary_date', 'beat_id']);
        });

        Schema::create('summary_user_daily', function (Blueprint $table) {
            $table->char('tenant_id', 36);
            $table->date('summary_date');
            $table->char('user_id', 36);
            $table->unsignedInteger('bookings')->default(0);
            $table->unsignedInteger('qty')->default(0);
            $table->unsignedInteger('cancelled')->default(0);

            $table->primary(['tenant_id', 'summary_date', 'user_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('summary_user_daily');
        Schema::dropIfExists('summary_beat_daily');
        Schema::dropIfExists('summary_product_daily');
    }
};
