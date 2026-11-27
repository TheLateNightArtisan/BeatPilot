<?php

namespace App\Services;

use App\Models\FyDatabase;
use Carbon\Carbon;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\DB;
use RuntimeException;

class FinancialYearService
{
    /**
     * Set the active FY database connection by database name.
     */
    public function switchToDatabase(string $dbName): void
    {
        Config::set('database.connections.fy.database', $dbName);
        DB::purge('fy');
        DB::reconnect('fy');
    }

    /**
     * Set the active FY database connection by db_key.
     */
    public function switchToKey(string $dbKey): FyDatabase
    {
        $fy = FyDatabase::where('db_key', $dbKey)->first();
        if (!$fy) {
            throw new RuntimeException("Financial Year database [{$dbKey}] is not registered.");
        }

        $this->switchToDatabase($fy->db_name);
        return $fy;
    }

    /**
     * Resolve and switch the FY connection for a given booking date.
     */
    public function resolveForDate(string $bookingDate): FyDatabase
    {
        $date = Carbon::parse($bookingDate, config('app.business_timezone', 'Asia/Kolkata'))->toDateString();

        $fy = FyDatabase::where('start_date', '<=', $date)
            ->where('end_date', '>=', $date)
            ->first();

        if (!$fy) {
            throw new RuntimeException("No financial year database covers booking date: {$date}");
        }

        $this->switchToDatabase($fy->db_name);
        return $fy;
    }

    /**
     * Check if a given FY allows write operations.
     */
    public function isWritable(FyDatabase $fy): bool
    {
        if ($fy->status === 'open') {
            return true;
        }

        if ($fy->status === 'grace') {
            if (!$fy->writable_until) {
                return true;
            }
            return Carbon::now('UTC')->lessThanOrEqualTo($fy->writable_until);
        }

        return false;
    }
}
