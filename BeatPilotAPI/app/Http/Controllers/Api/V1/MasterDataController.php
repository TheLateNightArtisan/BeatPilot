<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Area;
use App\Models\Beat;
use App\Models\Category;
use App\Models\Party;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use PhpOffice\PhpSpreadsheet\IOFactory;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Style\Fill;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

class MasterDataController extends Controller
{
    use ApiResponseTrait;

    protected function successResponse(mixed $data = [], string $message = 'Success', int $status = 200): JsonResponse
    {
        return response()->json([
            'status' => 'success',
            'message' => $message,
            'data' => $data,
        ], $status);
    }

    protected function errorResponse(string $message, int $status = 400): JsonResponse
    {
        return response()->json([
            'status' => 'error',
            'message' => $message,
        ], $status);
    }

    protected function checkManagerOrAdmin(Request $request): ?JsonResponse
    {
        $role = $request->user()->role;
        if (!in_array($role, ['super_admin', 'admin', 'manager'], true)) {
            return $this->errorResponse('Unauthorized. Manager or Admin role required.', 403);
        }
        return null;
    }

    protected function resolveTenantId(Request $request): ?string
    {
        $user = $request->user();
        if ($user->isSuperAdmin()) {
            $requestedTenantId = trim((string) $request->input('tenant_id', ''));
            if ($requestedTenantId !== '') {
                $target = Tenant::where('id', $requestedTenantId)->where('status', 'active')->first();
                return $target ? $target->id : null;
            }
            if (!empty($user->tenant_id)) {
                return $user->tenant_id;
            }
            $firstTenant = Tenant::where('status', 'active')->first();
            return $firstTenant ? $firstTenant->id : null;
        }
        return $user->tenant_id;
    }

    /**
     * Find or create a Beat by (tenant_id, name), automatically restoring it if soft-deleted.
     *
     * @return array{0: Beat, 1: bool}
     */
    protected function firstOrRestoreBeat(string $tenantId, string $name, ?string $code = null): array
    {
        $beat = Beat::withTrashed()
            ->where('tenant_id', $tenantId)
            ->where('name', $name)
            ->first();

        $created = false;
        if (!$beat) {
            $beat = Beat::create([
                'tenant_id' => $tenantId,
                'name' => $name,
                'code' => $code,
                'is_active' => true,
            ]);
            $created = true;
        } else {
            if ($beat->trashed()) {
                $beat->restore();
                $created = true;
            }
            if (!$beat->is_active || ($code && empty($beat->code))) {
                $beat->is_active = true;
                if ($code && empty($beat->code)) {
                    $beat->code = $code;
                }
                $beat->save();
            }
        }
        return [$beat, $created];
    }

    /**
     * Find or create an Area by (tenant_id, beat_id, name), automatically restoring it if soft-deleted.
     *
     * @return array{0: Area, 1: bool}
     */
    protected function firstOrRestoreArea(string $tenantId, string $beatId, string $name): array
    {
        $area = Area::withTrashed()
            ->where('tenant_id', $tenantId)
            ->where('beat_id', $beatId)
            ->where('name', $name)
            ->first();

        $created = false;
        if (!$area) {
            $area = Area::create([
                'tenant_id' => $tenantId,
                'beat_id' => $beatId,
                'name' => $name,
                'is_active' => true,
            ]);
            $created = true;
        } else {
            if ($area->trashed()) {
                $area->restore();
                $created = true;
            }
            if (!$area->is_active) {
                $area->is_active = true;
                $area->save();
            }
        }
        return [$area, $created];
    }

    /**
     * Strip spreadsheet formula-injection prefixes while preserving valid +country phone formats.
     */
    protected function sanitizeCsvValue(?string $value): ?string
    {
        if ($value === null) {
            return null;
        }
        $trimmed = trim($value);
        if ($trimmed === '') {
            return null;
        }
        if (preg_match('/^\+[0-9\s\-]{5,20}$/', $trimmed)) {
            return $trimmed;
        }
        while ($trimmed !== '' && in_array($trimmed[0], ['=', '+', '-', '@', "\t", "\r"], true)) {
            $trimmed = ltrim(substr($trimmed, 1));
        }
        return $trimmed === '' ? null : $trimmed;
    }

    /**
     * Parse uploaded CSV or Excel (.xlsx/.xls) file (max 2 MB) or pasted CSV text into bounded row arrays.
     */
    protected function extractCsvRows(Request $request, int $maxRows = 1000): array
    {
        $rawRows = [];
        $file = $request->file('csv_file') ?? $request->file('file');
        if ($file) {
            $ext = strtolower($file->getClientOriginalExtension());
            $request->validate([
                $request->hasFile('csv_file') ? 'csv_file' : 'file' => 'file|max:2048|mimes:csv,txt,xlsx,xls',
            ]);
            if (in_array($ext, ['xlsx', 'xls'], true)) {
                $spreadsheet = IOFactory::load($file->getRealPath());
                $sheet = $spreadsheet->getActiveSheet();
                foreach ($sheet->toArray(null, true, true, false) as $row) {
                    $rawRows[] = array_map(fn ($v) => $v === null ? '' : (string) $v, $row);
                    if (count($rawRows) >= $maxRows) {
                        break;
                    }
                }
            } else {
                $handle = fopen($file->getRealPath(), 'r');
                if ($handle !== false) {
                    while (($line = fgetcsv($handle, 2048, ',')) !== false && count($rawRows) < $maxRows) {
                        $rawRows[] = $line;
                    }
                    fclose($handle);
                }
            }
        } elseif ($request->filled('csv_text')) {
            $lines = explode("\n", str_replace(["\r\n", "\r"], "\n", (string) $request->input('csv_text')));
            foreach ($lines as $line) {
                if (trim($line) === '') continue;
                $rawRows[] = str_getcsv($line);
                if (count($rawRows) >= $maxRows) break;
            }
        }
        return $rawRows;
    }

    /**
     * Protect CSV output cells from formula injection when downloading error reports.
     */
    protected function escapeCsvCell(string $value): string
    {
        if ($value !== '' && in_array($value[0], ['=', '+', '-', '@', "\t", "\r"], true)) {
            return "'" . $value;
        }
        return $value;
    }

    /**
     * Store structured row-wise bulk upload errors in cache for downloadable report.
     *
     * @param array<int, array{row:int, identifier:string, field:string, error:string, raw?:string}> $errorRows
     */
    protected function storeBulkErrorReport(string $tenantId, string $entity, array $errorRows): ?string
    {
        if (empty($errorRows)) {
            return null;
        }
        $reportId = (string) Str::uuid();
        Cache::put("bulk_error_{$reportId}", [
            'tenant_id' => $tenantId,
            'entity' => $entity,
            'rows' => $errorRows,
            'created_at' => now('UTC')->toISOString(),
        ], 3600);

        return $reportId;
    }

    /**
     * GET /api/v1/master/bulk-upload/errors/{errorReportId}
     * Download CSV report of invalid rows from a bulk upload, strictly tenant-scoped.
     */
    public function downloadBulkErrorReport(Request $request, string $errorReportId): \Illuminate\Http\Response|JsonResponse
    {
        $report = Cache::get("bulk_error_{$errorReportId}");
        if (!$report) {
            return $this->errorResponse('Error report not found or expired.', 404);
        }

        $user = $request->user();
        if (!$user->isSuperAdmin() && ($report['tenant_id'] ?? null) !== $user->tenant_id) {
            return $this->errorResponse('Access denied to this error report.', 403);
        }

        $fp = fopen('php://temp', 'r+');
        fputcsv($fp, ['Row Number', 'Identifier', 'Field', 'Error Reason', 'Raw Data']);
        foreach ($report['rows'] as $err) {
            fputcsv($fp, [
                $err['row'] ?? '',
                $this->escapeCsvCell((string) ($err['identifier'] ?? '')),
                $this->escapeCsvCell((string) ($err['field'] ?? '')),
                $this->escapeCsvCell((string) ($err['error'] ?? '')),
                $this->escapeCsvCell((string) ($err['raw'] ?? '')),
            ]);
        }
        rewind($fp);
        $csv = stream_get_contents($fp);
        fclose($fp);

        $entity = preg_replace('/[^a-z0-9_]/', '', strtolower((string) ($report['entity'] ?? 'upload')));
        return response($csv, 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => "attachment; filename=\"beatpilot_{$entity}_errors.csv\"",
        ]);
    }

    /**
     * Helper to stream a styled Excel (.xlsx) sample template download.
     */
    protected function buildSampleXlsxResponse(string $filename, string $sheetTitle, array $headers, array $sampleRows): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        $spreadsheet = new Spreadsheet();
        $sheet = $spreadsheet->getActiveSheet();
        $sheet->setTitle(substr($sheetTitle, 0, 31));

        foreach ($headers as $idx => $header) {
            $col = \PhpOffice\PhpSpreadsheet\Cell\Coordinate::stringFromColumnIndex($idx + 1);
            $sheet->setCellValue("{$col}1", $header);
            $sheet->getColumnDimension($col)->setAutoSize(true);
        }
        $lastCol = \PhpOffice\PhpSpreadsheet\Cell\Coordinate::stringFromColumnIndex(count($headers));
        $sheet->getStyle("A1:{$lastCol}1")->applyFromArray([
            'font' => ['bold' => true, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
        ]);

        foreach ($sampleRows as $rIdx => $row) {
            $excelRow = $rIdx + 2;
            foreach ($row as $cIdx => $val) {
                $col = \PhpOffice\PhpSpreadsheet\Cell\Coordinate::stringFromColumnIndex($cIdx + 1);
                $sheet->setCellValue("{$col}{$excelRow}", $val);
            }
        }
        $sheet->freezePane('A2');

        return response()->streamDownload(function () use ($spreadsheet) {
            $writer = new Xlsx($spreadsheet);
            $writer->save('php://output');
        }, $filename, [
            'Content-Type' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ]);
    }

    public function sampleBeatAreaXlsx(): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        return $this->buildSampleXlsxResponse(
            'beatpilot_beats_areas_template.xlsx',
            'Beats & Areas',
            ['Beat Name', 'Beat Code', 'Area Name'],
            [
                ['North Market Beat', 'BT-N01', 'Sector 1 Commercial Hub'],
                ['North Market Beat', 'BT-N01', 'Station Road Market'],
                ['Central Bazaar Beat', 'BT-C02', 'Old City Wholesale Lane'],
            ]
        );
    }

    public function sampleProductXlsx(): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        return $this->buildSampleXlsxResponse(
            'beatpilot_products_template.xlsx',
            'Products',
            ['Product Name', 'SKU', 'Category', 'Report Group', 'Variant Label', 'Alias Code', 'Unit', 'Pack Size', 'Secondary Unit', 'Display Order'],
            [
                ['Nirma Yellow Washing Powder 2 kg', 'NRM-YP-2K', 'Detergent Powder', 'Yellow Powder', '2 kg', 'Yellow Powder - 2 K', 'Bag', 10, 'Pkt', 1],
                ['Nirma Yellow Washing Powder 1 kg', 'NRM-YP-1K', 'Detergent Powder', 'Yellow Powder', '1 kg', 'Yellow Powder - 1 K', 'Bag', 25, 'Pkt', 2],
                ['Nirma Super Detergent Cake 150 g', 'NRM-SC-150', 'Detergent Cake', 'Super Cake', '150 g', 'super - 150 GM', 'Box', 48, 'Bar', 7],
                ['Nirma Beauty Soap 100 g White', 'NRM-BS-W100', 'Bathing Soap', 'Soap W (White)', '100 g', 'W - 100 GM', 'Box', 72, 'Nos', 16],
            ]
        );
    }

    public function samplePartyXlsx(): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        return $this->buildSampleXlsxResponse(
            'beatpilot_parties_template.xlsx',
            'Parties',
            ['Shop Name', 'Beat Name', 'Area Name', 'Owner Name', 'Phone', 'Address'],
            [
                ['Sample Store 1', 'North Market Beat', 'Sector 1 Commercial Hub', 'Owner One', '9800000001', 'Shop 4, Commercial Complex'],
                ['Sample Store 2', 'North Market Beat', '', 'Owner Two', '9800000002', '12 Cross Road Market'],
            ]
        );
    }

    public function sampleExecutiveXlsx(): \Symfony\Component\HttpFoundation\StreamedResponse
    {
        return $this->buildSampleXlsxResponse(
            'beatpilot_executives_template.xlsx',
            'Executives',
            ['Full Name', 'Username', 'Phone'],
            [
                ['Executive One', 'exec_user_1', '9800000001'],
                ['Executive Two', 'exec_user_2', '9800000002'],
            ]
        );
    }

    /**
     * Summary counts of master data for dashboard
     */
    public function counts(Request $request): JsonResponse
    {
        $tenantId = $request->user()->tenant_id;

        $beatQuery = Beat::query();
        $areaQuery = Area::query();
        $partyQuery = Party::query();
        $productQuery = Product::query();
        $execQuery = User::where('role', 'executive');

        if ($tenantId && !$request->user()->isSuperAdmin()) {
            $beatQuery->where('tenant_id', $tenantId);
            $areaQuery->where('tenant_id', $tenantId);
            $partyQuery->where('tenant_id', $tenantId);
            $productQuery->where('tenant_id', $tenantId);
            $execQuery->where('tenant_id', $tenantId);
        }

        return $this->successResponse([
            'beats' => $beatQuery->count(),
            'areas' => $areaQuery->count(),
            'parties' => $partyQuery->count(),
            'products' => $productQuery->count(),
            'executives' => $execQuery->count(),
        ]);
    }

    // --- BEATS ---
    public function getBeats(Request $request): JsonResponse
    {
        $beats = Beat::orderBy('name')->get();
        return $this->successResponse($beats);
    }

    public function createBeat(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:120',
            'code' => 'nullable|string|max:30',
        ]);

        $beat = Beat::create([
            'tenant_id' => $tenantId,
            'name' => $validated['name'],
            'code' => $validated['code'] ?? null,
            'is_active' => true,
        ]);

        return $this->successResponse($beat, 'Beat created successfully', 201);
    }

    public function updateBeat(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $beat = Beat::where('tenant_id', $tenantId)->find($id);
        if (!$beat) {
            return $this->errorResponse('Beat not found.', 404);
        }

        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'max:120',
                Rule::unique('master.beats', 'name')
                    ->where('tenant_id', $tenantId)
                    ->ignore($beat->id),
            ],
            'code' => 'nullable|string|max:30',
            'is_active' => 'nullable|boolean',
        ]);

        $beat->update([
            'name' => trim($validated['name']),
            'code' => array_key_exists('code', $validated)
                ? (($validated['code'] !== null && trim($validated['code']) !== '') ? trim($validated['code']) : null)
                : $beat->code,
            'is_active' => array_key_exists('is_active', $validated)
                ? (bool) $validated['is_active']
                : $beat->is_active,
        ]);

        return $this->successResponse($beat->fresh(), 'Beat updated successfully');
    }

    // --- AREAS ---
    public function getAreas(Request $request): JsonResponse
    {
        $beatId = $request->query('beat_id');
        $query = Area::with('beat:id,name')->orderBy('name');
        if ($beatId) {
            $query->where('beat_id', $beatId);
        }
        return $this->successResponse($query->get());
    }

    public function createArea(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $validated = $request->validate([
            'beat_id' => 'required|string',
            'name' => 'required|string|max:120',
        ]);

        $beat = Beat::where('tenant_id', $tenantId)->find($validated['beat_id']);
        if (!$beat) {
            return $this->errorResponse('Invalid beat for your vendor account.', 403);
        }

        $area = Area::create([
            'tenant_id' => $tenantId,
            'beat_id' => $beat->id,
            'name' => $validated['name'],
            'is_active' => true,
        ]);

        return $this->successResponse($area, 'Area created successfully', 201);
    }

    public function updateArea(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $area = Area::where('tenant_id', $tenantId)->find($id);
        if (!$area) {
            return $this->errorResponse('Area not found.', 404);
        }

        $validated = $request->validate([
            'beat_id' => 'required|string',
            'name' => 'required|string|max:120',
            'is_active' => 'nullable|boolean',
        ]);

        $beat = Beat::where('tenant_id', $tenantId)->find($validated['beat_id']);
        if (!$beat) {
            return $this->errorResponse('Invalid beat for your vendor account.', 403);
        }

        $cleanName = trim($validated['name']);
        $duplicateExists = Area::where('tenant_id', $tenantId)
            ->where('beat_id', $beat->id)
            ->where('name', $cleanName)
            ->where('id', '!=', $area->id)
            ->exists();
        if ($duplicateExists) {
            return $this->errorResponse('An area with this name already exists in the selected beat.', 422);
        }

        $area->update([
            'beat_id' => $beat->id,
            'name' => $cleanName,
            'is_active' => array_key_exists('is_active', $validated)
                ? (bool) $validated['is_active']
                : $area->is_active,
        ]);

        return $this->successResponse($area->fresh('beat:id,name'), 'Area updated successfully');
    }

    public function sampleBeatAreaCsv(): \Illuminate\Http\Response
    {
        $content = "Beat Name,Beat Code,Area Name\n"
                 . "North Market Beat,BT-N01,Sector 1 Commercial Hub\n"
                 . "North Market Beat,BT-N01,Station Road Market\n"
                 . "Central Bazaar Beat,BT-C02,Old City Wholesale Lane\n";

        return response($content, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="beatpilot_beats_areas_template.csv"',
        ]);
    }

    public function bulkUploadBeats(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $items = [];
        if ($request->filled('beats') && is_array($request->input('beats'))) {
            $items = $request->input('beats');
        } else {
            $rawRows = $this->extractCsvRows($request);
            if (empty($rawRows)) {
                return $this->errorResponse('No CSV data detected. Please upload a CSV file or provide CSV text.', 422);
            }

            $headers = array_map(fn ($h) => strtolower(trim(preg_replace('/[^a-zA-Z0-9_]/', '', str_replace(' ', '_', $h)))), $rawRows[0]);
            $beatCol = -1;
            $codeCol = -1;
            $areaCol = -1;

            foreach ($headers as $colIdx => $header) {
                if (in_array($header, ['beat_name', 'beat', 'route_beat', 'route', 'name'], true)) {
                    $beatCol = $colIdx;
                } elseif (in_array($header, ['beat_code', 'code'], true)) {
                    $codeCol = $colIdx;
                } elseif (in_array($header, ['area_name', 'area', 'sub_area', 'subarea'], true)) {
                    $areaCol = $colIdx;
                }
            }

            if ($beatCol === -1) $beatCol = 0;
            if ($codeCol === -1 && count($headers) > 1) $codeCol = 1;
            if ($areaCol === -1 && count($headers) > 2) $areaCol = 2;

            for ($i = 1; $i < count($rawRows); $i++) {
                $row = $rawRows[$i];
                if (empty($row) || count($row) <= $beatCol) continue;
                $items[] = [
                    'beat_name' => $row[$beatCol] ?? '',
                    'code' => $codeCol >= 0 ? ($row[$codeCol] ?? '') : '',
                    'area_name' => $areaCol >= 0 ? ($row[$areaCol] ?? '') : '',
                ];
            }
        }

        $beatsCreated = 0;
        $areasCreated = 0;
        $skipped = 0;
        $errors = [];

        foreach ($items as $idx => $item) {
            $rowNum = $idx + 1;
            $beatName = $this->sanitizeCsvValue($item['beat_name'] ?? $item['name'] ?? '');
            if (empty($beatName) || in_array(strtolower($beatName), ['beat name', 'name'], true)) {
                $skipped++;
                continue;
            }
            $code = $this->sanitizeCsvValue($item['code'] ?? $item['beat_code'] ?? '');
            $areaName = $this->sanitizeCsvValue($item['area_name'] ?? $item['area'] ?? '');

            if (mb_strlen($beatName) > 150) {
                $errors[] = "Row {$rowNum} ({$beatName}): Beat name exceeds 150 characters.";
                $skipped++;
                continue;
            }
            if ($code !== null && mb_strlen($code) > 50) {
                $errors[] = "Row {$rowNum} ({$beatName}): Beat code '{$code}' exceeds 50 characters.";
                $skipped++;
                continue;
            }
            if ($areaName !== null && mb_strlen($areaName) > 150) {
                $errors[] = "Row {$rowNum} ({$beatName}): Area name exceeds 150 characters.";
                $skipped++;
                continue;
            }

            try {
                [$beat, $beatCreated] = $this->firstOrRestoreBeat($tenantId, $beatName, $code);
                if ($beatCreated) {
                    $beatsCreated++;
                }

                if (!empty($areaName)) {
                    [, $areaCreated] = $this->firstOrRestoreArea($tenantId, $beat->id, $areaName);
                    if ($areaCreated) {
                        $areasCreated++;
                    }
                }
            } catch (\Throwable $e) {
                $errors[] = "Row " . ($idx + 1) . " ({$beatName}): Unable to save record due to validation or duplicate conflict.";
                $skipped++;
            }
        }

        $errorRows = [];
        foreach ($errors as $eIdx => $msg) {
            $errorRows[] = ['row' => $eIdx + 1, 'identifier' => '', 'field' => 'Beat/Area', 'error' => $msg, 'raw' => ''];
        }
        $errorReportId = $this->storeBulkErrorReport($tenantId, 'beats', $errorRows);

        return $this->successResponse([
            'imported' => $beatsCreated + $areasCreated,
            'beats_created' => $beatsCreated,
            'areas_created' => $areasCreated,
            'skipped' => $skipped,
            'errors' => $errors,
            'error_report_id' => $errorReportId,
            'error_report_url' => $errorReportId ? url("/api/v1/master/bulk-upload/errors/{$errorReportId}") : null,
        ], "Import completed: {$beatsCreated} beats and {$areasCreated} areas added.");
    }

    // --- PRODUCTS ---
    public function getProducts(Request $request): JsonResponse
    {
        $query = Product::with(['category:id,name,code,color_hex,sort_order', 'aliases' => fn ($aq) => $aq->where('is_active', true)])
            ->orderBy('sort_order')
            ->orderBy('name');

        if ($request->filled('category_id')) {
            $query->where('category_id', $request->query('category_id'));
        }
        if ($request->filled('search')) {
            $q = trim((string) $request->query('search'));
            $like = '%' . addcslashes($q, '%_\\') . '%';
            $query->where(function ($sub) use ($like, $q) {
                $sub->where('name', 'like', $like)
                    ->orWhere('short_name', 'like', $like)
                    ->orWhere('sku', 'like', $like)
                    ->orWhereRaw('LOWER(sku) = ?', [mb_strtolower($q)])
                    ->orWhereHas('aliases', function ($aq) use ($like, $q) {
                        $aq->where('is_active', true)
                            ->where(function ($inner) use ($like, $q) {
                                $inner->where('alias_code', 'like', $like)
                                    ->orWhereRaw('LOWER(alias_code) = ?', [mb_strtolower($q)])
                                    ->orWhere('alias_name', 'like', $like);
                            });
                    });
            });
        }

        return $this->successResponse($query->get());
    }

    public function createProduct(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'max:150',
                Rule::unique('master.products', 'name')->where('tenant_id', $tenantId),
            ],
            'short_name' => 'nullable|string|max:40',
            'sku' => [
                'nullable',
                'string',
                'max:64',
                Rule::unique('master.products', 'sku')->where('tenant_id', $tenantId),
            ],
            'category_id' => 'nullable|string|max:36',
            'report_group_label' => 'nullable|string|max:60',
            'variant_label' => 'nullable|string|max:40',
            'report_notes' => 'nullable|string|max:255',
            'unit' => 'nullable|string|max:30',
            'pack_size' => 'nullable|integer|min:1',
            'secondary_unit' => 'nullable|string|max:20',
            'sort_order' => 'nullable|integer',
        ]);

        $categoryId = !empty($validated['category_id']) ? trim($validated['category_id']) : null;
        if ($categoryId) {
            $categoryExists = Category::where('tenant_id', $tenantId)->where('is_active', true)->where('id', $categoryId)->exists();
            if (!$categoryExists) {
                return $this->errorResponse('Invalid or inactive category selected.', 422);
            }
        }

        $shortName = isset($validated['short_name']) && trim($validated['short_name']) !== ''
            ? trim($validated['short_name'])
            : null;
        $sku = isset($validated['sku']) && trim($validated['sku']) !== ''
            ? strtoupper(trim($validated['sku']))
            : null;

        $product = Product::create([
            'tenant_id' => $tenantId,
            'category_id' => $categoryId,
            'name' => trim($validated['name']),
            'short_name' => $shortName,
            'sku' => $sku,
            'report_group_label' => isset($validated['report_group_label']) && trim($validated['report_group_label']) !== ''
                ? trim($validated['report_group_label']) : null,
            'variant_label' => isset($validated['variant_label']) && trim($validated['variant_label']) !== ''
                ? trim($validated['variant_label']) : null,
            'report_notes' => isset($validated['report_notes']) && trim($validated['report_notes']) !== ''
                ? trim($validated['report_notes']) : null,
            'unit' => $validated['unit'] ?? 'Bag',
            'pack_size' => $validated['pack_size'] ?? 1,
            'secondary_unit' => $validated['secondary_unit'] ?? 'Nos',
            'sort_order' => $validated['sort_order'] ?? 0,
            'is_active' => true,
        ]);

        return $this->successResponse($product->load(['category:id,name,code,color_hex', 'aliases']), 'Product created successfully', 201);
    }

    public function updateProduct(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $product = Product::where('tenant_id', $tenantId)->find($id);
        if (!$product) {
            return $this->errorResponse('Product not found.', 404);
        }

        $validated = $request->validate([
            'name' => [
                'required',
                'string',
                'max:150',
                Rule::unique('master.products', 'name')
                    ->where('tenant_id', $tenantId)
                    ->ignore($product->id),
            ],
            'short_name' => 'nullable|string|max:40',
            'sku' => [
                'nullable',
                'string',
                'max:64',
                Rule::unique('master.products', 'sku')
                    ->where('tenant_id', $tenantId)
                    ->ignore($product->id),
            ],
            'category_id' => 'nullable|string|max:36',
            'report_group_label' => 'nullable|string|max:60',
            'variant_label' => 'nullable|string|max:40',
            'report_notes' => 'nullable|string|max:255',
            'unit' => 'nullable|string|max:30',
            'pack_size' => 'nullable|integer|min:1',
            'secondary_unit' => 'nullable|string|max:20',
            'sort_order' => 'nullable|integer',
            'is_active' => 'nullable|boolean',
        ]);

        if (array_key_exists('category_id', $validated) && !empty($validated['category_id'])) {
            $categoryExists = Category::where('tenant_id', $tenantId)
                ->where('id', trim($validated['category_id']))
                ->exists();
            if (!$categoryExists) {
                return $this->errorResponse('Invalid category selected.', 422);
            }
        }

        $newName = trim($validated['name']);
        if ($product->isLocked() && $newName !== $product->name) {
            return $this->errorResponse(
                'Product name is permanently locked because bookings already exist for this item.',
                422
            );
        }

        $product->update([
            'name' => $newName,
            'short_name' => array_key_exists('short_name', $validated)
                ? (trim((string) $validated['short_name']) !== '' ? trim((string) $validated['short_name']) : null)
                : $product->short_name,
            'sku' => array_key_exists('sku', $validated)
                ? (trim((string) $validated['sku']) !== '' ? strtoupper(trim((string) $validated['sku'])) : null)
                : $product->sku,
            'category_id' => array_key_exists('category_id', $validated)
                ? (!empty($validated['category_id']) ? trim($validated['category_id']) : null)
                : $product->category_id,
            'report_group_label' => array_key_exists('report_group_label', $validated)
                ? (trim((string) $validated['report_group_label']) !== '' ? trim((string) $validated['report_group_label']) : null)
                : $product->report_group_label,
            'variant_label' => array_key_exists('variant_label', $validated)
                ? (trim((string) $validated['variant_label']) !== '' ? trim((string) $validated['variant_label']) : null)
                : $product->variant_label,
            'report_notes' => array_key_exists('report_notes', $validated)
                ? (trim((string) $validated['report_notes']) !== '' ? trim((string) $validated['report_notes']) : null)
                : $product->report_notes,
            'unit' => array_key_exists('unit', $validated) && $validated['unit'] !== null
                ? trim($validated['unit'])
                : $product->unit,
            'pack_size' => array_key_exists('pack_size', $validated) && $validated['pack_size'] !== null
                ? (int) $validated['pack_size']
                : $product->pack_size,
            'secondary_unit' => array_key_exists('secondary_unit', $validated) && $validated['secondary_unit'] !== null
                ? trim($validated['secondary_unit'])
                : $product->secondary_unit,
            'sort_order' => array_key_exists('sort_order', $validated) && $validated['sort_order'] !== null
                ? (int) $validated['sort_order']
                : $product->sort_order,
            'is_active' => array_key_exists('is_active', $validated)
                ? (bool) $validated['is_active']
                : $product->is_active,
        ]);

        return $this->successResponse($product->fresh(['category:id,name,code,color_hex', 'aliases']), 'Product updated successfully');
    }

    public function sampleProductCsv(): \Illuminate\Http\Response
    {
        $content = "Product Name,SKU,Category,Report Group,Variant Label,Alias Code,Unit,Pack Size,Secondary Unit,Display Order\n"
                 . "Nirma Yellow Washing Powder 2 kg,NRM-YP-2K,Detergent Powder,Yellow Powder,2 kg,Yellow Powder - 2 K,Bag,10,Pkt,1\n"
                 . "Nirma Yellow Washing Powder 1 kg,NRM-YP-1K,Detergent Powder,Yellow Powder,1 kg,Yellow Powder - 1 K,Bag,25,Pkt,2\n"
                 . "Nirma Super Detergent Cake 150 g,NRM-SC-150,Detergent Cake,Super Cake,150 g,super - 150 GM,Box,48,Bar,7\n"
                 . "Nirma Beauty Soap 100 g White,NRM-BS-W100,Bathing Soap,Soap W (White),100 g,W - 100 GM,Box,72,Nos,16\n";

        return response($content, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="beatpilot_products_template.csv"',
        ]);
    }

    public function bulkUploadProducts(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        if ($request->filled('products') && is_array($request->input('products'))) {
            $productsList = $request->input('products');
            $importedCount = 0;
            $skippedCount = 0;
            $errors = [];
            $errorRows = [];
            $maxSort = (int) Product::where('tenant_id', $tenantId)->max('sort_order');

            foreach ($productsList as $idx => $p) {
                $rowNum = $idx + 1;
                $name = $this->sanitizeCsvValue($p['name'] ?? $p['product_name'] ?? '');
                if (empty($name)) {
                    $skippedCount++;
                    continue;
                }
                if (mb_strlen($name) > 150) {
                    $errors[] = "Row {$rowNum} ({$name}): Product name exceeds 150 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => mb_substr($name, 0, 40), 'field' => 'Product Name', 'error' => 'Max length 150 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }

                $unit = $this->sanitizeCsvValue($p['unit'] ?? 'box') ?? 'box';
                if (mb_strlen($unit) > 20) {
                    $errors[] = "Row {$rowNum} ({$name}): Unit '{$unit}' exceeds 20 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Unit', 'error' => "Unit exceeds 20 characters ('{$unit}')", 'raw' => $name];
                    $skippedCount++;
                    continue;
                }

                $secondaryUnit = $this->sanitizeCsvValue($p['secondary_unit'] ?? 'Nos') ?? 'Nos';
                if (mb_strlen($secondaryUnit) > 20) {
                    $errors[] = "Row {$rowNum} ({$name}): Secondary unit '{$secondaryUnit}' exceeds 20 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Secondary Unit', 'error' => "Secondary unit exceeds 20 characters ('{$secondaryUnit}')", 'raw' => $name];
                    $skippedCount++;
                    continue;
                }

                if (Product::where('tenant_id', $tenantId)->whereRaw('LOWER(name) = ?', [mb_strtolower($name)])->exists()) {
                    $errors[] = "Row {$rowNum} ({$name}): Product with this name already exists.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Product Name', 'error' => 'Duplicate product name', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }

                $rawPack = $p['pack_size'] ?? '';
                $packSize = (is_numeric($rawPack) && (int) $rawPack >= 1) ? (int) $rawPack : 1;
                $maxSort++;

                try {
                    Product::create([
                        'tenant_id' => $tenantId,
                        'name' => $name,
                        'unit' => $unit,
                        'pack_size' => $packSize,
                        'secondary_unit' => $secondaryUnit,
                        'sort_order' => isset($p['sort_order']) ? (int) $p['sort_order'] : $maxSort,
                        'is_active' => true,
                    ]);
                    $importedCount++;
                } catch (\Throwable $e) {
                    $errors[] = "Row {$rowNum} ({$name}): Unable to save record due to a validation or duplicate conflict.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Record', 'error' => 'Validation or duplicate conflict', 'raw' => $name];
                    $skippedCount++;
                }
            }

            $errorReportId = $this->storeBulkErrorReport($tenantId, 'products', $errorRows);

            return $this->successResponse([
                'imported' => $importedCount,
                'skipped' => $skippedCount,
                'errors' => $errors,
                'error_rows' => $errorRows,
                'error_report_id' => $errorReportId,
                'error_report_url' => $errorReportId ? url("/api/v1/master/bulk-upload/errors/{$errorReportId}") : null,
            ], "Successfully imported {$importedCount} products.");
        }

        $rawRows = $this->extractCsvRows($request);
        if (empty($rawRows)) {
            return $this->errorResponse('No CSV data detected. Please upload a CSV file or provide CSV text.', 422);
        }

        // Process CSV/Excel with Header Detection (backward-compatible with legacy 5-column & new 10-column templates)
        $headers = array_map(function ($h) {
            return strtolower(trim(preg_replace('/[^a-zA-Z0-9_]/', '', str_replace(' ', '_', $h))));
        }, $rawRows[0]);

        $nameCol = -1;
        $skuCol = -1;
        $categoryCol = -1;
        $reportGroupCol = -1;
        $variantCol = -1;
        $aliasCol = -1;
        $unitCol = -1;
        $packCol = -1;
        $secUnitCol = -1;
        $sortCol = -1;

        foreach ($headers as $colIdx => $header) {
            if (in_array($header, ['product_name', 'name', 'item_name', 'product', 'item', 'title', 'full_product_name'], true)) {
                $nameCol = $colIdx;
            } elseif (in_array($header, ['sku', 'product_sku', 'item_sku', 'sku_code'], true)) {
                $skuCol = $colIdx;
            } elseif (in_array($header, ['category', 'category_name', 'category_code'], true)) {
                $categoryCol = $colIdx;
            } elseif (in_array($header, ['report_group', 'report_group_label', 'sub_group', 'group'], true)) {
                $reportGroupCol = $colIdx;
            } elseif (in_array($header, ['variant_label', 'variant', 'pack_label', 'weight', 'pack_size_label'], true)) {
                $variantCol = $colIdx;
            } elseif (in_array($header, ['alias_code', 'alias', 'original_sheet_code', 'sheet_code', 'vendor_code'], true)) {
                $aliasCol = $colIdx;
            } elseif (in_array($header, ['unit', 'order_unit', 'packaging_unit', 'uom', 'pack_type'], true)) {
                $unitCol = $colIdx;
            } elseif (in_array($header, ['pack_size', 'pack', 'size', 'packing'], true)) {
                $packCol = $colIdx;
            } elseif (in_array($header, ['secondary_unit', 'inner_unit', 'sec_unit'], true)) {
                $secUnitCol = $colIdx;
            } elseif (in_array($header, ['sort_order', 'display_order', 'order', 'sequence'], true)) {
                $sortCol = $colIdx;
            }
        }

        if ($nameCol === -1) $nameCol = 0;
        if ($unitCol === -1 && $skuCol === -1 && $categoryCol === -1 && count($headers) > 1) $unitCol = 1;
        if ($packCol === -1 && $skuCol === -1 && $categoryCol === -1 && count($headers) > 2) $packCol = 2;
        if ($secUnitCol === -1 && $skuCol === -1 && $categoryCol === -1 && count($headers) > 3) $secUnitCol = 3;
        if ($sortCol === -1 && $skuCol === -1 && $categoryCol === -1 && count($headers) > 4) $sortCol = 4;

        // Index existing active categories for fast validation & lookup
        $categoriesByKey = [];
        foreach (Category::where('tenant_id', $tenantId)->get(['id', 'name', 'code', 'is_active']) as $cat) {
            $categoriesByKey[mb_strtolower(trim($cat->name))] = $cat;
            if (!empty($cat->code)) {
                $categoriesByKey[mb_strtolower(trim($cat->code))] = $cat;
            }
        }

        $imported = 0;
        $skipped = 0;
        $errors = [];
        $errorRows = [];
        $currentSort = (int) Product::where('tenant_id', $tenantId)->max('sort_order');

        for ($i = 1; $i < count($rawRows); $i++) {
            $row = $rawRows[$i];
            $rowNum = $i + 1;
            $rawJoined = implode(',', array_map('strval', $row));
            if (empty($row) || count($row) <= $nameCol) {
                $skipped++;
                continue;
            }

            $name = $this->sanitizeCsvValue($row[$nameCol] ?? '');
            if (empty($name) || in_array(strtolower($name), ['product name', 'name', 'item name', 'full product name'], true)) {
                $skipped++;
                continue;
            }

            if (mb_strlen($name) > 150) {
                $msg = "Row {$rowNum} ({$name}): Product name exceeds 150 characters.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => mb_substr($name, 0, 40), 'field' => 'Product Name', 'error' => 'Max length 150 characters', 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            // Duplicate product name check
            if (Product::where('tenant_id', $tenantId)->whereRaw('LOWER(name) = ?', [mb_strtolower($name)])->exists()) {
                $msg = "Row {$rowNum} ({$name}): Product with this name already exists.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Product Name', 'error' => 'Duplicate product name', 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            $sku = ($skuCol >= 0 && !empty($row[$skuCol])) ? strtoupper((string) $this->sanitizeCsvValue($row[$skuCol])) : null;
            if ($sku !== null && Product::where('tenant_id', $tenantId)->whereRaw('LOWER(sku) = ?', [mb_strtolower($sku)])->exists()) {
                $msg = "Row {$rowNum} ({$name}): Duplicate SKU '{$sku}'.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'SKU', 'error' => "Duplicate SKU '{$sku}'", 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            $categoryId = null;
            if ($categoryCol >= 0 && trim((string) ($row[$categoryCol] ?? '')) !== '') {
                $catVal = $this->sanitizeCsvValue($row[$categoryCol]);
                $catObj = $categoriesByKey[mb_strtolower((string) $catVal)] ?? null;
                if (!$catObj) {
                    $msg = "Row {$rowNum} ({$name}): Category '{$catVal}' not found in Category Master.";
                    $errors[] = $msg;
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Category', 'error' => "Category '{$catVal}' not found in Category Master", 'raw' => $rawJoined];
                    $skipped++;
                    continue;
                }
                if (!$catObj->is_active) {
                    $msg = "Row {$rowNum} ({$name}): Category '{$catVal}' is inactive.";
                    $errors[] = $msg;
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Category', 'error' => "Category '{$catVal}' is inactive", 'raw' => $rawJoined];
                    $skipped++;
                    continue;
                }
                $categoryId = $catObj->id;
            }

            $aliasCode = ($aliasCol >= 0 && !empty($row[$aliasCol])) ? $this->sanitizeCsvValue($row[$aliasCol]) : null;
            if ($aliasCode !== null && ProductAlias::where('tenant_id', $tenantId)->whereRaw('LOWER(alias_code) = ?', [mb_strtolower($aliasCode)])->exists()) {
                $msg = "Row {$rowNum} ({$name}): Duplicate alias code '{$aliasCode}'.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Alias Code', 'error' => "Duplicate alias code '{$aliasCode}'", 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            $unit = ($unitCol >= 0 && !empty($row[$unitCol])) ? ($this->sanitizeCsvValue($row[$unitCol]) ?? 'box') : 'box';
            if (mb_strlen($unit) > 20) {
                $msg = "Row {$rowNum} ({$name}): Unit '{$unit}' exceeds 20 characters.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Unit', 'error' => "Unit exceeds 20 characters ('{$unit}')", 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            $rawPack = ($packCol >= 0) ? trim((string) ($row[$packCol] ?? '')) : '';
            $reportGroupLabel = ($reportGroupCol >= 0 && !empty($row[$reportGroupCol])) ? $this->sanitizeCsvValue($row[$reportGroupCol]) : null;
            $variantLabel = ($variantCol >= 0 && !empty($row[$variantCol])) ? $this->sanitizeCsvValue($row[$variantCol]) : null;
            $packSize = 1;
            if ($rawPack !== '') {
                if (is_numeric($rawPack)) {
                    if ((int) $rawPack < 1) {
                        $msg = "Row {$rowNum} ({$name}): Pack Size must be a positive integer.";
                        $errors[] = $msg;
                        $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Pack Size', 'error' => "Invalid pack size '{$rawPack}' (must be >= 1)", 'raw' => $rawJoined];
                        $skipped++;
                        continue;
                    }
                    $packSize = (int) $rawPack;
                } elseif ($skuCol >= 0) {
                    // External SKU sheets often put weight/size labels (e.g. "500g", "1L") in Pack_Size
                    if ($variantLabel === null) {
                        $variantLabel = $this->sanitizeCsvValue($rawPack);
                    }
                    $packSize = 1;
                } else {
                    $msg = "Row {$rowNum} ({$name}): Pack Size must be a positive integer.";
                    $errors[] = $msg;
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Pack Size', 'error' => "Invalid pack size '{$rawPack}' (must be >= 1)", 'raw' => $rawJoined];
                    $skipped++;
                    continue;
                }
            }

            $secondaryUnit = ($secUnitCol >= 0 && !empty($row[$secUnitCol])) ? ($this->sanitizeCsvValue($row[$secUnitCol]) ?? 'Nos') : 'Nos';
            if (mb_strlen($secondaryUnit) > 20) {
                $msg = "Row {$rowNum} ({$name}): Secondary unit '{$secondaryUnit}' exceeds 20 characters.";
                $errors[] = $msg;
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Secondary Unit', 'error' => "Secondary unit exceeds 20 characters ('{$secondaryUnit}')", 'raw' => $rawJoined];
                $skipped++;
                continue;
            }

            $currentSort++;
            $sortOrder = ($sortCol >= 0 && !empty($row[$sortCol])) ? (int) trim($row[$sortCol]) : $currentSort;

            try {
                DB::connection('master')->transaction(function () use ($tenantId, $categoryId, $name, $sku, $reportGroupLabel, $variantLabel, $unit, $packSize, $secondaryUnit, $sortOrder, $aliasCode) {
                    $product = Product::create([
                        'tenant_id' => $tenantId,
                        'category_id' => $categoryId,
                        'name' => $name,
                        'sku' => $sku,
                        'report_group_label' => $reportGroupLabel,
                        'variant_label' => $variantLabel,
                        'unit' => $unit,
                        'pack_size' => $packSize,
                        'secondary_unit' => $secondaryUnit,
                        'sort_order' => $sortOrder,
                        'is_active' => true,
                    ]);

                    if (!empty($aliasCode)) {
                        ProductAlias::create([
                            'tenant_id' => $tenantId,
                            'product_id' => $product->id,
                            'alias_code' => $aliasCode,
                            'alias_name' => $name,
                            'source' => 'report_template',
                            'is_primary' => true,
                            'is_active' => true,
                        ]);
                    }
                });

                $imported++;
            } catch (\Throwable $e) {
                $errors[] = "Row {$rowNum} ({$name}): Unable to save record due to a validation or duplicate conflict.";
                $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Record', 'error' => 'Validation or duplicate conflict', 'raw' => $rawJoined];
                $skipped++;
            }
        }

        $errorReportId = $this->storeBulkErrorReport($tenantId, 'products', $errorRows);

        return $this->successResponse([
            'imported' => $imported,
            'skipped' => $skipped,
            'errors' => $errors,
            'error_rows' => $errorRows,
            'error_report_id' => $errorReportId,
            'error_report_url' => $errorReportId ? url("/api/v1/master/bulk-upload/errors/{$errorReportId}") : null,
        ], "Bulk import completed. {$imported} products successfully imported.");
    }

    // --- PARTIES ---
    public function getParties(Request $request): JsonResponse
    {
        $query = Party::with(['beat:id,name', 'area:id,name'])->orderBy('name');
        if ($request->query('beat_id')) {
            $query->where('beat_id', $request->query('beat_id'));
        }
        if ($request->query('area_id')) {
            $query->where('area_id', $request->query('area_id'));
        }
        return $this->successResponse($query->get());
    }

    public function createParty(Request $request): JsonResponse
    {
        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $validated = $request->validate([
            'beat_id' => 'required|string',
            'area_id' => 'nullable|string',
            'name' => 'required|string|max:150',
            'owner_name' => 'nullable|string|max:120',
            'phone' => 'nullable|string|max:20',
            'address' => 'nullable|string|max:255',
        ]);

        $beat = Beat::where('tenant_id', $tenantId)->find($validated['beat_id']);
        if (!$beat) {
            return $this->errorResponse('Invalid route beat for your vendor account.', 403);
        }

        $areaIdInput = isset($validated['area_id']) ? trim((string) $validated['area_id']) : '';
        $area = null;
        if ($areaIdInput !== '') {
            $area = Area::where('tenant_id', $tenantId)
                ->where('beat_id', $beat->id)
                ->find($areaIdInput);
            if (!$area) {
                return $this->errorResponse('Invalid sub-area for this beat.', 403);
            }
        }

        $party = Party::create([
            'tenant_id' => $tenantId,
            'beat_id' => $beat->id,
            'area_id' => $area?->id,
            'name' => $validated['name'],
            'owner_name' => $validated['owner_name'] ?? null,
            'phone' => $validated['phone'] ?? null,
            'address' => $validated['address'] ?? null,
            'is_active' => true,
        ]);

        return $this->successResponse($party->load(['beat:id,name', 'area:id,name']), 'Party created successfully', 201);
    }

    public function updateParty(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $party = Party::where('tenant_id', $tenantId)->find($id);
        if (!$party) {
            return $this->errorResponse('Party not found.', 404);
        }

        $validated = $request->validate([
            'beat_id' => 'required|string',
            'area_id' => 'nullable|string',
            'name' => 'required|string|max:150',
            'owner_name' => 'nullable|string|max:120',
            'phone' => 'nullable|string|max:20',
            'address' => 'nullable|string|max:255',
            'is_active' => 'nullable|boolean',
        ]);

        $beat = Beat::where('tenant_id', $tenantId)->find($validated['beat_id']);
        if (!$beat) {
            return $this->errorResponse('Invalid route beat for your vendor account.', 403);
        }

        $areaIdInput = isset($validated['area_id']) ? trim((string) $validated['area_id']) : '';
        $area = null;
        if ($areaIdInput !== '') {
            $area = Area::where('tenant_id', $tenantId)
                ->where('beat_id', $beat->id)
                ->find($areaIdInput);
            if (!$area) {
                return $this->errorResponse('Invalid sub-area for this beat.', 403);
            }
        }

        $nullableTrim = fn (?string $val): ?string => ($val !== null && trim($val) !== '') ? trim($val) : null;

        $party->update([
            'beat_id' => $beat->id,
            'area_id' => $area?->id,
            'name' => trim($validated['name']),
            'owner_name' => array_key_exists('owner_name', $validated) ? $nullableTrim($validated['owner_name']) : $party->owner_name,
            'phone' => array_key_exists('phone', $validated) ? $nullableTrim($validated['phone']) : $party->phone,
            'address' => array_key_exists('address', $validated) ? $nullableTrim($validated['address']) : $party->address,
            'is_active' => array_key_exists('is_active', $validated)
                ? (bool) $validated['is_active']
                : $party->is_active,
        ]);

        return $this->successResponse($party->fresh(['beat:id,name', 'area:id,name']), 'Party updated successfully');
    }

    public function sampleCsv(): \Illuminate\Http\Response
    {
        $content = "Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\n"
                 . "Sample Store 1,North Market Beat,Sector 1 Commercial Hub,Owner Name,0000000001,Shop 4 Commercial Complex\n"
                 . "Sample Store 2,North Market Beat,Station Road,Owner Name,0000000002,12 Cross Road Market\n"
                 . "Sample Store 3,Central Bazaar Beat,Old City Wholesale Lane,Owner Name,0000000003,Station Road Main Gate\n";

        return response($content, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="beatpilot_parties_template.csv"',
        ]);
    }

    public function bulkUploadParties(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        if ($request->filled('parties') && is_array($request->input('parties'))) {
            $partiesList = $request->input('parties');
            $importedCount = 0;
            $skippedCount = 0;
            $errors = [];
            $errorRows = [];
            $beatCache = [];
            $areaCache = [];

            foreach ($partiesList as $idx => $p) {
                $rowNum = $idx + 1;
                $name = $this->sanitizeCsvValue($p['name'] ?? $p['party_name'] ?? '');
                if (empty($name)) {
                    $skippedCount++;
                    continue;
                }

                $beatName = $this->sanitizeCsvValue($p['beat_name'] ?? $p['beat'] ?? 'General Beat') ?? 'General Beat';
                $rawArea = $this->sanitizeCsvValue($p['area_name'] ?? $p['area'] ?? '');
                $areaName = ($rawArea !== null && trim($rawArea) !== '') ? trim($rawArea) : null;
                $ownerName = $this->sanitizeCsvValue($p['owner_name'] ?? null);
                $phone = $this->sanitizeCsvValue($p['phone'] ?? null);
                $address = $this->sanitizeCsvValue($p['address'] ?? null);

                if (mb_strlen($name) > 150) {
                    $errors[] = "Row {$rowNum} ({$name}): Party name exceeds 150 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => mb_substr($name, 0, 40), 'field' => 'Shop Name', 'error' => 'Max length 150 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }
                if (mb_strlen($beatName) > 150) {
                    $errors[] = "Row {$rowNum} ({$name}): Beat name exceeds 150 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Beat Name', 'error' => 'Max length 150 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }
                if ($areaName !== null && mb_strlen($areaName) > 150) {
                    $errors[] = "Row {$rowNum} ({$name}): Area name exceeds 150 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Area Name', 'error' => 'Max length 150 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }
                if ($ownerName !== null && mb_strlen($ownerName) > 120) {
                    $errors[] = "Row {$rowNum} ({$name}): Owner name exceeds 120 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Owner Name', 'error' => 'Max length 120 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }
                if ($phone !== null && mb_strlen($phone) > 20) {
                    $errors[] = "Row {$rowNum} ({$name}): Phone '{$phone}' exceeds 20 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Phone', 'error' => 'Max length 20 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }
                if ($address !== null && mb_strlen($address) > 255) {
                    $errors[] = "Row {$rowNum} ({$name}): Address exceeds 255 characters.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Address', 'error' => 'Max length 255 characters', 'raw' => $name];
                    $skippedCount++;
                    continue;
                }

                try {
                    $beatKey = mb_strtolower($beatName);
                    if (!isset($beatCache[$beatKey])) {
                        [$beatObj] = $this->firstOrRestoreBeat($tenantId, $beatName);
                        $beatCache[$beatKey] = $beatObj;
                    }
                    $beat = $beatCache[$beatKey];

                    $area = null;
                    if ($areaName !== null) {
                        $areaKey = $beat->id . '|' . mb_strtolower($areaName);
                        if (!isset($areaCache[$areaKey])) {
                            [$areaObj] = $this->firstOrRestoreArea($tenantId, $beat->id, $areaName);
                            $areaCache[$areaKey] = $areaObj;
                        }
                        $area = $areaCache[$areaKey];
                    }

                    Party::create([
                        'tenant_id' => $tenantId,
                        'beat_id' => $beat->id,
                        'area_id' => $area?->id,
                        'name' => $name,
                        'owner_name' => $ownerName,
                        'phone' => $phone,
                        'address' => $address,
                        'is_active' => true,
                    ]);

                    $importedCount++;
                } catch (\Throwable $e) {
                    $errors[] = "Row {$rowNum} ({$name}): Unable to save record due to validation or duplicate conflict.";
                    $errorRows[] = ['row' => $rowNum, 'identifier' => $name, 'field' => 'Record', 'error' => 'Validation or duplicate conflict', 'raw' => $name];
                    $skippedCount++;
                }
            }

            $errorReportId = $this->storeBulkErrorReport($tenantId, 'parties', $errorRows);

            return $this->successResponse([
                'imported' => $importedCount,
                'skipped' => $skippedCount,
                'errors' => $errors,
                'error_rows' => $errorRows,
                'error_report_id' => $errorReportId,
                'error_report_url' => $errorReportId ? url("/api/v1/master/bulk-upload/errors/{$errorReportId}") : null,
            ], "Successfully imported {$importedCount} parties.");
        }

        $rawRows = $this->extractCsvRows($request);
        if (empty($rawRows)) {
            return $this->errorResponse('No CSV data detected. Please upload a CSV file or provide CSV text.', 422);
        }

        // Process CSV with Header Detection
        $headers = array_map(function ($h) {
            return strtolower(trim(preg_replace('/[^a-zA-Z0-9_]/', '', str_replace(' ', '_', $h))));
        }, $rawRows[0]);

        $nameCol = -1;
        $beatCol = -1;
        $areaCol = -1;
        $ownerCol = -1;
        $phoneCol = -1;
        $addrCol = -1;

        foreach ($headers as $colIdx => $header) {
            if (in_array($header, ['shop_name', 'party_name', 'name', 'retailer_name', 'store_name'], true)) {
                $nameCol = $colIdx;
            } elseif (in_array($header, ['beat_name', 'beat', 'route_beat', 'route'], true)) {
                $beatCol = $colIdx;
            } elseif (in_array($header, ['area_name', 'area', 'sub_area'], true)) {
                $areaCol = $colIdx;
            } elseif (in_array($header, ['owner_name', 'owner', 'contact_person', 'proprietor'], true)) {
                $ownerCol = $colIdx;
            } elseif (in_array($header, ['phone', 'mobile', 'contact', 'phone_number'], true)) {
                $phoneCol = $colIdx;
            } elseif (in_array($header, ['address', 'shop_address', 'location'], true)) {
                $addrCol = $colIdx;
            }
        }

        if ($nameCol === -1) $nameCol = 0;
        if ($beatCol === -1 && count($headers) > 1) $beatCol = 1;
        if ($areaCol === -1 && count($headers) > 2) $areaCol = 2;
        if ($ownerCol === -1 && count($headers) > 3) $ownerCol = 3;
        if ($phoneCol === -1 && count($headers) > 4) $phoneCol = 4;
        if ($addrCol === -1 && count($headers) > 5) $addrCol = 5;

        $imported = 0;
        $skipped = 0;
        $errors = [];

        DB::connection('master')->transaction(function () use ($tenantId, $rawRows, $nameCol, $beatCol, $areaCol, $ownerCol, $phoneCol, $addrCol, &$imported, &$skipped, &$errors) {
            $beatCache = [];
            $areaCache = [];

            for ($i = 1; $i < count($rawRows); $i++) {
                $row = $rawRows[$i];
                if (empty($row) || count($row) <= $nameCol) continue;

                $name = $this->sanitizeCsvValue($row[$nameCol] ?? '');
                if (empty($name) || strtolower($name) === 'shop name' || strtolower($name) === 'name') {
                    $skipped++;
                    continue;
                }

                $beatName = ($beatCol >= 0 && !empty($row[$beatCol])) ? ($this->sanitizeCsvValue($row[$beatCol]) ?? 'General Beat') : 'General Beat';
                $rawArea = ($areaCol >= 0 && isset($row[$areaCol]) && trim((string) $row[$areaCol]) !== '') ? $this->sanitizeCsvValue($row[$areaCol]) : null;
                $areaName = ($rawArea !== null && trim($rawArea) !== '') ? trim($rawArea) : null;
                $ownerName = ($ownerCol >= 0 && !empty($row[$ownerCol])) ? $this->sanitizeCsvValue($row[$ownerCol]) : null;
                $phone = ($phoneCol >= 0 && !empty($row[$phoneCol])) ? $this->sanitizeCsvValue($row[$phoneCol]) : null;
                $address = ($addrCol >= 0 && !empty($row[$addrCol])) ? $this->sanitizeCsvValue($row[$addrCol]) : null;

                if (mb_strlen($name) > 150) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Party name exceeds 150 characters.";
                    $skipped++;
                    continue;
                }
                if (mb_strlen($beatName) > 150) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Beat name exceeds 150 characters.";
                    $skipped++;
                    continue;
                }
                if ($areaName !== null && mb_strlen($areaName) > 150) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Area name exceeds 150 characters.";
                    $skipped++;
                    continue;
                }
                if ($ownerName !== null && mb_strlen($ownerName) > 120) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Owner name exceeds 120 characters.";
                    $skipped++;
                    continue;
                }
                if ($phone !== null && mb_strlen($phone) > 20) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Phone '{$phone}' exceeds 20 characters.";
                    $skipped++;
                    continue;
                }
                if ($address !== null && mb_strlen($address) > 255) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Address exceeds 255 characters.";
                    $skipped++;
                    continue;
                }

                try {
                    $beatKey = mb_strtolower($beatName);
                    if (!isset($beatCache[$beatKey])) {
                        [$beatObj] = $this->firstOrRestoreBeat($tenantId, $beatName);
                        $beatCache[$beatKey] = $beatObj;
                    }
                    $beat = $beatCache[$beatKey];

                    $area = null;
                    if ($areaName !== null) {
                        $areaKey = $beat->id . '|' . mb_strtolower($areaName);
                        if (!isset($areaCache[$areaKey])) {
                            [$areaObj] = $this->firstOrRestoreArea($tenantId, $beat->id, $areaName);
                            $areaCache[$areaKey] = $areaObj;
                        }
                        $area = $areaCache[$areaKey];
                    }

                    Party::create([
                        'tenant_id' => $tenantId,
                        'beat_id' => $beat->id,
                        'area_id' => $area?->id,
                        'name' => $name,
                        'owner_name' => $ownerName,
                        'phone' => $phone,
                        'address' => $address,
                        'is_active' => true,
                    ]);

                    $imported++;
                } catch (\Throwable $e) {
                    $errors[] = "Row " . ($i + 1) . " ({$name}): Unable to save record due to validation or duplicate conflict.";
                    $skipped++;
                }
            }
        });

        return $this->successResponse([
            'imported' => $imported,
            'skipped' => $skipped,
            'errors' => $errors,
        ], "Bulk import completed. {$imported} parties successfully imported.");
    }

    // --- EXECUTIVES ---
    public function getExecutives(Request $request): JsonResponse
    {
        $tenantId = $request->user()->tenant_id;
        $query = User::where('role', 'executive')->orderBy('name');
        if ($tenantId && !in_array($request->user()->role, ['super_admin', 'admin'], true)) {
            $query->where('tenant_id', $tenantId);
        }

        $execs = $query->select(['id', 'tenant_id', 'role', 'name', 'username', 'phone', 'is_active', 'last_login_at', 'created_at'])->get();
        return $this->successResponse($execs);
    }

    public function createExecutive(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $validated = $request->validate([
            'name' => 'required|string|max:120',
            'username' => 'required|string|max:60|unique:master.users,username',
            'phone' => 'nullable|string|max:20',
            'password' => 'nullable|string|min:6',
        ]);

        $user = User::create([
            'tenant_id' => $request->user()->tenant_id,
            'role' => 'executive',
            'name' => $validated['name'],
            'username' => $validated['username'],
            'phone' => $validated['phone'] ?? null,
            'password' => !empty($validated['password']) ? Hash::make($validated['password']) : null,
            'is_active' => true,
            'must_change_password' => false,
            'created_by' => $request->user()->id,
        ]);

        return $this->successResponse([
            'id' => $user->id,
            'name' => $user->name,
            'username' => $user->username,
            'role' => $user->role,
            'phone' => $user->phone,
        ], 'Booking executive registered successfully', 201);
    }

    public function updateExecutive(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $user = User::where('tenant_id', $tenantId)
            ->where('role', 'executive')
            ->find($id);
        if (!$user) {
            return $this->errorResponse('Booking executive not found.', 404);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:120',
            'username' => [
                'required',
                'string',
                'max:60',
                Rule::unique('master.users', 'username')->ignore($user->id),
            ],
            'phone' => 'nullable|string|max:20',
            'is_active' => 'nullable|boolean',
        ]);

        $newIsActive = array_key_exists('is_active', $validated)
            ? (bool) $validated['is_active']
            : (bool) $user->is_active;

        $user->update([
            'name' => trim($validated['name']),
            'username' => trim($validated['username']),
            'phone' => array_key_exists('phone', $validated)
                ? (($validated['phone'] !== null && trim($validated['phone']) !== '') ? trim($validated['phone']) : null)
                : $user->phone,
            'is_active' => $newIsActive,
        ]);

        if (!$newIsActive) {
            $user->tokens()->delete();
        }

        return $this->successResponse([
            'id' => $user->id,
            'tenant_id' => $user->tenant_id,
            'role' => $user->role,
            'name' => $user->name,
            'username' => $user->username,
            'phone' => $user->phone,
            'is_active' => (bool) $user->is_active,
            'last_login_at' => $user->last_login_at,
            'created_at' => $user->created_at,
        ], 'Booking executive updated successfully');
    }

    public function forceLogoutExecutive(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $exec = User::where('tenant_id', $tenantId)
            ->where('role', 'executive')
            ->find($id);
        if (!$exec) {
            return $this->errorResponse('Booking executive not found.', 404);
        }

        $exec->forceLogout();

        return $this->successResponse([
            'id' => $exec->id,
            'username' => $exec->username,
        ], "Force logged out {$exec->name}.");
    }

    public function forceLogoutAll(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $tenant = Tenant::find($tenantId);
        if (!$tenant) {
            return $this->errorResponse('Vendor tenant not found.', 404);
        }

        $revokedCount = $tenant->forceLogoutAllUsers(excludeUserId: $request->user()->id);

        return $this->successResponse([
            'revoked_tokens' => $revokedCount,
        ], "All other team sessions ended ({$revokedCount} device token(s) revoked).");
    }

    public function sampleExecutiveCsv(): \Illuminate\Http\Response
    {
        $content = "Full Name,Username,Phone\n"
                 . "Executive One,exec_user_1,0000000001\n"
                 . "Executive Two,exec_user_2,0000000002\n";

        return response($content, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="beatpilot_executives_template.csv"',
        ]);
    }

    public function bulkUploadExecutives(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $this->resolveTenantId($request);
        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $items = [];
        if ($request->filled('executives') && is_array($request->input('executives'))) {
            $items = $request->input('executives');
        } else {
            $rawRows = $this->extractCsvRows($request);
            if (empty($rawRows)) {
                return $this->errorResponse('No CSV data detected. Please upload a CSV file or provide CSV text.', 422);
            }

            $headers = array_map(fn ($h) => strtolower(trim(preg_replace('/[^a-zA-Z0-9_]/', '', str_replace(' ', '_', $h)))), $rawRows[0]);
            $nameCol = -1;
            $userCol = -1;
            $phoneCol = -1;

            foreach ($headers as $colIdx => $header) {
                if (in_array($header, ['full_name', 'name', 'executive_name'], true)) {
                    $nameCol = $colIdx;
                } elseif (in_array($header, ['username', 'user_name', 'login', 'user_id'], true)) {
                    $userCol = $colIdx;
                } elseif (in_array($header, ['phone', 'mobile', 'phone_number', 'contact'], true)) {
                    $phoneCol = $colIdx;
                }
            }

            if ($nameCol === -1) $nameCol = 0;
            if ($userCol === -1 && count($headers) > 1) $userCol = 1;
            if ($phoneCol === -1 && count($headers) > 2) $phoneCol = 2;

            for ($i = 1; $i < count($rawRows); $i++) {
                $row = $rawRows[$i];
                if (empty($row) || count($row) <= max($nameCol, $userCol)) continue;
                $items[] = [
                    'name' => $row[$nameCol] ?? '',
                    'username' => $userCol >= 0 ? ($row[$userCol] ?? '') : '',
                    'phone' => $phoneCol >= 0 ? ($row[$phoneCol] ?? '') : '',
                ];
            }
        }

        $imported = 0;
        $skipped = 0;
        $errors = [];

        foreach ($items as $idx => $item) {
            $name = $this->sanitizeCsvValue($item['name'] ?? '');
            $username = $this->sanitizeCsvValue($item['username'] ?? '');
            $phone = $this->sanitizeCsvValue($item['phone'] ?? '');

            if (empty($name) || empty($username) || in_array(strtolower($name), ['full name', 'name'], true)) {
                $skipped++;
                continue;
            }

            if (!preg_match('/^[a-zA-Z0-9_.-]{3,60}$/', $username)) {
                $errors[] = "Row " . ($idx + 1) . " ({$username}): Invalid username format.";
                $skipped++;
                continue;
            }
            if (mb_strlen($name) > 120) {
                $errors[] = "Row " . ($idx + 1) . " ({$username}): Name exceeds 120 characters.";
                $skipped++;
                continue;
            }
            if ($phone !== null && mb_strlen($phone) > 20) {
                $errors[] = "Row " . ($idx + 1) . " ({$username}): Phone '{$phone}' exceeds 20 characters.";
                $skipped++;
                continue;
            }

            if (User::withoutTenantScope()->where('username', $username)->exists()) {
                $errors[] = "Row " . ($idx + 1) . " ({$username}): Username already exists.";
                $skipped++;
                continue;
            }

            try {
                User::create([
                    'tenant_id' => $tenantId,
                    'role' => 'executive',
                    'name' => $name,
                    'username' => $username,
                    'phone' => $phone,
                    'password' => null,
                    'is_active' => true,
                    'must_change_password' => false,
                    'created_by' => $request->user()->id,
                ]);
                $imported++;
            } catch (\Throwable $e) {
                $errors[] = "Row " . ($idx + 1) . " ({$username}): Unable to save executive record due to validation or duplicate conflict.";
                $skipped++;
            }
        }

        return $this->successResponse([
            'imported' => $imported,
            'skipped' => $skipped,
            'errors' => $errors,
        ], "Bulk import completed. {$imported} executives successfully registered.");
    }
}
