<?php

namespace App\Console\Commands;

use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class ReconcileDailySummariesCommand extends Command
{
    protected $signature = 'beatbook:summary:reconcile
                            {--date= : The date to reconcile (YYYY-MM-DD), defaults to yesterday}
                            {--tenant= : Specific tenant UUID to reconcile}';

    protected $aliases = ['beatpilot:summary:reconcile'];

    protected $description = 'Reconciles daily summary tables against raw FY booking data';

    public function handle(FinancialYearService $fyService): int
    {
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $date = $this->option('date') ?: Carbon::now($tz)->subDay()->toDateString();
        $tenantId = $this->option('tenant');

        $this->info("Reconciling daily summaries for date: [{$date}]...");

        try {
            $fy = $fyService->resolveForDate($date);
        } catch (\Throwable $e) {
            $this->warn("No financial year found for date [{$date}]: " . $e->getMessage());
            return self::SUCCESS;
        }

        $fyService->switchToDatabase($fy->db_name);

        // 1. Reconcile Beat Summaries
        $beatQuery = DB::connection('fy')->table('bookings')
            ->select([
                'tenant_id',
                'beat_id',
                DB::raw("COUNT(CASE WHEN status != 'cancelled' THEN 1 END) as bookings"),
                DB::raw("COALESCE(SUM(CASE WHEN status != 'cancelled' THEN total_qty ELSE 0 END), 0) as qty"),
                DB::raw("COUNT(CASE WHEN status = 'cancelled' THEN 1 END) as cancelled"),
            ])
            ->where('booking_date', $date)
            ->groupBy(['tenant_id', 'beat_id']);

        if ($tenantId) {
            $beatQuery->where('tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }

        $beatRows = $beatQuery->get();
        $this->info("Found " . count($beatRows) . " beat summary rows to reconcile.");

        foreach ($beatRows as $row) {
            $tUuid = BinaryUuid::binaryToUuid($row->tenant_id);
            $bUuid = BinaryUuid::binaryToUuid($row->beat_id);

            DB::connection('master')->table('summary_beat_daily')->updateOrInsert(
                ['tenant_id' => $tUuid, 'summary_date' => $date, 'beat_id' => $bUuid],
                ['bookings' => (int) $row->bookings, 'qty' => (int) $row->qty, 'cancelled' => (int) $row->cancelled]
            );
        }

        // 2. Reconcile User Summaries
        $userQuery = DB::connection('fy')->table('bookings')
            ->select([
                'tenant_id',
                'executive_id as user_id',
                DB::raw("COUNT(CASE WHEN status != 'cancelled' THEN 1 END) as bookings"),
                DB::raw("COALESCE(SUM(CASE WHEN status != 'cancelled' THEN total_qty ELSE 0 END), 0) as qty"),
                DB::raw("COUNT(CASE WHEN status = 'cancelled' THEN 1 END) as cancelled"),
            ])
            ->where('booking_date', $date)
            ->groupBy(['tenant_id', 'executive_id']);

        if ($tenantId) {
            $userQuery->where('tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }

        $userRows = $userQuery->get();
        $this->info("Found " . count($userRows) . " user summary rows to reconcile.");

        foreach ($userRows as $row) {
            $tUuid = BinaryUuid::binaryToUuid($row->tenant_id);
            $uUuid = BinaryUuid::binaryToUuid($row->user_id);

            DB::connection('master')->table('summary_user_daily')->updateOrInsert(
                ['tenant_id' => $tUuid, 'summary_date' => $date, 'user_id' => $uUuid],
                ['bookings' => (int) $row->bookings, 'qty' => (int) $row->qty, 'cancelled' => (int) $row->cancelled]
            );
        }

        // 3. Reconcile Product Summaries
        $prodQuery = DB::connection('fy')->table('bookings as b')
            ->join('booking_items as i', 'i.booking_id', '=', 'b.id')
            ->select([
                'b.tenant_id',
                'i.product_id',
                DB::raw('COUNT(DISTINCT b.id) as bookings'),
                DB::raw('COALESCE(SUM(i.quantity), 0) as qty'),
            ])
            ->where('b.booking_date', $date)
            ->where('b.status', '!=', 'cancelled')
            ->groupBy(['b.tenant_id', 'i.product_id']);

        if ($tenantId) {
            $prodQuery->where('b.tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }

        $prodRows = $prodQuery->get();
        $this->info("Found " . count($prodRows) . " product summary rows to reconcile.");

        foreach ($prodRows as $row) {
            $tUuid = BinaryUuid::binaryToUuid($row->tenant_id);
            $pUuid = BinaryUuid::binaryToUuid($row->product_id);

            DB::connection('master')->table('summary_product_daily')->updateOrInsert(
                ['tenant_id' => $tUuid, 'summary_date' => $date, 'product_id' => $pUuid],
                ['bookings' => (int) $row->bookings, 'qty' => (int) $row->qty]
            );
        }

        $this->info("Daily summary reconciliation completed successfully for [{$date}].");
        return self::SUCCESS;
    }
}
