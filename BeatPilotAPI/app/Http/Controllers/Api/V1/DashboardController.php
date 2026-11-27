<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Product;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DashboardController extends Controller
{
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

        $todayBookings = (int) $beatQuery->sum('bookings');
        $todayCancelled = (int) $beatQuery->sum('cancelled');
        $todayQty = (int) $beatQuery->sum('qty');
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
}
