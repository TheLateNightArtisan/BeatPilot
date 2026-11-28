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

        $validated = $request->validate([
            'name' => 'required|string|max:120',
            'code' => 'nullable|string|max:30',
        ]);

        $beat = Beat::create([
            'tenant_id' => $request->user()->tenant_id,
            'name' => $validated['name'],
            'code' => $validated['code'] ?? null,
            'is_active' => true,
        ]);

        return $this->successResponse($beat, 'Beat created successfully', 201);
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

        $validated = $request->validate([
            'beat_id' => 'required|string|exists:master.beats,id',
            'name' => 'required|string|max:120',
        ]);

        $area = Area::create([
            'tenant_id' => $request->user()->tenant_id,
            'beat_id' => $validated['beat_id'],
            'name' => $validated['name'],
            'is_active' => true,
        ]);

        return $this->successResponse($area, 'Area created successfully', 201);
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

        $validated = $request->validate([
            'name' => 'required|string|max:150',
            'unit' => 'nullable|string|max:30',
            'pack_size' => 'nullable|integer|min:1',
            'secondary_unit' => 'nullable|string|max:20',
            'sort_order' => 'nullable|integer',
        ]);

        $product = Product::create([
            'tenant_id' => $request->user()->tenant_id,
            'name' => $validated['name'],
            'unit' => $validated['unit'] ?? 'Bag',
            'pack_size' => $validated['pack_size'] ?? 1,
            'secondary_unit' => $validated['secondary_unit'] ?? 'Nos',
            'sort_order' => $validated['sort_order'] ?? 0,
            'is_active' => true,
        ]);

        return $this->successResponse($product, 'Product created successfully', 201);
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

        $tenantId = $request->user()->tenant_id;
        if (empty($tenantId) && $request->user()->isSuperAdmin()) {
            $firstTenant = Tenant::where('status', 'active')->first();
            $tenantId = $firstTenant ? $firstTenant->id : null;
        }

        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $rawRows = [];

        if ($request->hasFile('csv_file')) {
            $file = $request->file('csv_file');
            $handle = fopen($file->getRealPath(), 'r');
            if ($handle !== false) {
                while (($line = fgetcsv($handle, 2048, ',')) !== false) {
                    $rawRows[] = $line;
                }
                fclose($handle);
            }
        } elseif ($request->filled('csv_text')) {
            $lines = explode("\n", str_replace(["\r\n", "\r"], "\n", $request->input('csv_text')));
            foreach ($lines as $line) {
                if (trim($line) === '') continue;
                $rawRows[] = str_getcsv($line);
            }
        } elseif ($request->filled('products') && is_array($request->input('products'))) {
            $productsList = $request->input('products');
            $importedCount = 0;
            $maxSort = (int) Product::where('tenant_id', $tenantId)->max('sort_order');

            foreach ($productsList as $p) {
                $name = trim($p['name'] ?? $p['product_name'] ?? '');
                if (empty($name)) continue;

                $maxSort++;
                Product::create([
                    'tenant_id' => $tenantId,
                    'name' => $name,
                    'unit' => $p['unit'] ?? 'box',
                    'pack_size' => isset($p['pack_size']) ? (int) $p['pack_size'] : 1,
                    'secondary_unit' => $p['secondary_unit'] ?? 'Nos',
                    'sort_order' => isset($p['sort_order']) ? (int) $p['sort_order'] : $maxSort,
                    'is_active' => true,
                ]);

                $importedCount++;
            }

            return $this->successResponse([
                'imported' => $importedCount,
            ], "Successfully imported {$importedCount} products.");
        }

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

            $name = trim($row[$nameCol] ?? '');
            if (empty($name) || strtolower($name) === 'product name' || strtolower($name) === 'name' || strtolower($name) === 'item name') {
                $skipped++;
                continue;
            }

            $unit = ($unitCol >= 0 && !empty($row[$unitCol])) ? trim($row[$unitCol]) : 'box';
            $packSize = ($packCol >= 0 && !empty($row[$packCol])) ? (int) trim($row[$packCol]) : 1;
            if ($packSize < 1) $packSize = 1;
            $secondaryUnit = ($secUnitCol >= 0 && !empty($row[$secUnitCol])) ? trim($row[$secUnitCol]) : 'Nos';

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
        $tenantId = $request->user()->tenant_id;
        if (empty($tenantId) && $request->user()->isSuperAdmin()) {
            $firstTenant = Tenant::where('status', 'active')->first();
            $tenantId = $firstTenant ? $firstTenant->id : null;
        }

        $validated = $request->validate([
            'beat_id' => 'required|string|exists:master.beats,id',
            'area_id' => 'required|string|exists:master.areas,id',
            'name' => 'required|string|max:150',
            'owner_name' => 'nullable|string|max:120',
            'phone' => 'nullable|string|max:20',
            'address' => 'nullable|string|max:255',
        ]);

        $party = Party::create([
            'tenant_id' => $tenantId,
            'beat_id' => $validated['beat_id'],
            'area_id' => $validated['area_id'],
            'name' => $validated['name'],
            'owner_name' => $validated['owner_name'] ?? null,
            'phone' => $validated['phone'] ?? null,
            'address' => $validated['address'] ?? null,
            'is_active' => true,
        ]);

        return $this->successResponse($party, 'Party created successfully', 201);
    }

    public function sampleCsv(): \Illuminate\Http\Response
    {
        $content = "Shop Name,Beat Name,Area Name,Owner Name,Phone,Address\n"
                 . "Ganesh Provision Store,North Market Beat,Sector 1 Commercial Hub,Ramesh Patel,9825011223,Shop 4 Commercial Complex\n"
                 . "Krishna Kirana,North Market Beat,Station Road,Kishore Kumar,9879033445,12 Cross Road Near Bank\n"
                 . "Mahadev Supermart,Central Bazaar Beat,Old City Wholesale Lane,Hareshbhai,9426055667,Station Road Opp Gate\n";

        return response($content, 200, [
            'Content-Type' => 'text/csv',
            'Content-Disposition' => 'attachment; filename="beatpilot_parties_template.csv"',
        ]);
    }

    public function bulkUploadParties(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $tenantId = $request->user()->tenant_id;
        if (empty($tenantId) && $request->user()->isSuperAdmin()) {
            $firstTenant = Tenant::where('status', 'active')->first();
            $tenantId = $firstTenant ? $firstTenant->id : null;
        }

        if (empty($tenantId)) {
            return $this->errorResponse('No active vendor tenant associated with this account.', 422);
        }

        $rawRows = [];

        if ($request->hasFile('csv_file')) {
            $file = $request->file('csv_file');
            $handle = fopen($file->getRealPath(), 'r');
            if ($handle !== false) {
                while (($line = fgetcsv($handle, 2048, ',')) !== false) {
                    $rawRows[] = $line;
                }
                fclose($handle);
            }
        } elseif ($request->filled('csv_text')) {
            $lines = explode("\n", str_replace(["\r\n", "\r"], "\n", $request->input('csv_text')));
            foreach ($lines as $line) {
                if (trim($line) === '') continue;
                $rawRows[] = str_getcsv($line);
            }
        } elseif ($request->filled('parties') && is_array($request->input('parties'))) {
            $partiesList = $request->input('parties');
            $importedCount = 0;

            foreach ($partiesList as $p) {
                $name = trim($p['name'] ?? $p['party_name'] ?? '');
                if (empty($name)) continue;

                $beatName = trim($p['beat_name'] ?? $p['beat'] ?? 'General Beat');
                $areaName = trim($p['area_name'] ?? $p['area'] ?? 'Main Area');

                $beat = Beat::firstOrCreate(
                    ['tenant_id' => $tenantId, 'name' => $beatName],
                    ['id' => (string) Str::uuid(), 'is_active' => true]
                );

                $area = Area::firstOrCreate(
                    ['tenant_id' => $tenantId, 'beat_id' => $beat->id, 'name' => $areaName],
                    ['id' => (string) Str::uuid(), 'is_active' => true]
                );

                Party::create([
                    'tenant_id' => $tenantId,
                    'beat_id' => $beat->id,
                    'area_id' => $area->id,
                    'name' => $name,
                    'owner_name' => $p['owner_name'] ?? null,
                    'phone' => $p['phone'] ?? null,
                    'address' => $p['address'] ?? null,
                    'is_active' => true,
                ]);

                $importedCount++;
            }

            return $this->successResponse([
                'imported' => $importedCount,
            ], "Successfully imported {$importedCount} parties.");
        }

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

        for ($i = 1; $i < count($rawRows); $i++) {
            $row = $rawRows[$i];
            if (empty($row) || count($row) <= $nameCol) continue;

            $name = trim($row[$nameCol] ?? '');
            if (empty($name) || strtolower($name) === 'shop name' || strtolower($name) === 'name') {
                $skipped++;
                continue;
            }

            $beatName = ($beatCol >= 0 && !empty($row[$beatCol])) ? trim($row[$beatCol]) : 'General Beat';
            $areaName = ($areaCol >= 0 && !empty($row[$areaCol])) ? trim($row[$areaCol]) : 'Main Area';
            $ownerName = ($ownerCol >= 0 && !empty($row[$ownerCol])) ? trim($row[$ownerCol]) : null;
            $phone = ($phoneCol >= 0 && !empty($row[$phoneCol])) ? trim($row[$phoneCol]) : null;
            $address = ($addrCol >= 0 && !empty($row[$addrCol])) ? trim($row[$addrCol]) : null;

            try {
                $beat = Beat::firstOrCreate(
                    ['tenant_id' => $tenantId, 'name' => $beatName],
                    ['id' => (string) Str::uuid(), 'is_active' => true]
                );

                $area = Area::firstOrCreate(
                    ['tenant_id' => $tenantId, 'beat_id' => $beat->id, 'name' => $areaName],
                    ['id' => (string) Str::uuid(), 'is_active' => true]
                );

                Party::create([
                    'tenant_id' => $tenantId,
                    'beat_id' => $beat->id,
                    'area_id' => $area->id,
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
}
