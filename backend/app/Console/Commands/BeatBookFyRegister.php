<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use Carbon\Carbon;
use Illuminate\Console\Command;

class BeatBookFyRegister extends Command
{
    protected $signature = 'beatpilot:fy:register 
                            {fy : Financial year code (e.g. 2026-27)} 
                            {--db-key= : Database key (defaults to fy_YYYY_YY)} 
                            {--db-name= : Real MySQL database name (defaults to beatbook_fy_YYYY_YY)} 
                            {--start-date= : Start date YYYY-MM-DD} 
                            {--end-date= : End date YYYY-MM-DD} 
                            {--status=open : Status (upcoming, open, grace, readonly, archived)}';

    protected $aliases = ['beatbook:fy:register'];

    protected $description = 'Register or update a financial year database routing entry';

    public function handle(): int
    {
        $fyCode = $this->argument('fy');
        $normalizedKey = 'fy_' . str_replace('-', '_', $fyCode);
        $dbKey = $this->option('db-key') ?: $normalizedKey;
        $dbName = $this->option('db-name') ?: 'beatbook_' . $normalizedKey;

        // Auto-calculate standard Indian FY dates (April 1 to March 31) if not passed
        $parts = explode('-', $fyCode);
        $startYear = (int) $parts[0];
        $startDate = $this->option('start-date') ?: "{$startYear}-04-01";
        $endYear = $startYear + 1;
        $endDate = $this->option('end-date') ?: "{$endYear}-03-31";
        $status = $this->option('status');

        $fy = FyDatabase::updateOrCreate(
            ['db_key' => $dbKey],
            [
                'fy_code' => $fyCode,
                'db_name' => $dbName,
                'start_date' => $startDate,
                'end_date' => $endDate,
                'status' => $status,
                'writable_until' => $status === 'grace' ? Carbon::parse($endDate)->addDays(30)->endOfDay() : null,
            ]
        );

        $this->info("Financial year [{$fy->fy_code}] registered successfully with db_key [{$fy->db_key}] and database [{$fy->db_name}]. Status: {$fy->status}");
        return self::SUCCESS;
    }
}
