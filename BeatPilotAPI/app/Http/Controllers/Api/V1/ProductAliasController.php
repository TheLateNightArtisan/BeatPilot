<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Product;
use App\Models\ProductAlias;
use App\Models\Tenant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProductAliasController extends Controller
{
    protected function resolveTenantId(Request $request): ?string
    {
        $user = $request->user();
        if ($user->isSuperAdmin()) {
            $requestedTenantId = trim((string) $request->input('tenant_id', ''));
            if ($requestedTenantId !== '') {
                return Tenant::where('id', $requestedTenantId)->where('status', 'active')->value('id');
            }
            return $user->tenant_id ?: Tenant::where('status', 'active')->value('id');
        }
        return $user->tenant_id;
    }

    protected function checkManagerOrAdmin(Request $request): ?JsonResponse
    {
        if (!in_array($request->user()->role, ['super_admin', 'admin', 'manager'], true)) {
            return response()->json([
                'status' => 'error',
                'message' => 'Unauthorized. Manager or Admin role required.',
            ], 403);
        }
        return null;
    }

    /**
     * GET /api/v1/master/products/lookup?q=...
     * Search products by name, short_name, SKU, or vendor alias code/name.
     */
    public function lookup(Request $request): JsonResponse
    {
        $tenantId = $this->resolveTenantId($request);
        if (!$tenantId) {
            return response()->json(['status' => 'success', 'data' => []]);
        }

        $q = trim((string) $request->query('q', ''));
        if ($q === '') {
            return response()->json(['status' => 'success', 'data' => []]);
        }

        $like = '%' . addcslashes($q, '%_\\') . '%';

        $products = Product::where('tenant_id', $tenantId)
            ->with(['category:id,name,code,color_hex', 'aliases' => fn ($aq) => $aq->where('is_active', true)])
            ->where(function ($query) use ($like, $q) {
                $query->where('name', 'like', $like)
                    ->orWhere('short_name', 'like', $like)
                    ->orWhere('sku', 'like', $like)
                    ->orWhereRaw('LOWER(sku) = ?', [mb_strtolower($q)])
                    ->orWhereHas('aliases', function ($aq) use ($like, $q) {
                        $aq->where('is_active', true)
                            ->where(function ($sub) use ($like, $q) {
                                $sub->where('alias_code', 'like', $like)
                                    ->orWhereRaw('LOWER(alias_code) = ?', [mb_strtolower($q)])
                                    ->orWhere('alias_name', 'like', $like);
                            });
                    });
            })
            ->orderBy('sort_order')
            ->orderBy('name')
            ->limit(50)
            ->get();

        return response()->json([
            'status' => 'success',
            'data' => $products,
        ]);
    }

    public function index(Request $request, string $productId): JsonResponse
    {
        $tenantId = $this->resolveTenantId($request);
        $product = Product::where('tenant_id', $tenantId)->find($productId);
        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }

        $aliases = ProductAlias::where('tenant_id', $tenantId)
            ->where('product_id', $product->id)
            ->orderByDesc('is_primary')
            ->orderBy('alias_code')
            ->get();

        return response()->json([
            'status' => 'success',
            'data' => $aliases,
        ]);
    }

    public function store(Request $request, string $productId): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) {
            return $res;
        }
        $tenantId = $this->resolveTenantId($request);
        $product = Product::where('tenant_id', $tenantId)->find($productId);
        if (!$product) {
            return response()->json(['status' => 'error', 'message' => 'Product not found.'], 404);
        }

        $validated = $request->validate([
            'alias_code' => 'required|string|max:100',
            'alias_name' => 'nullable|string|max:150',
            'source' => 'nullable|string|in:report_template,vendor,legacy',
            'is_primary' => 'nullable|boolean',
        ]);

        $aliasCode = trim($validated['alias_code']);

        // Conflict check against existing aliases within the same tenant (case-insensitive)
        $existingAlias = ProductAlias::where('tenant_id', $tenantId)
            ->whereRaw('LOWER(alias_code) = ?', [mb_strtolower($aliasCode)])
            ->first();
        if ($existingAlias) {
            return response()->json([
                'status' => 'error',
                'message' => 'Alias code already mapped to another product in your catalog.',
                'conflict_product_id' => $existingAlias->product_id,
            ], 422);
        }

        // Conflict check against another product's canonical SKU
        $skuConflict = Product::where('tenant_id', $tenantId)
            ->where('id', '!=', $product->id)
            ->whereNotNull('sku')
            ->whereRaw('LOWER(sku) = ?', [mb_strtolower($aliasCode)])
            ->first();
        if ($skuConflict) {
            return response()->json([
                'status' => 'error',
                'message' => 'Alias code conflicts with the SKU of another product (' . $skuConflict->name . ').',
            ], 422);
        }

        $isPrimary = (bool) ($validated['is_primary'] ?? false);
        if ($isPrimary) {
            ProductAlias::where('tenant_id', $tenantId)
                ->where('product_id', $product->id)
                ->update(['is_primary' => false]);
        }

        $alias = ProductAlias::create([
            'tenant_id' => $tenantId,
            'product_id' => $product->id,
            'alias_code' => $aliasCode,
            'alias_name' => isset($validated['alias_name']) ? trim($validated['alias_name']) : null,
            'source' => $validated['source'] ?? 'vendor',
            'is_primary' => $isPrimary,
            'is_active' => true,
        ]);

        return response()->json([
            'status' => 'success',
            'message' => 'Product alias created successfully.',
            'data' => $alias,
        ], 201);
    }

    public function destroy(Request $request, string $productId, string $aliasId): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) {
            return $res;
        }
        $tenantId = $this->resolveTenantId($request);
        $alias = ProductAlias::where('tenant_id', $tenantId)
            ->where('product_id', $productId)
            ->find($aliasId);
        if (!$alias) {
            return response()->json(['status' => 'error', 'message' => 'Alias not found.'], 404);
        }

        $alias->delete();

        return response()->json([
            'status' => 'success',
            'message' => 'Product alias removed successfully.',
        ]);
    }
}
