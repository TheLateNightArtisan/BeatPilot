<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use App\Services\FinancialYearService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Artisan;

class BeatBookFyMigrate extends Command
{
    protected $signature = 'beatpilot:fy:migrate {db_key? : Database key from fy_databases (e.g. fy_2026_27)} {--all : Migrate all registered FY databases}';
    protected $aliases = ['beatbook:fy:migrate'];

    protected $description = 'Run FY migrations against registered financial year database(s)';

    public function handle(FinancialYearService $fyService): int
    {
        $migrateAll = $this->option('all');
        $dbKey = $this->argument('db_key');

        if ($migrateAll) {
            $fyDatabases = FyDatabase::all();
            if ($fyDatabases->isEmpty()) {
                $this->warn('No financial year databases found in fy_databases table.');
                return self::SUCCESS;
            }

            $hasErrors = false;
            foreach ($fyDatabases as $fy) {
                $this->info("Migrating FY database [{$fy->db_name}] ({$fy->fy_code})...");
                $fyService->switchToDatabase($fy->db_name);
                $code = Artisan::call('migrate', [
                    '--database' => 'fy',
                    '--path' => 'database/migrations/fy',
                    '--force' => true,
                ], $this->output);

                if ($code !== 0) {
                    $hasErrors = true;
                    $this->error("Failed to migrate FY database [{$fy->db_name}].");
                }
            }

            return $hasErrors ? self::FAILURE : self::SUCCESS;
        }

        // Single database resolution
        $fy = null;
        if ($dbKey) {
            $fy = FyDatabase::where('db_key', $dbKey)->first();
            if (!$fy) {
                $this->error("Financial year database with key [{$dbKey}] was not found in fy_databases.");
                return self::FAILURE;
            }
        } else {
            // Default to currently open active FY database
            $fy = FyDatabase::where('status', 'open')->first();
            if (!$fy) {
                $this->error("No active/open financial year database found. Provide a db_key or use --all.");
                return self::FAILURE;
            }
        }

        $this->info("Switching connection 'fy' to database [{$fy->db_name}] ({$fy->fy_code})...");
        $fyService->switchToDatabase($fy->db_name);

        $this->info("Running FY migrations on [{$fy->db_name}]...");
        $exitCode = Artisan::call('migrate', [
            '--database' => 'fy',
            '--path' => 'database/migrations/fy',
            '--force' => true,
        ], $this->output);

        if ($exitCode === 0) {
            $this->info("FY migrations completed successfully for [{$fy->db_name}].");
            return self::SUCCESS;
        }

        $this->error("FY migrations encountered errors for [{$fy->db_name}].");
        return self::FAILURE;
    }
}
