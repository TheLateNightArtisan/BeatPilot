<?php

namespace Tests\Feature;

use App\Models\SyncLog;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class ConsoleCommandsTest extends TestCase
{
    use DatabaseTransactions;

    protected array $connectionsToTransact = ['master', 'fy'];

    public function test_reconcile_daily_summaries_command(): void
    {
        $exitCode = Artisan::call('beatpilot:summary:reconcile', [
            '--date' => now('Asia/Kolkata')->toDateString(),
        ]);

        $this->assertEquals(0, $exitCode);

        // Verify backward compatibility alias
        $aliasExitCode = Artisan::call('beatbook:summary:reconcile', [
            '--date' => now('Asia/Kolkata')->toDateString(),
        ]);
        $this->assertEquals(0, $aliasExitCode);
    }

    public function test_purge_sync_logs_command(): void
    {
        $user = User::withoutTenantScope()->first();

        // Create an old sync log (older than 14 days)
        DB::connection('master')->table('sync_logs')->insert([
            'tenant_id' => $user->tenant_id,
            'user_id' => $user->id,
            'op_type' => 'booking.create',
            'result' => 'applied',
            'created_at' => Carbon::now('UTC')->subDays(20),
        ]);

        $exitCode = Artisan::call('beatbook:purge-sync-logs', ['--days' => 14]);
        $this->assertEquals(0, $exitCode);
    }

    public function test_db_size_check_command(): void
    {
        $exitCode = Artisan::call('beatbook:db-size-check');
        $this->assertEquals(0, $exitCode);

        $setting = DB::connection('master')->table('settings')->where('key', 'system.db_sizes')->first();
        $this->assertNotNull($setting);
        $this->assertStringContainsString('beatbook_master', $setting->value);
    }

    public function test_backup_command(): void
    {
        $exitCode = Artisan::call('beatbook:backup', ['--db' => 'master']);
        $this->assertEquals(0, $exitCode);
    }

    public function test_fy_close_command(): void
    {
        $exitCode = Artisan::call('beatbook:fy:close', [
            'fy_code' => '2026-27',
            '--force' => true,
        ]);
        $this->assertEquals(0, $exitCode);

        $fy = \App\Models\FyDatabase::where('fy_code', '2026-27')->first();
        $this->assertEquals('readonly', $fy->status);
    }
}
