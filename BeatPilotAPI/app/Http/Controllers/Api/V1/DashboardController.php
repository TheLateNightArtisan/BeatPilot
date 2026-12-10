<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\FyDatabase;
use App\Models\Product;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
    public function __construct(
        protected FinancialYearService $fyService
    ) {}
    /**
     * GET /api/v1/dashboard/summary
     */
    public function summary(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Executives do not have access to the dashboard.',
            ], 403);
        }

        $tenantId = $user->isSuperAdmin() || $user->isAdmin()
            ? $request->input('tenant_id')
            : $user->tenant_id;

        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $today = Carbon::now($tz)->toDateString();

        $beatQuery = DB::connection('master')->table('summary_beat_daily')
            ->where('summary_date', $today);
        $userQuery = DB::connection('master')->table('summary_user_daily')
            ->where('summary_date', $today);

        if ($tenantId) {
            $beatQuery->where('tenant_id', $tenantId);
            $userQuery->where('tenant_id', $tenantId);
        }

        $todayBookings = (int) $userQuery->sum('bookings');
        $todayCancelled = (int) $userQuery->sum('cancelled');
        $todayQty = (int) $userQuery->sum('qty');
        $activeExecutives = (int) $userQuery->where('bookings', '>', 0)->distinct()->count('user_id');

        // Check pending/failed syncs from sync_logs today
        $syncQuery = DB::connection('master')->table('sync_logs')
            ->where('created_at', '>=', Carbon::now('UTC')->startOfDay())
            ->where('result', 'rejected');
        if ($tenantId) {
            $syncQuery->where('tenant_id', $tenantId);
        }
        $pendingSyncs = (int) $syncQuery->count();

        return response()->json([
            'status' => 'success',
            'data' => [
                'summary_date' => $today,
                'today_bookings' => $todayBookings,
                'today_cancelled' => $todayCancelled,
                'today_qty' => $todayQty,
                'active_executives' => $activeExecutives,
                'pending_syncs' => $pendingSyncs,
            ],
        ]);
    }

    /**
     * GET /api/v1/dashboard/top-products
     */
    public function topProducts(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Executives do not have access to the dashboard.',
            ], 403);
        }

        $tenantId = $user->isSuperAdmin() || $user->isAdmin()
            ? $request->input('tenant_id')
            : $user->tenant_id;

        $period = $request->input('period', 'day');
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $now = Carbon::now($tz);

        $startDate = match ($period) {
            'week' => $now->copy()->subDays(7)->toDateString(),
            'month' => $now->copy()->subDays(30)->toDateString(),
            default => $now->toDateString(),
        };

        $query = DB::connection('master')->table('summary_product_daily as s')
            ->join('products as p', 'p.id', '=', 's.product_id')
            ->where('s.summary_date', '>=', $startDate)
            ->select([
                'p.id',
                'p.name',
                'p.unit',
                DB::raw('SUM(s.bookings) as booking_count'),
                DB::raw('SUM(s.qty) as total_qty'),
            ])
            ->groupBy('p.id', 'p.name', 'p.unit')
            ->orderByDesc('total_qty')
            ->limit(10);

        if ($tenantId) {
            $query->where('s.tenant_id', $tenantId);
        }

        $items = $query->get()->map(fn ($row) => [
            'id' => $row->id,
            'name' => $row->name,
            'unit' => $row->unit,
            'booking_count' => (int) $row->booking_count,
            'total_qty' => (int) $row->total_qty,
        ]);

        return response()->json([
            'status' => 'success',
            'data' => $items,
        ]);
    }

    /**
     * Unified home screen analytics for Admin, Manager, and Executive (scoped by role & tenant).
     * GET /api/v1/dashboard/overview?period=day|week|month
     */
    public function overview(Request $request): JsonResponse
    {
        $user = $request->user();
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $now = Carbon::now($tz);
        $today = $now->toDateString();
        $weekStart = $now->copy()->subDays(6)->toDateString();
        $monthStart = $now->copy()->startOfMonth()->toDateString();

        $period = $request->query('period', 'week');
        if (!in_array($period, ['day', 'week', 'month'], true)) {
            $period = 'week';
        }

        $tenantId = $user->isSuperAdmin()
            ? ($request->query('tenant_id') ?: $user->tenant_id)
            : $user->tenant_id;

        $executiveId = $user->isExecutive() ? $user->id : $request->query('executive_id');

        $fyAvailable = false;
        try {
            $this->fyService->resolveForDate($today);
            $fyAvailable = true;
        } catch (\Throwable) {
            $fallbackFy = FyDatabase::where('status', 'open')->orderByDesc('end_date')->first()
                ?? FyDatabase::orderByDesc('end_date')->first();
            if ($fallbackFy) {
                try {
                    $this->fyService->switchToDatabase($fallbackFy->db_name);
                    $fyAvailable = true;
                } catch (\Throwable) {
                    $fyAvailable = false;
                }
            }
        }

        $baseBookings = function () use ($tenantId, $executiveId) {
            $q = DB::connection('fy')->table('bookings');
            if (!empty($tenantId)) {
                $q->where('tenant_id', BinaryUuid::uuidToBinary($tenantId));
            }
            if (!empty($executiveId)) {
                $q->where('executive_id', BinaryUuid::uuidToBinary($executiveId));
            }
            return $q;
        };

        $chartPoints = $this->emptyChartBuckets($period, $now);

        if (!$fyAvailable) {
            return response()->json([
                'status' => 'success',
                'data' => [
                    'period' => $period,
                    'summary_date' => $today,
                    'summary' => [
                        'today_orders' => 0,
                        'today_units' => 0,
                        'today_cancelled' => 0,
                        'week_orders' => 0,
                        'week_units' => 0,
                        'month_orders' => 0,
                        'month_units' => 0,
                        'active_executives' => 0,
                        'pending_syncs' => 0,
                    ],
                    'chart' => $chartPoints,
                    'today_orders' => [],
                    'top_products' => [],
                    'top_retailers' => [],
                ],
            ]);
        }

        // Summary metrics across Today, Week (7 days), Month (current calendar month)
        $todayStats = $baseBookings()
            ->where('booking_date', $today)
            ->selectRaw("
                SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) as active_orders,
                SUM(CASE WHEN status = 'active' THEN total_qty ELSE 0 END) as active_units,
                SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END) as cancelled_orders
            ")
            ->first();

        $weekStats = $baseBookings()
            ->where('status', 'active')
            ->whereBetween('booking_date', [$weekStart, $today])
            ->selectRaw('COUNT(*) as orders, COALESCE(SUM(total_qty), 0) as units')
            ->first();

        $monthStats = $baseBookings()
            ->where('status', 'active')
            ->whereBetween('booking_date', [$monthStart, $today])
            ->selectRaw('COUNT(*) as orders, COALESCE(SUM(total_qty), 0) as units')
            ->first();

        $activeExecs = 0;
        if (!$user->isExecutive()) {
            $activeExecs = (int) $baseBookings()
                ->where('status', 'active')
                ->where('booking_date', $today)
                ->distinct()
                ->count('executive_id');
        }

        $syncQuery = DB::connection('master')->table('sync_logs')
            ->where('created_at', '>=', Carbon::now('UTC')->startOfDay())
            ->where('result', 'rejected');
        if (!empty($tenantId)) {
            $syncQuery->where('tenant_id', $tenantId);
        }
        $pendingSyncs = (int) $syncQuery->count();

        // Period start date for chart, top items, and top retailers
        $periodStart = match ($period) {
            'day' => $today,
            'month' => $monthStart,
            default => $weekStart,
        };

        // Build Chart Series
        $chartRows = $baseBookings()
            ->where('status', 'active')
            ->whereBetween('booking_date', [$periodStart, $today])
            ->select(['booking_date', 'created_at', 'total_qty'])
            ->get();

        $chartPoints = $this->populateChartBuckets($period, $now, $chartRows, $tz);

        // Today's Orders List (latest 8 active/non-cancelled orders)
        $todayOrders = $baseBookings()
            ->where('booking_date', $today)
            ->where('status', '!=', 'cancelled')
            ->orderByDesc('created_at')
            ->limit(8)
            ->get()
            ->map(fn ($b) => [
                'id' => BinaryUuid::binaryToUuid($b->id),
                'booking_no' => $b->booking_no,
                'booking_date' => $b->booking_date,
                'party_name' => $b->party_name,
                'beat_name' => $b->beat_name,
                'area_name' => $b->area_name,
                'status' => $b->status,
                'item_count' => (int) $b->item_count,
                'total_qty' => (int) $b->total_qty,
                'total_loose_qty' => (int) ($b->total_loose_qty ?? 0),
                'collection_amount' => (float) ($b->collection_amount ?? 0),
                'remarks' => $b->remarks,
                'created_at' => $b->created_at,
            ])
            ->values();

        // Top Ordered Products (selected period)
        $topProductsQuery = DB::connection('fy')->table('booking_items as bi')
            ->join('bookings as b', 'b.id', '=', 'bi.booking_id')
            ->where('b.status', 'active')
            ->whereBetween('b.booking_date', [$periodStart, $today]);
        if (!empty($tenantId)) {
            $topProductsQuery->where('b.tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }
        if (!empty($executiveId)) {
            $topProductsQuery->where('b.executive_id', BinaryUuid::uuidToBinary($executiveId));
        }

        $topProducts = $topProductsQuery
            ->select([
                'bi.product_id',
                'bi.product_name_snapshot',
                'bi.unit_snapshot',
                DB::raw('COUNT(DISTINCT bi.booking_id) as booking_count'),
                DB::raw('SUM(bi.quantity) as total_qty'),
            ])
            ->groupBy('bi.product_id', 'bi.product_name_snapshot', 'bi.unit_snapshot')
            ->orderByDesc('total_qty')
            ->limit(5)
            ->get()
            ->map(fn ($row) => [
                'id' => BinaryUuid::binaryToUuid($row->product_id),
                'name' => $row->product_name_snapshot,
                'unit' => $row->unit_snapshot ?? 'Unit',
                'booking_count' => (int) $row->booking_count,
                'total_qty' => (int) $row->total_qty,
            ])
            ->values();

        // Top Retailers / Parties (selected period)
        $topRetailers = $baseBookings()
            ->where('status', 'active')
            ->whereBetween('booking_date', [$periodStart, $today])
            ->select([
                'party_id',
                'party_name',
                'beat_name',
                DB::raw('COUNT(*) as booking_count'),
                DB::raw('SUM(total_qty) as total_qty'),
            ])
            ->groupBy('party_id', 'party_name', 'beat_name')
            ->orderByDesc('total_qty')
            ->limit(5)
            ->get()
            ->map(fn ($row) => [
                'party_id' => BinaryUuid::binaryToUuid($row->party_id),
                'party_name' => $row->party_name,
                'beat_name' => $row->beat_name,
                'booking_count' => (int) $row->booking_count,
                'total_qty' => (int) $row->total_qty,
            ])
            ->values();

        return response()->json([
            'status' => 'success',
            'data' => [
                'period' => $period,
                'summary_date' => $today,
                'summary' => [
                    'today_orders' => (int) ($todayStats->active_orders ?? 0),
                    'today_units' => (int) ($todayStats->active_units ?? 0),
                    'today_cancelled' => (int) ($todayStats->cancelled_orders ?? 0),
                    'week_orders' => (int) ($weekStats->orders ?? 0),
                    'week_units' => (int) ($weekStats->units ?? 0),
                    'month_orders' => (int) ($monthStats->orders ?? 0),
                    'month_units' => (int) ($monthStats->units ?? 0),
                    'active_executives' => $activeExecs,
                    'pending_syncs' => $pendingSyncs,
                ],
                'chart' => $chartPoints,
                'today_orders' => $todayOrders,
                'top_products' => $topProducts,
                'top_retailers' => $topRetailers,
            ],
        ]);
    }

    protected function emptyChartBuckets(string $period, Carbon $now): array
    {
        if ($period === 'day') {
            $slots = ['06-09', '09-12', '12-15', '15-18', '18-21', '21-24'];
            return array_map(fn ($label) => ['label' => $label, 'orders' => 0, 'units' => 0], $slots);
        }

        if ($period === 'month') {
            $daysInMonth = $now->daysInMonth;
            $buckets = [];
            for ($start = 1; $start <= $daysInMonth; $start += 7) {
                $end = min($start + 6, $daysInMonth);
                $buckets[] = ['label' => "{$start}-{$end}", 'orders' => 0, 'units' => 0];
            }
            return $buckets;
        }

        // Week: last 7 days
        $buckets = [];
        for ($i = 6; $i >= 0; $i--) {
            $d = $now->copy()->subDays($i);
            $buckets[] = [
                'key' => $d->toDateString(),
                'label' => $d->format('D'),
                'orders' => 0,
                'units' => 0,
            ];
        }
        return $buckets;
    }

    protected function populateChartBuckets(string $period, Carbon $now, $rows, string $tz): array
    {
        $buckets = $this->emptyChartBuckets($period, $now);

        if ($period === 'day') {
            foreach ($rows as $row) {
                $hour = $row->created_at
                    ? Carbon::parse($row->created_at, 'UTC')->setTimezone($tz)->hour
                    : 12;
                $slotIdx = match (true) {
                    $hour < 9 => 0,
                    $hour < 12 => 1,
                    $hour < 15 => 2,
                    $hour < 18 => 3,
                    $hour < 21 => 4,
                    default => 5,
                };
                $buckets[$slotIdx]['orders'] += 1;
                $buckets[$slotIdx]['units'] += (int) $row->total_qty;
            }
            return $buckets;
        }

        if ($period === 'month') {
            foreach ($rows as $row) {
                $dayNum = (int) Carbon::parse($row->booking_date)->day;
                $idx = min((int) floor(($dayNum - 1) / 7), count($buckets) - 1);
                $buckets[$idx]['orders'] += 1;
                $buckets[$idx]['units'] += (int) $row->total_qty;
            }
            return $buckets;
        }

        // Week
        $indexByDate = [];
        foreach ($buckets as $idx => $b) {
            $indexByDate[$b['key']] = $idx;
        }
        foreach ($rows as $row) {
            $dateStr = Carbon::parse($row->booking_date)->toDateString();
            if (isset($indexByDate[$dateStr])) {
                $i = $indexByDate[$dateStr];
                $buckets[$i]['orders'] += 1;
                $buckets[$i]['units'] += (int) $row->total_qty;
            }
        }
        return array_map(fn ($b) => [
            'label' => $b['label'],
            'orders' => $b['orders'],
            'units' => $b['units'],
        ], $buckets);
    }
}
