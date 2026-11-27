<?php

namespace App\Console\Commands;

use App\Models\AuditLog;
use App\Models\FyDatabase;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class BeatBookFyClose extends Command
{
    protected $signature = 'beatpilot:fy:close
                            {fy_code : The financial year code to close, e.g. 2026-27}
                            {--force : Force close without interactive confirmation}';

    protected $aliases = ['beatbook:fy:close'];

    protected $description = 'Executes the financial year close checklist and transitions database to readonly';

    public function handle(FinancialYearService $fyService): int
    {
        $fyCode = $this->argument('fy_code');
        $this->info("Initiating close procedure for Financial Year [{$fyCode}]...");

        $fy = FyDatabase::where('fy_code', $fyCode)->first();
        if (!$fy) {
            $this->error("Financial Year [{$fyCode}] not found in registered databases.");
            return self::FAILURE;
        }

        if ($fy->status === 'readonly' || $fy->status === 'archived') {
            $this->warn("Financial Year [{$fyCode}] is already [{$fy->status}]. No action needed.");
            return self::SUCCESS;
        }

        // Step 1: Check pending or rejected syncs in sync_logs
        $pendingErrors = DB::connection('master')->table('sync_logs')
            ->where('created_at', '>=', $fy->start_date)
            ->where('created_at', '<=', Carbon::parse($fy->end_date)->addMonth())
            ->where('result', 'rejected')
            ->count();

        if ($pendingErrors > 0) {
            $this->warn("Notice: Found {$pendingErrors} rejected sync logs in this FY window.");
            if (!$this->option('force') && !$this->confirm('Continue closing this financial year anyway?')) {
                $this->info('Close procedure aborted by user.');
                return self::FAILURE;
            }
        }

        // Step 2: Switch to FY DB and calculate final statistics
        $fyService->switchToDatabase($fy->db_name);

        $totalBookings = DB::connection('fy')->table('bookings')->count();
        $activeBookings = DB::connection('fy')->table('bookings')->where('status', 'active')->count();
        $cancelledBookings = DB::connection('fy')->table('bookings')->where('status', 'cancelled')->count();
        $totalQty = (int) DB::connection('fy')->table('bookings')->where('status', 'active')->sum('total_qty');
        $totalItems = DB::connection('fy')->table('booking_items')->count();

        $this->table(['Metric', 'Count'], [
            ['Financial Year', $fyCode],
            ['Database Name', $fy->db_name],
            ['Total Bookings', $totalBookings],
            ['Active Bookings', $activeBookings],
            ['Cancelled Bookings', $cancelledBookings],
            ['Total Quantity Booked', $totalQty],
            ['Total Item Rows', $totalItems],
        ]);

        // Step 3: Transition status to readonly
        $beforeState = $fy->toArray();
        $now = Carbon::now('UTC');

        $fy->update([
            'status' => 'readonly',
            'writable_until' => $now,
            'updated_at' => $now,
        ]);

        // Step 4: Record audit log in master DB
        AuditLog::withoutTenantScope()->create([
            'tenant_id' => null,
            'user_id' => null,
            'action' => 'fy.close',
            'entity_type' => 'fy_database',
            'entity_id' => (string) $fy->id,
            'before' => $beforeState,
            'after' => $fy->fresh()->toArray(),
            'ip' => 'CLI',
            'created_at' => $now,
        ]);

        // Step 5: Update settings
        DB::connection('master')->table('settings')->updateOrInsert(
            ['key' => "fy_close.{$fyCode}"],
            ['value' => json_encode([
                'closed_at' => $now->toISOString(),
                'fy_code' => $fyCode,
                'db_name' => $fy->db_name,
                'metrics' => [
                    'total_bookings' => $totalBookings,
                    'active_bookings' => $activeBookings,
                    'cancelled_bookings' => $cancelledBookings,
                    'total_qty' => $totalQty,
                    'total_items' => $totalItems,
                ],
            ])]
        );

        $this->info("Financial Year [{$fyCode}] successfully closed and set to READONLY.");
        $this->info("Products booked in this year remain permanently locked against rename and delete in master.");
        return self::SUCCESS;
    }
}
