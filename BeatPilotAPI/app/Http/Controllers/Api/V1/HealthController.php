<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\FyDatabase;
use App\Services\FinancialYearService;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;

class HealthController extends Controller
{
    public function __construct(
        protected FinancialYearService $fyService
    ) {}

    /**
     * GET /api/v1/health
     * Production healthcheck and uptime monitor probe.
     */
    public function check(): JsonResponse
    {
        $isHealthy = true;
        $services = [];

        // 1. Master DB probe
        try {
            DB::connection('master')->select('SELECT 1');
            $services['master_database'] = 'connected';
        } catch (\Throwable $e) {
            $services['master_database'] = 'failed: ' . $e->getMessage();
            $isHealthy = false;
        }

        // 2. Active FY DB probe
        try {
            $activeFy = FyDatabase::where('status', 'open')->first();
            if ($activeFy) {
                $this->fyService->switchToDatabase($activeFy->db_name);
                DB::connection('fy')->select('SELECT 1');
                $services['fy_database'] = "connected ({$activeFy->fy_code})";
            } else {
                $services['fy_database'] = 'no_open_fy';
            }
        } catch (\Throwable $e) {
            $services['fy_database'] = 'failed: ' . $e->getMessage();
            $isHealthy = false;
        }

        // 3. Storage directories writable
        $storageOk = is_writable(storage_path('framework/cache'))
            && is_writable(storage_path('framework/sessions'))
            && is_writable(storage_path('logs'));
        $services['storage'] = $storageOk ? 'writable' : 'read_only_error';
        if (!$storageOk) {
            $isHealthy = false;
        }

        $nowUtc = Carbon::now('UTC');
        $nowIst = Carbon::now(config('app.business_timezone', 'Asia/Kolkata'));

        $status = $isHealthy ? 'healthy' : 'degraded';
        $statusCode = $isHealthy ? 200 : 503;

        return response()->json([
            'status' => $status,
            'services' => $services,
            'system' => [
                'php_version' => PHP_VERSION,
                'environment' => config('app.env'),
                'server_time_utc' => $nowUtc->toISOString(),
                'business_time_ist' => $nowIst->toDateTimeString(),
            ],
        ], $statusCode);
    }
}
