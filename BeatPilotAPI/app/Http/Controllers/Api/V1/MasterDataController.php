<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Product;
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
        if ($res = $this->checkManagerOrAdmin($request)) return $res;

        $validated = $request->validate([
            'beat_id' => 'required|string|exists:master.beats,id',
            'area_id' => 'required|string|exists:master.areas,id',
            'name' => 'required|string|max:150',
            'owner_name' => 'nullable|string|max:120',
            'phone' => 'nullable|string|max:20',
            'address' => 'nullable|string|max:255',
        ]);

        $party = Party::create([
            'tenant_id' => $request->user()->tenant_id,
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
