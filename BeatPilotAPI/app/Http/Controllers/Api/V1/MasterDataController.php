<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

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
        $tenantId = $request->user()->tenant_id;
        if (empty($tenantId) && $request->user()->isSuperAdmin()) {
            $firstTenant = Tenant::where('status', 'active')->first();
            $tenantId = $firstTenant ? $firstTenant->id : null;
        }
        return $tenantId;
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
     * Parse uploaded CSV file (max 2 MB) or pasted CSV text into bounded row arrays.
     */
    protected function extractCsvRows(Request $request, int $maxRows = 1000): array
    {
        $rawRows = [];
        if ($request->hasFile('csv_file')) {
            $request->validate([
                'csv_file' => 'file|max:2048|mimes:csv,txt',
            ]);
            $file = $request->file('csv_file');
            $handle = fopen($file->getRealPath(), 'r');
            if ($handle !== false) {
                while (($line = fgetcsv($handle, 2048, ',')) !== false && count($rawRows) < $maxRows) {
                    $rawRows[] = $line;
                }
                fclose($handle);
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

        if ($tenantId && !in_array($request->user()->role, ['super_admin', 'admin'], true)) {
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
            $beatName = $this->sanitizeCsvValue($item['beat_name'] ?? $item['name'] ?? '');
            if (empty($beatName) || in_array(strtolower($beatName), ['beat name', 'name'], true)) {
                $skipped++;
                continue;
            }
            $code = $this->sanitizeCsvValue($item['code'] ?? $item['beat_code'] ?? '');
            $areaName = $this->sanitizeCsvValue($item['area_name'] ?? $item['area'] ?? '');

            try {
                $beat = Beat::where('tenant_id', $tenantId)->where('name', $beatName)->first();
                if (!$beat) {
                    $beat = Beat::create([
                        'tenant_id' => $tenantId,
                        'name' => $beatName,
                        'code' => $code,
                        'is_active' => true,
                    ]);
                    $beatsCreated++;
                } elseif ($code && empty($beat->code)) {
                    $beat->code = $code;
                    $beat->save();
                }

                if (!empty($areaName)) {
                    $area = Area::where('tenant_id', $tenantId)
                        ->where('beat_id', $beat->id)
                        ->where('name', $areaName)
                        ->first();
                    if (!$area) {
                        Area::create([
                            'tenant_id' => $tenantId,
                            'beat_id' => $beat->id,
                            'name' => $areaName,
                            'is_active' => true,
                        ]);
                        $areasCreated++;
                    }
                }
            } catch (\Throwable $e) {
                $errors[] = "Row " . ($idx + 1) . " ({$beatName}): " . $e->getMessage();
                $skipped++;
            }
        }

        return $this->successResponse([
            'imported' => $beatsCreated + $areasCreated,
            'beats_created' => $beatsCreated,
            'areas_created' => $areasCreated,
            'skipped' => $skipped,
            'errors' => $errors,
        ], "Import completed: {$beatsCreated} beats and {$areasCreated} areas added.");
    }

    // --- PRODUCTS ---
    public function getProducts(Request $request): JsonResponse
    {
        $products = Product::orderBy('sort_order')->orderBy('name')->get();
        return $this->successResponse($products);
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
            'unit' => 'nullable|string|max:30',
            'pack_size' => 'nullable|integer|min:1',
            'secondary_unit' => 'nullable|string|max:20',
            'sort_order' => 'nullable|integer',
        ]);

        $shortName = isset($validated['short_name']) && trim($validated['short_name']) !== ''
            ? trim($validated['short_name'])
            : null;

        $product = Product::create([
            'tenant_id' => $tenantId,
            'name' => trim($validated['name']),
            'short_name' => $shortName,
            'unit' => $validated['unit'] ?? 'Bag',
            'pack_size' => $validated['pack_size'] ?? 1,
            'secondary_unit' => $validated['secondary_unit'] ?? 'Nos',
            'sort_order' => $validated['sort_order'] ?? 0,
            'is_active' => true,
        ]);

        return $this->successResponse($product, 'Product created successfully', 201);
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
            'unit' => 'nullable|string|max:30',
            'pack_size' => 'nullable|integer|min:1',
            'secondary_unit' => 'nullable|string|max:20',
            'sort_order' => 'nullable|integer',
            'is_active' => 'nullable|boolean',
        ]);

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

        return $this->successResponse($product->fresh(), 'Product updated successfully');
    }

    public function sampleProductCsv(): \Illuminate\Http\Response
    {
        $content = "Product Name,Unit,Pack Size,Secondary Unit,Display Order\n"
                 . "Basmati Rice 5kg Box,box,1,Nos,1\n"
                 . "Refined Sunflower Oil 1L Pouch,box,12,Pouch,2\n"
                 . "Toor Dal Super 1kg Pack,box,20,Pack,3\n"
                 . "Premium Tea Leaves 500g,case,24,Pouch,4\n"
                 . "Sugar Crystal Pure 1kg,bag,50,Pack,5\n";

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
            $maxSort = (int) Product::where('tenant_id', $tenantId)->max('sort_order');

            foreach ($productsList as $p) {
                $name = $this->sanitizeCsvValue($p['name'] ?? $p['product_name'] ?? '');
                if (empty($name)) continue;

                $maxSort++;
                Product::create([
                    'tenant_id' => $tenantId,
                    'name' => $name,
                    'unit' => $this->sanitizeCsvValue($p['unit'] ?? 'box') ?? 'box',
                    'pack_size' => max(1, isset($p['pack_size']) ? (int) $p['pack_size'] : 1),
                    'secondary_unit' => $this->sanitizeCsvValue($p['secondary_unit'] ?? 'Nos') ?? 'Nos',
                    'sort_order' => isset($p['sort_order']) ? (int) $p['sort_order'] : $maxSort,
                    'is_active' => true,
                ]);

                $importedCount++;
            }

            return $this->successResponse([
                'imported' => $importedCount,
            ], "Successfully imported {$importedCount} products.");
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
        $unitCol = -1;
        $packCol = -1;
        $secUnitCol = -1;
        $sortCol = -1;

        foreach ($headers as $colIdx => $header) {
            if (in_array($header, ['product_name', 'name', 'item_name', 'product', 'item', 'title'], true)) {
                $nameCol = $colIdx;
            } elseif (in_array($header, ['unit', 'order_unit', 'packaging_unit', 'uom'], true)) {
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
        if ($unitCol === -1 && count($headers) > 1) $unitCol = 1;
        if ($packCol === -1 && count($headers) > 2) $packCol = 2;
        if ($secUnitCol === -1 && count($headers) > 3) $secUnitCol = 3;
        if ($sortCol === -1 && count($headers) > 4) $sortCol = 4;

        $imported = 0;
        $skipped = 0;
        $errors = [];
        $currentSort = (int) Product::where('tenant_id', $tenantId)->max('sort_order');

        for ($i = 1; $i < count($rawRows); $i++) {
            $row = $rawRows[$i];
            if (empty($row) || count($row) <= $nameCol) continue;

            $name = $this->sanitizeCsvValue($row[$nameCol] ?? '');
            if (empty($name) || strtolower($name) === 'product name' || strtolower($name) === 'name' || strtolower($name) === 'item name') {
                $skipped++;
                continue;
            }

            $unit = ($unitCol >= 0 && !empty($row[$unitCol])) ? ($this->sanitizeCsvValue($row[$unitCol]) ?? 'box') : 'box';
            $packSize = ($packCol >= 0 && !empty($row[$packCol])) ? (int) trim($row[$packCol]) : 1;
            if ($packSize < 1) $packSize = 1;
            $secondaryUnit = ($secUnitCol >= 0 && !empty($row[$secUnitCol])) ? ($this->sanitizeCsvValue($row[$secUnitCol]) ?? 'Nos') : 'Nos';

            $currentSort++;
            $sortOrder = ($sortCol >= 0 && !empty($row[$sortCol])) ? (int) trim($row[$sortCol]) : $currentSort;

            try {
                Product::create([
                    'tenant_id' => $tenantId,
                    'name' => $name,
                    'unit' => $unit,
                    'pack_size' => $packSize,
                    'secondary_unit' => $secondaryUnit,
                    'sort_order' => $sortOrder,
                    'is_active' => true,
                ]);

                $imported++;
            } catch (\Throwable $e) {
                $errors[] = "Row " . ($i + 1) . " ({$name}): " . $e->getMessage();
                $skipped++;
            }
        }

        return $this->successResponse([
            'imported' => $imported,
            'skipped' => $skipped,
            'errors' => $errors,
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

            DB::connection('master')->transaction(function () use ($tenantId, $partiesList, &$importedCount) {
                $beatCache = [];
                $areaCache = [];

                foreach ($partiesList as $p) {
                    $name = $this->sanitizeCsvValue($p['name'] ?? $p['party_name'] ?? '');
                    if (empty($name)) continue;

                    $beatName = $this->sanitizeCsvValue($p['beat_name'] ?? $p['beat'] ?? 'General Beat') ?? 'General Beat';
                    $rawArea = $this->sanitizeCsvValue($p['area_name'] ?? $p['area'] ?? '');
                    $areaName = ($rawArea !== null && trim($rawArea) !== '') ? trim($rawArea) : null;

                    $beatKey = mb_strtolower($beatName);
                    if (!isset($beatCache[$beatKey])) {
                        $beatCache[$beatKey] = Beat::firstOrCreate(
                            ['tenant_id' => $tenantId, 'name' => $beatName],
                            ['id' => (string) Str::uuid(), 'is_active' => true]
                        );
                    }
                    $beat = $beatCache[$beatKey];

                    $area = null;
                    if ($areaName !== null) {
                        $areaKey = $beat->id . '|' . mb_strtolower($areaName);
                        if (!isset($areaCache[$areaKey])) {
                            $areaCache[$areaKey] = Area::firstOrCreate(
                                ['tenant_id' => $tenantId, 'beat_id' => $beat->id, 'name' => $areaName],
                                ['id' => (string) Str::uuid(), 'is_active' => true]
                            );
                        }
                        $area = $areaCache[$areaKey];
                    }

                    Party::create([
                        'tenant_id' => $tenantId,
                        'beat_id' => $beat->id,
                        'area_id' => $area?->id,
                        'name' => $name,
                        'owner_name' => $this->sanitizeCsvValue($p['owner_name'] ?? null),
                        'phone' => $this->sanitizeCsvValue($p['phone'] ?? null),
                        'address' => $this->sanitizeCsvValue($p['address'] ?? null),
                        'is_active' => true,
                    ]);

                    $importedCount++;
                }
            });

            return $this->successResponse([
                'imported' => $importedCount,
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

                try {
                    $beatKey = mb_strtolower($beatName);
                    if (!isset($beatCache[$beatKey])) {
                        $beatCache[$beatKey] = Beat::firstOrCreate(
                            ['tenant_id' => $tenantId, 'name' => $beatName],
                            ['id' => (string) Str::uuid(), 'is_active' => true]
                        );
                    }
                    $beat = $beatCache[$beatKey];

                    $area = null;
                    if ($areaName !== null) {
                        $areaKey = $beat->id . '|' . mb_strtolower($areaName);
                        if (!isset($areaCache[$areaKey])) {
                            $areaCache[$areaKey] = Area::firstOrCreate(
                                ['tenant_id' => $tenantId, 'beat_id' => $beat->id, 'name' => $areaName],
                                ['id' => (string) Str::uuid(), 'is_active' => true]
                            );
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
                    $errors[] = "Row " . ($i + 1) . " ({$name}): " . $e->getMessage();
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
                $errors[] = "Row " . ($idx + 1) . " ({$username}): " . $e->getMessage();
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
