<?php

namespace App\Filament\Widgets;

use App\Models\FyDatabase;
use App\Models\Tenant;
use Carbon\Carbon;
use Filament\Widgets\StatsOverviewWidget as BaseWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;
use Illuminate\Support\Facades\DB;

class StatsOverviewWidget extends BaseWidget
{
    protected static ?int $sort = 1;

    protected function getStats(): array
    {
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $now = Carbon::now($tz);
        $today = $now->toDateString();

        // 7-day trend sparklines calculation from active FY database
        $bookingsSparkline = [];
        $qtySparkline = [];

        try {
            for ($i = 6; $i >= 0; $i--) {
                $dateStr = $now->copy()->subDays($i)->toDateString();
                $dayBookings = (int) DB::connection('fy')->table('bookings')
                    ->where('booking_date', $dateStr)
                    ->where('status', '!=', 'cancelled')
                    ->count();
                $dayQty = (int) DB::connection('fy')->table('bookings')
                    ->where('booking_date', $dateStr)
                    ->where('status', '!=', 'cancelled')
                    ->sum('total_qty');

                $bookingsSparkline[] = $dayBookings;
                $qtySparkline[] = $dayQty;
            }
        } catch (\Throwable $e) {
            $bookingsSparkline = [0, 0, 0, 0, 0, 0, 0];
            $qtySparkline = [0, 0, 0, 0, 0, 0, 0];
        }

        $todayBookings = end($bookingsSparkline) ?: 0;
        $todayQty = end($qtySparkline) ?: 0;

        $activeVendors = Tenant::where('status', 'active')->count();

        $currentFy = FyDatabase::where('status', 'open')->first();
        $fyText = $currentFy ? $currentFy->fy_code : 'None Open';
        $fyDb = $currentFy ? $currentFy->db_name : 'N/A';

        return [
            Stat::make("Today's Bookings", number_format($todayBookings))
                ->description('Field orders booked today')
                ->descriptionIcon('heroicon-m-arrow-trending-up')
                ->chart($bookingsSparkline)
                ->color('success'),

            Stat::make("Today's Booked Qty", number_format($todayQty))
                ->description('Total product units across beats')
                ->descriptionIcon('heroicon-m-shopping-bag')
                ->chart($qtySparkline)
                ->color('primary'),

            Stat::make('Active Vendors', (string) $activeVendors)
                ->description('Licensed FMCG distributors')
                ->descriptionIcon('heroicon-m-building-office-2')
                ->color('info'),

            Stat::make('Active Financial Year', $fyText)
                ->description("Operational DB: {$fyDb}")
                ->descriptionIcon('heroicon-m-circle-stack')
                ->color('warning'),
        ];
    }
}
