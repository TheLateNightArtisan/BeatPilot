<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Jobs\GenerateReportExportJob;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class ReportController extends Controller
{
    public function __construct(
        protected FinancialYearService $fyService
    ) {}

    /**
     * GET /api/v1/reports/bookings
     */
    public function bookings(Request $request): JsonResponse
    {
        $user = $request->user();

        $tenantId = $user->isSuperAdmin()
            ? ($request->input('tenant_id') ?: $user->tenant_id)
            : $user->tenant_id;

        $fromDate = $request->input('from_date', Carbon::now()->subDays(30)->toDateString());
        $toDate = $request->input('to_date', Carbon::now()->toDateString());

        // Resolve FY database
        $fy = $this->fyService->resolveForDate($fromDate);
        $this->fyService->switchToDatabase($fy->db_name);

        $query = DB::connection('fy')->table('bookings')
            ->whereBetween('booking_date', [$fromDate, $toDate])
            ->orderByDesc('booking_date')
            ->orderByDesc('booking_no');

        if ($tenantId) {
            $query->where('tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }
        if ($user->isExecutive()) {
            $query->where('executive_id', BinaryUuid::uuidToBinary($user->id));
        } elseif ($executiveId = $request->input('executive_id')) {
            $query->where('executive_id', BinaryUuid::uuidToBinary($executiveId));
        }
        if ($beatId = $request->input('beat_id')) {
            $query->where('beat_id', BinaryUuid::uuidToBinary($beatId));
        }
        if ($areaId = $request->input('area_id')) {
            $query->where('area_id', BinaryUuid::uuidToBinary($areaId));
        }
        if ($partyId = $request->input('party_id')) {
            $query->where('party_id', BinaryUuid::uuidToBinary($partyId));
        }
        if ($status = $request->input('status')) {
            $query->where('status', $status);
        } else {
            $query->where('status', '!=', 'cancelled');
        }

        $perPage = min((int) $request->input('per_page', 25), 100);
        $paginator = $query->paginate($perPage);

        $items = collect($paginator->items())->map(fn ($row) => [
            'id' => BinaryUuid::binaryToUuid($row->id),
            'booking_no' => sprintf('BB-%s-%06d', str_replace('-', '', substr($fy->fy_code, 2)), $row->booking_no),
            'booking_date' => $row->booking_date,
            'status' => $row->status,
            'beat_name' => $row->beat_name,
            'area_name' => $row->area_name,
            'party_name' => $row->party_name,
            'item_count' => (int) $row->item_count,
            'total_qty' => (int) $row->total_qty,
            'collection_amount' => (float) ($row->collection_amount ?? 0),
            'remarks' => $row->remarks,
            'created_at' => $row->created_at,
        ]);

        return response()->json([
            'status' => 'success',
            'data' => $items,
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }

    /**
     * POST /api/v1/reports/export
     */
    public function export(Request $request): JsonResponse
    {
        $user = $request->user();
        $tz = config('app.business_timezone', 'Asia/Kolkata');

        $format = strtolower((string) $request->input('format', 'pdf'));
        if ($format === 'excel') {
            $format = 'xlsx';
        }
        if (!in_array($format, ['csv', 'xlsx', 'pdf'], true)) {
            $format = 'pdf';
        }

        $period = strtolower((string) $request->input('period', 'daily'));
        if (!in_array($period, ['daily', 'weekly', 'monthly', 'custom'], true)) {
            $period = 'daily';
        }

        $todayStr = Carbon::now($tz)->toDateString();
        $fromDate = $request->input('from_date');
        $toDate = $request->input('to_date');

        if (empty($fromDate) && empty($toDate)) {
            $anchor = Carbon::now($tz);
            if ($period === 'weekly') {
                $fromDate = $anchor->copy()->subDays(6)->toDateString();
                $toDate = $todayStr;
            } elseif ($period === 'monthly') {
                $fromDate = $anchor->copy()->startOfMonth()->toDateString();
                $toDate = $todayStr;
            } elseif ($period === 'custom') {
                $fromDate = $anchor->copy()->subDays(30)->toDateString();
                $toDate = $todayStr;
            } else {
                $fromDate = $todayStr;
                $toDate = $todayStr;
            }
        } else {
            $fromDate = $fromDate ?: $toDate;
            $toDate = $toDate ?: $fromDate;
        }

        $exportId = (string) Str::uuid();
        $tenantId = $user->isSuperAdmin()
            ? ($request->input('tenant_id') ?: $user->tenant_id)
            : $user->tenant_id;

        // Executives are strictly restricted to their own bookings
        $executiveId = $user->isExecutive()
            ? $user->id
            : ($request->input('executive_id') ?: null);

        $filters = [
            'tenant_id' => $tenantId,
            'user_id' => $user->id,
            'period' => $period,
            'from_date' => $fromDate,
            'to_date' => $toDate,
            'beat_id' => $request->input('beat_id'),
            'area_id' => $request->input('area_id'),
            'party_id' => $request->input('party_id'),
            'executive_id' => $executiveId,
            'status' => $request->input('status'),
            'format' => $format,
            'layout' => $request->input('layout', in_array($format, ['pdf', 'xlsx'], true) ? 'register' : 'flat'),
            'include_zero_items' => $request->boolean('include_zero_items', true),
            'page_mode' => $request->input('page_mode', 'auto_pack'),
        ];

        Cache::put("export_{$exportId}", [
            'status' => 'pending',
            'format' => $format,
            'user_id' => $user->id,
            'tenant_id' => $tenantId,
            'created_at' => Carbon::now()->toISOString(),
        ], 3600);

        GenerateReportExportJob::dispatch($exportId, $filters);

        $latest = Cache::get("export_{$exportId}", []);
        $status = $latest['status'] ?? 'pending';

        return response()->json([
            'status' => 'success',
            'data' => [
                'export_id' => $exportId,
                'status' => $status,
                'format' => $format,
                'period' => $period,
                'from_date' => $fromDate,
                'to_date' => $toDate,
                'poll_url' => url("/api/v1/reports/export/{$exportId}"),
                'download_url' => $status === 'completed' ? url("/api/v1/reports/export/{$exportId}/download") : null,
            ],
        ]);
    }

    /**
     * GET /api/v1/reports/export/{id}
     */
    public function showExport(Request $request, string $id): JsonResponse
    {
        $info = Cache::get("export_{$id}");
        if (!$info) {
            return response()->json([
                'status' => 'error',
                'message' => 'Export not found or expired.',
            ], 404);
        }

        $user = $request->user();
        if (!$user->isSuperAdmin()) {
            if (isset($info['tenant_id']) && $info['tenant_id'] !== $user->tenant_id) {
                return response()->json([
                    'status' => 'error',
                    'message' => 'Access denied to this export.',
                ], 403);
            }
            if ($user->isExecutive() && ($info['user_id'] ?? null) !== $user->id) {
                return response()->json([
                    'status' => 'error',
                    'message' => 'Access denied to another user\'s export.',
                ], 403);
            }
        }

        $status = $info['status'] ?? 'pending';
        $downloadUrl = $status === 'completed' ? url("/api/v1/reports/export/{$id}/download") : null;

        return response()->json([
            'status' => 'success',
            'data' => array_merge($info, [
                'export_id' => $id,
                'download_url' => $downloadUrl,
            ]),
        ]);
    }

    /**
     * GET /api/v1/reports/export/{id}/download
     */
    public function downloadExport(Request $request, string $id): BinaryFileResponse|JsonResponse
    {
        $info = Cache::get("export_{$id}");
        if (!$info) {
            return response()->json([
                'status' => 'error',
                'message' => 'Export not found or expired.',
            ], 404);
        }

        $user = $request->user();
        if (!$user->isSuperAdmin()) {
            if (isset($info['tenant_id']) && $info['tenant_id'] !== $user->tenant_id) {
                return response()->json([
                    'status' => 'error',
                    'message' => 'Access denied to this export.',
                ], 403);
            }
            if ($user->isExecutive() && ($info['user_id'] ?? null) !== $user->id) {
                return response()->json([
                    'status' => 'error',
                    'message' => 'Access denied to another user\'s export.',
                ], 403);
            }
        }

        $format = $info['format'] ?? 'csv';
        $path = storage_path("app/exports/{$id}.{$format}");

        if (!file_exists($path)) {
            return response()->json([
                'status' => 'error',
                'message' => 'Export file does not exist.',
            ], 404);
        }

        $mime = match ($format) {
            'pdf' => 'application/pdf',
            'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            default => 'text/csv',
        };

        return response()->download($path, "beatpilot_register_{$id}.{$format}", [
            'Content-Type' => $mime,
        ]);
    }
}
