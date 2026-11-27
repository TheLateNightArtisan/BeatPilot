<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class DbSizeCheckCommand extends Command
{
    protected $signature = 'beatpilot:db-size-check';
    protected $aliases = ['beatbook:db-size-check'];

    protected $description = 'Monitors sizes of master and financial year databases';

    public function handle(): int
    {
        $databases = ['beatbook_master'];
        $fyDbs = FyDatabase::pluck('db_name')->all();
        $databases = array_unique(array_merge($databases, $fyDbs));

        $results = [];

        foreach ($databases as $dbName) {
            $data = DB::select("
                SELECT
                    table_schema AS `database`,
                    ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS `size_mb`,
                    SUM(table_rows) AS `rows`,
                    COUNT(table_name) AS `tables`
                FROM information_schema.tables
                WHERE table_schema = ?
                GROUP BY table_schema
            ", [$dbName]);

            if (!empty($data)) {
                $row = $data[0];
                $results[] = [
                    'database' => $row->database,
                    'size_mb' => (float) $row->size_mb,
                    'rows' => (int) $row->rows,
                    'tables' => (int) $row->tables,
                ];
            } else {
                $results[] = [
                    'database' => $dbName,
                    'size_mb' => 0.0,
                    'rows' => 0,
                    'tables' => 0,
                ];
            }
        }

        $this->table(['Database', 'Size (MB)', 'Estimated Rows', 'Tables'], $results);

        // Store snapshot in settings table
        DB::connection('master')->table('settings')->updateOrInsert(
            ['key' => 'system.db_sizes'],
            ['value' => json_encode([
                'checked_at' => Carbon::now('UTC')->toISOString(),
                'databases' => $results,
            ])]
        );

        $this->info('Database size check recorded in system settings.');
        return self::SUCCESS;
    }
}
