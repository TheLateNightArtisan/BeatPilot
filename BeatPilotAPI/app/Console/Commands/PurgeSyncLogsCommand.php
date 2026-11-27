<?php

namespace App\Console\Commands;

use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class PurgeSyncLogsCommand extends Command
{
    protected $signature = 'beatpilot:purge-sync-logs
                            {--days=14 : Days of logs to retain}';

    protected $aliases = ['beatbook:purge-sync-logs'];

    protected $description = 'Prunes sync logs older than the retention period (default 14 days)';

    public function handle(): int
    {
        $days = (int) $this->option('days');
        $cutoff = Carbon::now('UTC')->subDays($days);

        $this->info("Purging sync logs created before [{$cutoff->toDateTimeString()}]...");

        $deleted = DB::connection('master')->table('sync_logs')
            ->where('created_at', '<', $cutoff)
            ->delete();

        $this->info("Purged {$deleted} expired sync log entries.");
        return self::SUCCESS;
    }
}
