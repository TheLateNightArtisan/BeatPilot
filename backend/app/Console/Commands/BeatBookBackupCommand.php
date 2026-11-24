<?php

namespace App\Console\Commands;

use App\Models\FyDatabase;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\File;

class BeatBookBackupCommand extends Command
{
    protected $signature = 'beatpilot:backup
                            {--db=all : Target databases (all, master, or fy code e.g. 2026-27)}
                            {--keep=7 : Number of days to retain backups}';

    protected $aliases = ['beatbook:backup'];

    protected $description = 'Creates compressed, verified mysqldump backups for master and FY databases';

    public function handle(): int
    {
        $target = $this->option('db');
        $keepDays = (int) $this->option('keep');

        $backupDir = storage_path('app/backups');
        if (!File::exists($backupDir)) {
            File::makeDirectory($backupDir, 0700, true);
        } else {
            @chmod($backupDir, 0700);
        }

        $databases = [];
        if ($target === 'all' || $target === 'master') {
            $databases[] = config('database.connections.master.database', 'beatbook_master');
        }

        if ($target === 'all') {
            $fyDbs = FyDatabase::whereIn('status', ['open', 'grace', 'readonly'])->pluck('db_name')->all();
            $databases = array_unique(array_merge($databases, $fyDbs));
        } elseif ($target !== 'master') {
            $fy = FyDatabase::where('fy_code', $target)->first();
            if ($fy) {
                $databases[] = $fy->db_name;
            } else {
                $this->error("Unknown database target [{$target}].");
                return self::FAILURE;
            }
        }

        $timestamp = Carbon::now('UTC')->format('Ymd_His');
        $manifestEntries = [];

        $host = config('database.connections.master.host', '127.0.0.1');
        $username = config('database.connections.master.username', 'root');
        $password = config('database.connections.master.password', 'Admin@123');

        $this->info("Starting backup of " . count($databases) . " databases...");

        foreach ($databases as $db) {
            $filename = "backup_{$db}_{$timestamp}.sql.gz";
            $filepath = "{$backupDir}/{$filename}";

            // Pass password safely via environment variable to avoid process listing exposure (CWE-214)
            $env = array_merge($_ENV, [
                'MYSQL_PWD' => (string) $password,
            ]);

            $cmd = sprintf(
                'mysqldump -h %s -u %s --single-transaction --routines --triggers --no-tablespaces %s 2>/dev/null | gzip > %s',
                escapeshellarg($host),
                escapeshellarg($username),
                escapeshellarg($db),
                escapeshellarg($filepath)
            );

            $process = proc_open($cmd, [
                0 => ['pipe', 'r'],
                1 => ['pipe', 'w'],
                2 => ['pipe', 'w'],
            ], $pipes, null, $env);

            $exitCode = 1;
            if (is_resource($process)) {
                fclose($pipes[0]);
                fclose($pipes[1]);
                fclose($pipes[2]);
                $exitCode = proc_close($process);
            }

            if ($exitCode === 0 && File::exists($filepath) && File::size($filepath) > 0) {
                $sizeMb = round(File::size($filepath) / 1024 / 1024, 3);
                $sha256 = hash_file('sha256', $filepath);

                $manifestEntries[] = [
                    'database' => $db,
                    'file' => $filename,
                    'size_mb' => $sizeMb,
                    'sha256' => $sha256,
                    'status' => 'success',
                ];

                $this->line("✓ Backed up [{$db}] -> {$filename} ({$sizeMb} MB)");
            } else {
                $manifestEntries[] = [
                    'database' => $db,
                    'file' => $filename,
                    'status' => 'failed',
                ];
                $this->error("✗ Failed to back up [{$db}].");
            }
        }

        // Save manifest
        $manifestPath = "{$backupDir}/manifest_{$timestamp}.json";
        File::put($manifestPath, json_encode([
            'timestamp' => $timestamp,
            'databases' => $manifestEntries,
        ], JSON_PRETTY_PRINT));

        // Retention pruning
        $cutoff = Carbon::now('UTC')->subDays($keepDays);
        $files = File::files($backupDir);
        $prunedCount = 0;

        foreach ($files as $file) {
            if ($file->getMTime() < $cutoff->timestamp) {
                File::delete($file->getPathname());
                $prunedCount++;
            }
        }

        if ($prunedCount > 0) {
            $this->info("Pruned {$prunedCount} old backup files older than {$keepDays} days.");
        }

        $this->info("Backup procedure completed successfully. Manifest: {$manifestPath}");
        return self::SUCCESS;
    }
}
