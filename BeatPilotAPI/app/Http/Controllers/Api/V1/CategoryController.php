<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\Product;
use App\Models\Tenant;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class CategoryController extends Controller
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

    public function index(Request $request): JsonResponse
    {
        $tenantId = $this->resolveTenantId($request);
        if (!$tenantId) {
            return response()->json(['status' => 'success', 'data' => []]);
        }

        $query = Category::where('tenant_id', $tenantId)
            ->withCount('products')
            ->orderBy('sort_order')
            ->orderBy('name');

        if ($request->boolean('active_only', false)) {
            $query->where('is_active', true);
        }
        if ($request->filled('parent_id')) {
            $query->where('parent_id', $request->input('parent_id'));
        }
        if ($request->boolean('tree', false)) {
            $all = $query->get();
            $tree = $this->buildTree($all);
            return response()->json(['status' => 'success', 'data' => $tree]);
        }

        return response()->json(['status' => 'success', 'data' => $query->get()]);
    }

    public function store(Request $request): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) {
            return $res;
        }
        $tenantId = $this->resolveTenantId($request);
        if (!$tenantId) {
            return response()->json(['status' => 'error', 'message' => 'No active vendor tenant found.'], 422);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:120',
            'code' => [
                'nullable',
                'string',
                'max:40',
                Rule::unique('master.categories', 'code')->where('tenant_id', $tenantId),
            ],
            'parent_id' => 'nullable|string|max:36',
            'color_hex' => ['nullable', 'string', 'regex:/^#[0-9A-Fa-f]{6}$/'],
            'sort_order' => 'nullable|integer|min:0|max:32000',
            'is_active' => 'nullable|boolean',
        ]);

        $name = trim($validated['name']);
        $parentId = !empty($validated['parent_id']) ? trim($validated['parent_id']) : null;

        if ($parentId) {
            $parent = Category::where('tenant_id', $tenantId)->find($parentId);
            if (!$parent) {
                return response()->json(['status' => 'error', 'message' => 'Parent category not found in your organization.'], 422);
            }
        }

        // Guard duplicate sibling name (handles NULL parent_id safely across MySQL/SQLite)
        $dupExists = Category::where('tenant_id', $tenantId)
            ->whereRaw('LOWER(name) = ?', [mb_strtolower($name)])
            ->when($parentId === null, fn ($q) => $q->whereNull('parent_id'), fn ($q) => $q->where('parent_id', $parentId))
            ->exists();
        if ($dupExists) {
            return response()->json(['status' => 'error', 'message' => 'A category with this name already exists at this level.'], 422);
        }

        $category = Category::create([
            'tenant_id' => $tenantId,
            'parent_id' => $parentId,
            'name' => $name,
            'code' => !empty($validated['code']) ? strtoupper(trim($validated['code'])) : null,
            'color_hex' => $validated['color_hex'] ?? '#2B4C7E',
            'sort_order' => $validated['sort_order'] ?? 0,
            'is_active' => $validated['is_active'] ?? true,
        ]);

        return response()->json([
            'status' => 'success',
            'message' => 'Category created successfully.',
            'data' => $category,
        ], 201);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) {
            return $res;
        }
        $tenantId = $this->resolveTenantId($request);
        $category = Category::where('tenant_id', $tenantId)->find($id);
        if (!$category) {
            return response()->json(['status' => 'error', 'message' => 'Category not found.'], 404);
        }

        $validated = $request->validate([
            'name' => 'sometimes|required|string|max:120',
            'code' => [
                'nullable',
                'string',
                'max:40',
                Rule::unique('master.categories', 'code')->where('tenant_id', $tenantId)->ignore($category->id),
            ],
            'parent_id' => 'nullable|string|max:36',
            'color_hex' => ['nullable', 'string', 'regex:/^#[0-9A-Fa-f]{6}$/'],
            'sort_order' => 'nullable|integer|min:0|max:32000',
            'is_active' => 'nullable|boolean',
        ]);

        $newName = array_key_exists('name', $validated) ? trim($validated['name']) : $category->name;
        $newParentId = array_key_exists('parent_id', $validated)
            ? (!empty($validated['parent_id']) ? trim($validated['parent_id']) : null)
            : $category->parent_id;

        if ($newParentId === $category->id) {
            return response()->json(['status' => 'error', 'message' => 'A category cannot be its own parent.'], 422);
        }
        if ($newParentId) {
            $parent = Category::where('tenant_id', $tenantId)->find($newParentId);
            if (!$parent) {
                return response()->json(['status' => 'error', 'message' => 'Parent category not found in your organization.'], 422);
            }
            if ($this->createsCycle($tenantId, $category->id, $newParentId)) {
                return response()->json(['status' => 'error', 'message' => 'Invalid hierarchy: circular parent-child relationship detected.'], 422);
            }
        }

        $dupExists = Category::where('tenant_id', $tenantId)
            ->where('id', '!=', $category->id)
            ->whereRaw('LOWER(name) = ?', [mb_strtolower($newName)])
            ->when($newParentId === null, fn ($q) => $q->whereNull('parent_id'), fn ($q) => $q->where('parent_id', $newParentId))
            ->exists();
        if ($dupExists) {
            return response()->json(['status' => 'error', 'message' => 'Another category with this name already exists at this level.'], 422);
        }

        $category->update([
            'name' => $newName,
            'code' => array_key_exists('code', $validated)
                ? (!empty($validated['code']) ? strtoupper(trim($validated['code'])) : null)
                : $category->code,
            'parent_id' => $newParentId,
            'color_hex' => array_key_exists('color_hex', $validated) ? $validated['color_hex'] : $category->color_hex,
            'sort_order' => array_key_exists('sort_order', $validated) ? (int) $validated['sort_order'] : $category->sort_order,
            'is_active' => array_key_exists('is_active', $validated) ? (bool) $validated['is_active'] : $category->is_active,
        ]);

        return response()->json([
            'status' => 'success',
            'message' => 'Category updated successfully.',
            'data' => $category->fresh(),
        ]);
    }

    public function deactivate(Request $request, string $id): JsonResponse
    {
        if ($res = $this->checkManagerOrAdmin($request)) {
            return $res;
        }
        $tenantId = $this->resolveTenantId($request);
        $category = Category::where('tenant_id', $tenantId)->find($id);
        if (!$category) {
            return response()->json(['status' => 'error', 'message' => 'Category not found.'], 404);
        }

        $activeChildren = Category::where('tenant_id', $tenantId)
            ->where('parent_id', $category->id)
            ->where('is_active', true)
            ->count();
        if ($activeChildren > 0 && !$request->boolean('force', false)) {
            return response()->json([
                'status' => 'error',
                'message' => 'Category has active sub-categories. Deactivate them first or pass force=true.',
            ], 422);
        }

        $category->update(['is_active' => false]);

        $assignedCount = Product::where('tenant_id', $tenantId)->where('category_id', $category->id)->count();

        return response()->json([
            'status' => 'success',
            'message' => 'Category deactivated successfully.',
            'data' => [
                'category' => $category->fresh(),
                'assigned_products_count' => $assignedCount,
            ],
        ]);
    }

    protected function createsCycle(string $tenantId, string $categoryId, string $candidateParentId): bool
    {
        $currentId = $candidateParentId;
        $visited = [$categoryId];
        while ($currentId) {
            if (in_array($currentId, $visited, true)) {
                return true;
            }
            $visited[] = $currentId;
            $currentId = Category::where('tenant_id', $tenantId)->where('id', $currentId)->value('parent_id');
        }
        return false;
    }

    protected function buildTree($categories, ?string $parentId = null): array
    {
        $branch = [];
        foreach ($categories as $cat) {
            if ($cat->parent_id === $parentId) {
                $item = $cat->toArray();
                $item['children'] = $this->buildTree($categories, $cat->id);
                $branch[] = $item;
            }
        }
        return $branch;
    }
}
