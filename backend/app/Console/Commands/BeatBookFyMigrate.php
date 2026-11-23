<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use App\Services\FinancialYearService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Artisan;

class BeatBookFyMigrate extends Command
{
    protected $signature = 'beatbook:fy:migrate {db_key : Database key from fy_databases (e.g. fy_2026_27)}';

    protected $description = 'Run FY migrations against a registered financial year database';

    public function handle(FinancialYearService $fyService): int
    {
        $dbKey = $this->argument('db_key');

        $fy = FyDatabase::where('db_key', $dbKey)->first();
        if (!$fy) {
            $this->error("Financial year database with key [{$dbKey}] was not found in fy_databases.");
            return self::FAILURE;
        }

        $this->info("Switching connection 'fy' to database [{$fy->db_name}]...");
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
