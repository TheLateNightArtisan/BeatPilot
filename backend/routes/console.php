<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('beatbook:summary:reconcile')->dailyAt('01:00');
Schedule::command('beatbook:purge-sync-logs')->dailyAt('02:00');
Schedule::command('beatbook:db-size-check')->hourly();
Schedule::command('beatbook:backup --db=all')->dailyAt('03:00');
