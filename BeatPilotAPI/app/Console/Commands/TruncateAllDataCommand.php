<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use App\Models\Tenant;
use App\Services\FinancialYearService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

class TruncateAllDataCommand extends Command
{
    protected $signature = 'beatpilot:truncate-all
                            {--force : Force truncate without interactive confirmation}
                            {--keep-users : Preserve users, tenants, FY routing, devices, and settings, and bump data_epoch}
                            {--force-logout : With --keep-users, also revoke active personal_access_tokens}
                            {--create-admin : Interactively launch admin account creation after truncation}
                            {--with-tenant : Create a default active vendor tenant}';

    protected $aliases = ['beatpilot:db:truncate', 'beatbook:truncate-all'];

    protected $description = 'Safely truncate all data from Master and Financial Year databases and re-seed essential FY routing';

    public function handle(FinancialYearService $fyService): int
    {
        $this->alert('⚠️  BEATPILOT COMPLETE DATABASE PURGE / TRUNCATE');
        $this->warn('This operation will PERMANENTLY TRUNCATE all business data:');
        $this->line(' • Bookings, Line Items & Order Events (All FY databases)');
        $this->line(' • Products, Catalog & Price Histories');
        $this->line(' • Parties, Beats & Geographical Areas');
        $this->line(' • Users, Device Registrations & Push Tokens');
        $this->line(' • Personal Access Tokens & Active Sessions');
        $this->line(' • Audit Logs, Sync Logs & Aggregated Daily Summaries');
        $this->line(' (Database schemas and migrations will be strictly preserved)');
        $this->newLine();

        if (!$this->option('force')) {
            if (!$this->confirm('Are you ABSOLUTELY SURE you want to truncate all data across all tables?', false)) {
                $this->info('Operation cancelled. No tables were modified.');
                return self::SUCCESS;
            }
        }

        $this->info('Starting database truncation...');

        $keepUsers = (bool) $this->option('keep-users');
        $masterTables = [
            'sync_logs',
            'audit_logs',
            'notification_reads',
            'notifications',
            'summary_beat_daily',
            'summary_product_daily',
            'summary_user_daily',
            'product_name_history',
            'products',
            'parties',
            'areas',
            'beats',
            'cache',
            'cache_locks',
            'jobs',
            'failed_jobs',
            'job_batches',
            'sessions',
        ];

        if (!$keepUsers || $this->option('force-logout')) {
            array_unshift($masterTables, 'personal_access_tokens');
        }
        if (!$keepUsers) {
            $masterTables = array_merge($masterTables, ['devices', 'users', 'tenants', 'fy_databases', 'settings']);
        }

        $this->info('Truncating Master database tables...');
        DB::connection('master')->statement('SET FOREIGN_KEY_CHECKS=0;');

        foreach ($masterTables as $table) {
            try {
                if (Schema::connection('master')->hasTable($table)) {
                    DB::connection('master')->table($table)->truncate();
                    $this->line("  ✓ Truncated master.{$table}");
                }
            } catch (\Throwable $e) {
                $this->warn("  ⚠ Could not truncate master.{$table}: {$e->getMessage()}");
            }
        }

        DB::connection('master')->statement('SET FOREIGN_KEY_CHECKS=1;');

        // 2. Re-seed Essential FY Databases Routing (or bump tenant data_epoch if keeping users/tenants)
        if ($keepUsers) {
            Tenant::bumpAllEpochs();
            if ($this->option('force-logout')) {
                foreach (Tenant::all() as $t) {
                    $t->forceLogoutAllUsers();
                }
            }
            $this->info('✓ Preserved users, tenants & FY routing; bumped tenant data_epoch cleanly.');
        } else {
            $this->info('Re-seeding essential financial year routing...');
            Artisan::call('db:seed', [
                '--class' => 'ProductionSeeder',
                '--force' => true,
            ]);
            $this->line('  ✓ ProductionSeeder executed (2026-27 active FY restored)');
        }

        // 3. Truncate Financial Year Databases
        $fyDatabases = array_unique(array_filter([
            config('database.connections.fy.database'),
            env('FY_DB_DATABASE', 'beatbook_fy_2026_27'),
            env('FY_DB_NAME_2026_27', 'beatbook_fy_2026_27'),
            env('FY_DB_NAME_2027_28', 'beatbook_fy_2027_28'),
        ]));

        $fyTables = [
            'booking_items',
            'booking_events',
            'bookings',
            'sync_operations',
            'booking_counters',
        ];

        foreach ($fyDatabases as $dbName) {
            if (empty($dbName)) {
                continue;
            }

            try {
                $this->info("Truncating FY database [{$dbName}]...");
                $fyService->switchToDatabase($dbName);
                DB::connection('fy')->statement('SET FOREIGN_KEY_CHECKS=0;');

                foreach ($fyTables as $table) {
                    if (Schema::connection('fy')->hasTable($table)) {
                        DB::connection('fy')->table($table)->truncate();
                        $this->line("  ✓ Truncated {$dbName}.{$table}");
                    }
                }

                DB::connection('fy')->statement('SET FOREIGN_KEY_CHECKS=1;');
            } catch (\Throwable $e) {
                $this->warn("  ⚠ Could not truncate FY database [{$dbName}]: {$e->getMessage()}");
            }
        }

        // 4. Create Default Vendor Tenant if requested
        $tenantId = null;
        if (!$keepUsers && ($this->option('with-tenant') || (!$this->option('force') && $this->confirm('Create a default active Vendor/Tenant for this organization?', true)))) {
            $tenant = Tenant::create([
                'id' => (string) Str::uuid(),
                'code' => 'VND01',
                'name' => 'Main Distribution',
                'contact_name' => 'Administrator',
                'phone' => '+91 99999 99999',
                'email' => 'admin@beatpilot.local',
                'status' => 'active',
            ]);
            $tenantId = $tenant->id;
            $this->info("✓ Default Vendor Tenant [{$tenant->name}] created ({$tenant->code}).");
        }

        $this->newLine();
        $this->info('=====================================================');
        $this->info('🎉 All tables have been successfully truncated!');
        $this->info('=====================================================');

        // 5. Admin Account Creation
        if (!$keepUsers && ($this->option('create-admin') || (!$this->option('force') && $this->confirm('Would you like to create a new Administrator user now?', true)))) {
            $this->call('beatpilot:create-admin', array_filter([
                '--tenant-id' => $tenantId,
            ]));
        } elseif (!$keepUsers) {
            $this->info('To create your new administrator, run:');
            $this->comment('php artisan beatpilot:create-admin');
        }

        return self::SUCCESS;
    }
}
