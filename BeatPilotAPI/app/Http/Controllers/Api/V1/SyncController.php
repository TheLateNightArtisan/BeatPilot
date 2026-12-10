<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Area;
use App\Models\Beat;
use App\Models\Device;
use App\Models\Party;
use App\Models\Product;
use App\Models\Tenant;
use App\Models\User;
use App\Services\BookingSyncService;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SyncController extends Controller
{
    use ApiResponseTrait;

    public function __construct(
        protected BookingSyncService $bookingSyncService,
        protected FinancialYearService $fyService
    ) {}

    /**
     * Master data pull with keyset pagination and tombstones for soft-deleted items.
     * GET /api/v1/sync/master
     */
    public function pullMaster(Request $request): JsonResponse
    {
        $user = $request->user();
        $tenantId = $user->tenant_id;

        $rawCursor = $request->query('cursor');
        $cursors = [];
        if ($rawCursor) {
            $decoded = json_decode(base64_decode($rawCursor) ?: '', true);
            if (is_array($decoded)) {
                $cursors = $decoded;
            } else {
                $cursors = [
                    'beats' => $rawCursor,
                    'areas' => $rawCursor,
                    'parties' => $rawCursor,
                    'products' => $rawCursor,
                    'users' => $rawCursor,
                ];
            }
        }

        $limit = min((int) ($request->query('limit', 100)), 500);

        $beatsResult = $this->fetchTableChanges(Beat::class, $tenantId, $cursors['beats'] ?? null, $limit);
        $areasResult = $this->fetchTableChanges(Area::class, $tenantId, $cursors['areas'] ?? null, $limit);
        $partiesResult = $this->fetchTableChanges(Party::class, $tenantId, $cursors['parties'] ?? null, $limit);
        $productsResult = $this->fetchTableChanges(Product::class, $tenantId, $cursors['products'] ?? null, $limit);

        $usersResult = ['items' => [], 'cursor' => null, 'has_more' => false];
        if (in_array($user->role, ['manager', 'admin', 'super_admin'], true)) {
            $usersQuery = User::withTrashed()
                ->where('role', 'executive')
                ->where('tenant_id', $tenantId);

            if (!empty($cursors['users'])) {
                $usersQuery->where('updated_at', '>=', Carbon::parse($cursors['users']));
            }

            $usersList = $usersQuery->orderBy('updated_at', 'asc')->limit($limit + 1)->get();
            $hasMoreUsers = $usersList->count() > $limit;
            $items = $usersList->take($limit);
            $lastItem = $items->last();

            $usersResult = [
                'items' => $items->map(fn ($u) => [
                    'id' => $u->id,
                    'name' => $u->name,
                    'username' => $u->username,
                    'phone' => $u->phone,
                    'is_active' => (bool) $u->is_active,
                    'updated_at' => $u->updated_at?->format('Y-m-d\TH:i:s.u\Z'),
                    'deleted_at' => $u->deleted_at?->format('Y-m-d\TH:i:s.u\Z'),
                ]),
                'cursor' => $lastItem ? $lastItem->updated_at?->format('Y-m-d\TH:i:s.u\Z') : ($cursors['users'] ?? null),
                'has_more' => $hasMoreUsers,
            ];
        }

        $hasMoreTotal = $beatsResult['has_more'] ||
                        $areasResult['has_more'] ||
                        $partiesResult['has_more'] ||
                        $productsResult['has_more'] ||
                        $usersResult['has_more'];

        $nextCursor = base64_encode(json_encode([
            'beats' => $beatsResult['cursor'],
            'areas' => $areasResult['cursor'],
            'parties' => $partiesResult['cursor'],
            'products' => $productsResult['cursor'],
            'users' => $usersResult['cursor'],
        ]));

        $tenantEpoch = $tenantId
            ? (int) (Tenant::where('id', $tenantId)->value('data_epoch') ?? 1)
            : 1;

        return $this->success([
            'data_epoch' => $tenantEpoch,
            'beats' => [
                'items' => $beatsResult['items'],
                'cursor' => $beatsResult['cursor'],
            ],
            'areas' => [
                'items' => $areasResult['items'],
                'cursor' => $areasResult['cursor'],
            ],
            'parties' => [
                'items' => $partiesResult['items'],
                'cursor' => $partiesResult['cursor'],
            ],
            'products' => [
                'items' => $productsResult['items'],
                'cursor' => $productsResult['cursor'],
            ],
            'users' => [
                'items' => $usersResult['items'],
                'cursor' => $usersResult['cursor'],
            ],
            'next_cursor' => $hasMoreTotal ? $nextCursor : null,
            'has_more' => $hasMoreTotal,
        ]);
    }

    /**
     * Batch push sync operations from device outbox.
     * POST /api/v1/sync/push
     */
    public function push(Request $request): JsonResponse
    {
        $request->validate([
            'ops' => 'required|array|min:1|max:50',
            'ops.*.op_id' => 'required|string',
            'ops.*.type' => 'required|string',
            'ops.*.booking_id' => 'required|string',
        ]);

        $deviceInfo = [
            'device_uid' => $request->header('X-Device-Id', 'unknown-device'),
            'platform' => $request->header('X-Platform', 'android'),
            'app_version' => $request->header('X-App-Version', '1.0.0'),
        ];

        $results = $this->bookingSyncService->processBatch(
            $request->user(),
            $request->input('ops'),
            $deviceInfo
        );

        return $this->success([
            'results' => $results,
        ]);
    }

    /**
     * Rescue offline bookings created BEFORE executive deactivation into Admin quarantine review.
     * POST /api/v1/sync/quarantine-rescue
     */
    public function quarantineRescue(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'user_id' => 'required|string',
            'device_uid' => 'required|string|max:64',
            'ops' => 'required|array|min:1|max:50',
            'ops.*.op_id' => 'required|string',
            'ops.*.type' => 'required|string',
            'ops.*.booking_id' => 'required|string',
        ]);

        $user = User::withoutTenantScope()->withTrashed()->find($validated['user_id']);
        if (!$user) {
            return $this->error('USER_NOT_FOUND', 'User account no longer exists.', [], 404);
        }

        // Whole-vendor removal guard: if tenant is missing or inactive, reject cleanly with zero rescue
        $tenant = $user->tenant_id ? Tenant::where('id', $user->tenant_id)->first() : null;
        if (!$tenant || $tenant->status !== 'active') {
            return $this->error(
                'TENANT_INACTIVE',
                'This vendor organization is no longer active. Offline bookings cannot be synced.',
                [],
                403
            );
        }

        // Only deactivated/deleted executives can use quarantine rescue; active users must simply sign back in
        if ($user->deleted_at === null && $user->is_active) {
            return $this->error(
                'USER_STILL_ACTIVE',
                'Account is active. Please log in again to synchronize your pending orders.',
                [],
                409
            );
        }

        // Verify this device actually registered an authenticated session for this user
        $deviceUid = trim($validated['device_uid']);
        $knownDevice = Device::where('user_id', $user->id)
            ->where('device_uid', $deviceUid)
            ->exists();
        if (!$knownDevice) {
            return $this->error(
                'UNREGISTERED_DEVICE',
                'Unrecognized device for quarantine rescue.',
                [],
                403
            );
        }

        $deviceInfo = [
            'device_uid' => $deviceUid,
            'platform' => $request->header('X-Platform', 'android'),
            'app_version' => $request->header('X-App-Version', '1.0.0'),
        ];

        $results = $this->bookingSyncService->processQuarantineBatch(
            $user,
            $request->input('ops'),
            $deviceInfo
        );

        return $this->success([
            'results' => $results,
        ]);
    }

    /**
     * Pull bookings for device incremental sync.
     * GET /api/v1/sync/bookings?fy=...&cursor=...
     */
    public function pullBookings(Request $request): JsonResponse
    {
        $user = $request->user();
        $fyCode = $request->query('fy', '2026-27');
        $cursor = $request->query('cursor');
        $limit = min((int) ($request->query('limit', 50)), 100);

        $dbKey = 'fy_' . str_replace('-', '_', $fyCode);
        $this->fyService->switchToKey($dbKey);

        $query = DB::connection('fy')->table('bookings')
            ->where('tenant_id', BinaryUuid::toBinary($user->tenant_id));

        // Executives only receive their own bookings
        if ($user->isExecutive()) {
            $query->where('executive_id', BinaryUuid::toBinary($user->id));
        }

        if ($cursor) {
            $query->where('updated_at', '>=', Carbon::parse($cursor));
        }

        $records = $query->orderBy('updated_at', 'asc')->limit($limit + 1)->get();
        $hasMore = $records->count() > $limit;
        $items = $records->take($limit);

        // Fetch items for these bookings
        $bookingIds = $items->pluck('id')->toArray();
        $bookingItems = DB::connection('fy')->table('booking_items')
            ->whereIn('booking_id', $bookingIds)
            ->get()
            ->groupBy(fn ($item) => BinaryUuid::toUuid($item->booking_id));

        $formatted = $items->map(function ($b) use ($bookingItems) {
            $uuid = BinaryUuid::toUuid($b->id);
            return [
                'id' => $uuid,
                'booking_no' => $b->booking_no,
                'booking_date' => $b->booking_date,
                'beat_name' => $b->beat_name,
                'area_name' => $b->area_name,
                'party_name' => $b->party_name,
                'status' => $b->status,
                'version' => (int) $b->version,
                'processed_at' => $b->processed_at,
                'remarks' => $b->remarks,
                'cancel_reason' => $b->cancel_reason,
                'item_count' => (int) $b->item_count,
                'total_qty' => (int) $b->total_qty,
                'total_loose_qty' => (int) ($b->total_loose_qty ?? 0),
                'total_pieces' => (int) ($b->total_pieces ?? 0),
                'collection_amount' => (float) ($b->collection_amount ?? 0),
                'flags' => json_decode($b->flags ?: '[]', true),
                'updated_at' => $b->updated_at,
                'items' => ($bookingItems->get($uuid) ?? collect())->map(fn ($it) => [
                    'id' => BinaryUuid::toUuid($it->id),
                    'product_id' => BinaryUuid::toUuid($it->product_id),
                    'product_name' => $it->product_name_snapshot,
                    'unit' => $it->unit_snapshot,
                    'quantity' => (int) $it->quantity,
                    'loose_quantity' => (int) ($it->loose_quantity ?? 0),
                    'pack_size' => (int) ($it->pack_size_snapshot ?? 1),
                    'secondary_unit' => $it->secondary_unit_snapshot ?? 'Nos',
                    'total_pieces' => (int) ($it->total_pieces ?? 0),
                    'line_no' => (int) $it->line_no,
                ]),
            ];
        });

        $lastRecord = $items->last();
        $nextCursor = $lastRecord ? $lastRecord->updated_at : $cursor;

        return $this->success([
            'items' => $formatted,
            'next_cursor' => $hasMore ? $nextCursor : null,
            'has_more' => $hasMore,
        ]);
    }

    /**
     * Helper to query table changes with tombstones.
     */
    protected function fetchTableChanges(string $modelClass, ?string $tenantId, ?string $cursor, int $limit): array
    {
        $query = $modelClass::withTrashed();

        if ($tenantId) {
            $query->where('tenant_id', $tenantId);
        }

        if (!empty($cursor)) {
            $query->where('updated_at', '>=', Carbon::parse($cursor));
        }

        $results = $query->orderBy('updated_at', 'asc')->limit($limit + 1)->get();
        $hasMore = $results->count() > $limit;
        $items = $results->take($limit);
        $lastItem = $items->last();

        return [
            'items' => $items,
            'cursor' => $lastItem ? $lastItem->updated_at?->format('Y-m-d\TH:i:s.u\Z') : $cursor,
            'has_more' => $hasMore,
        ];
    }
}
