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
        $today = Carbon::now($tz)->toDateString();

        $todayBookings = (int) DB::connection('master')->table('summary_beat_daily')
            ->where('summary_date', $today)
            ->sum('bookings');

        $todayQty = (int) DB::connection('master')->table('summary_beat_daily')
            ->where('summary_date', $today)
            ->sum('qty');

        $activeVendors = Tenant::where('status', 'active')->count();

        $currentFy = FyDatabase::where('status', 'open')->first();
        $fyText = $currentFy ? $currentFy->fy_code : 'None Open';
        $fyDb = $currentFy ? $currentFy->db_name : 'N/A';

        return [
            Stat::make("Today's Bookings", number_format($todayBookings))
                ->description('All active vendors combined')
                ->descriptionIcon('heroicon-m-arrow-trending-up')
                ->color('success'),

            Stat::make("Today's Booked Qty", number_format($todayQty))
                ->description('Total item units booked')
                ->color('primary'),

            Stat::make('Active Vendors', (string) $activeVendors)
                ->description('FMCG distributors on platform')
                ->color('info'),

            Stat::make('Current Financial Year', $fyText)
                ->description("Database: {$fyDb}")
                ->color('warning'),
        ];
    }
}
