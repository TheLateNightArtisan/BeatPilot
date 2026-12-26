<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Jobs\SendPushNotificationJob;
use App\Jobs\UpdateDailySummariesJob;
use App\Models\Product;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class BookingController extends Controller
{
    use ApiResponseTrait;

    public function __construct(
        protected FinancialYearService $fyService
    ) {}

    /**
     * List bookings with filters.
     * GET /api/v1/bookings
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $fy = $this->fyService->resolveForDate($date);

        $query = DB::connection('fy')->table('bookings');

        // Tenant scope (only super_admin may query across tenants)
        if (!$user->isSuperAdmin()) {
            $query->where('tenant_id', BinaryUuid::uuidToBinary($user->tenant_id));
        } elseif ($request->filled('tenant_id')) {
            $query->where('tenant_id', BinaryUuid::uuidToBinary($request->query('tenant_id')));
        }

        // Executive scope
        if ($user->isExecutive()) {
            $query->where('executive_id', BinaryUuid::uuidToBinary($user->id));
        } elseif ($request->filled('executive_id')) {
            $query->where('executive_id', BinaryUuid::uuidToBinary($request->query('executive_id')));
        }

        // Filters (default to active orders; exclude cancelled & quarantined unless requested)
        if ($request->filled('status')) {
            $query->where('status', $request->query('status'));
        } else {
            $query->where('status', 'active');
        }
        if ($request->filled('beat_id')) {
            $query->where('beat_id', BinaryUuid::uuidToBinary($request->query('beat_id')));
        }
        if ($request->filled('area_id')) {
            $query->where('area_id', BinaryUuid::uuidToBinary($request->query('area_id')));
        }
        if ($request->filled('party_id')) {
            $query->where('party_id', BinaryUuid::uuidToBinary($request->query('party_id')));
        }
        if ($request->filled('date_from')) {
            $query->where('booking_date', '>=', $request->query('date_from'));
        }
        if ($request->filled('date_to')) {
            $query->where('booking_date', '<=', $request->query('date_to'));
        }

        $limit = min((int) ($request->query('limit', 50)), 100);
        $bookings = $query->orderBy('booking_date', 'desc')
            ->orderBy('booking_no', 'desc')
            ->paginate($limit);

        return $this->success([
            'items' => collect($bookings->items())->map(fn ($b) => [
                'id' => BinaryUuid::binaryToUuid($b->id),
                'tenant_id' => BinaryUuid::binaryToUuid($b->tenant_id),
                'booking_no' => $b->booking_no,
                'booking_date' => $b->booking_date,
                'beat_name' => $b->beat_name,
                'area_name' => $b->area_name,
                'party_name' => $b->party_name,
                'status' => $b->status,
                'version' => (int) $b->version,
                'processed_at' => $b->processed_at,
                'item_count' => (int) $b->item_count,
                'total_qty' => (int) $b->total_qty,
                'total_loose_qty' => (int) ($b->total_loose_qty ?? 0),
                'total_pieces' => (int) ($b->total_pieces ?? 0),
                'collection_amount' => (float) ($b->collection_amount ?? 0),
                'remarks' => $b->remarks,
                'created_at' => $b->created_at,
            ]),
            'pagination' => [
                'current_page' => $bookings->currentPage(),
                'per_page' => $bookings->perPage(),
                'total' => $bookings->total(),
                'last_page' => $bookings->lastPage(),
            ],
        ]);
    }

    /**
     * Show booking details with items and events.
     * GET /api/v1/bookings/{id}
     */
    public function show(Request $request, string $id): JsonResponse
    {
        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $binaryId = BinaryUuid::uuidToBinary($id);
        $user = $request->user();

        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryId)->first();
        if (!$booking) {
            return $this->error('NOT_FOUND', 'Booking not found in target financial year.', [], 404);
        }

        // Check tenant isolation (only super_admin may inspect another tenant's booking)
        $bookingTenantId = BinaryUuid::binaryToUuid($booking->tenant_id);
        if (!$user->isSuperAdmin() && $bookingTenantId !== $user->tenant_id) {
            return $this->error('TENANT_MISMATCH', 'Access denied to another vendor\'s booking.', [], 404);
        }

        // Check executive ownership
        if ($user->isExecutive() && BinaryUuid::binaryToUuid($booking->executive_id) !== $user->id) {
            return $this->error('FORBIDDEN', 'Access denied to this booking.', [], 403);
        }

        $items = DB::connection('fy')->table('booking_items')
            ->where('booking_id', $binaryId)
            ->orderBy('line_no', 'asc')
            ->get();

        $events = DB::connection('fy')->table('booking_events')
            ->where('booking_id', $binaryId)
            ->orderBy('id', 'asc')
            ->get();

        return $this->success([
            'booking' => [
                'id' => BinaryUuid::binaryToUuid($booking->id),
                'tenant_id' => $bookingTenantId,
                'booking_no' => $booking->booking_no,
                'booking_date' => $booking->booking_date,
                'beat_id' => BinaryUuid::binaryToUuid($booking->beat_id),
                'area_id' => BinaryUuid::binaryToUuid($booking->area_id),
                'party_id' => BinaryUuid::binaryToUuid($booking->party_id),
                'beat_name' => $booking->beat_name,
                'area_name' => $booking->area_name,
                'party_name' => $booking->party_name,
                'created_by_user_id' => BinaryUuid::binaryToUuid($booking->created_by_user_id),
                'created_by_role' => $booking->created_by_role,
                'executive_id' => BinaryUuid::binaryToUuid($booking->executive_id),
                'status' => $booking->status,
                'version' => (int) $booking->version,
                'processed_at' => $booking->processed_at,
                'processed_by' => BinaryUuid::binaryToUuid($booking->processed_by),
                'remarks' => $booking->remarks,
                'cancel_reason' => $booking->cancel_reason,
                'cancelled_at' => $booking->cancelled_at,
                'cancelled_by' => BinaryUuid::binaryToUuid($booking->cancelled_by),
                'flags' => json_decode($booking->flags ?: '[]', true),
                'item_count' => (int) $booking->item_count,
                'total_qty' => (int) $booking->total_qty,
                'total_loose_qty' => (int) ($booking->total_loose_qty ?? 0),
                'total_pieces' => (int) ($booking->total_pieces ?? 0),
                'collection_amount' => (float) ($booking->collection_amount ?? 0),
                'created_at' => $booking->created_at,
                'updated_at' => $booking->updated_at,
                'items' => $items->map(fn ($it) => [
                    'id' => BinaryUuid::binaryToUuid($it->id),
                    'product_id' => BinaryUuid::binaryToUuid($it->product_id),
                    'product_name' => $it->product_name_snapshot,
                    'unit' => $it->unit_snapshot,
                    'quantity' => (int) $it->quantity,
                    'loose_quantity' => (int) ($it->loose_quantity ?? 0),
                    'pack_size' => (int) ($it->pack_size_snapshot ?? 1),
                    'secondary_unit' => $it->secondary_unit_snapshot ?? 'Nos',
                    'total_pieces' => (int) ($it->total_pieces ?? 0),
                    'line_no' => (int) $it->line_no,
                ]),
                'events' => $events->map(fn ($ev) => [
                    'id' => $ev->id,
                    'event_type' => $ev->event_type,
                    'actor_user_id' => BinaryUuid::binaryToUuid($ev->actor_user_id),
                    'actor_role' => $ev->actor_role,
                    'version_after' => (int) $ev->version_after,
                    'changes' => json_decode($ev->changes ?: '{}', true),
                    'device_time' => $ev->device_time,
                    'created_at' => $ev->created_at,
                ]),
            ],
        ]);
    }

    /**
     * Mark booking processed.
     * POST /api/v1/bookings/{id}/process
     */
    public function process(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return $this->error('FORBIDDEN', 'Executives cannot process bookings.', [], 403);
        }

        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $binaryId = BinaryUuid::uuidToBinary($id);
        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryId)->first();
        if (!$booking) {
            return $this->error('NOT_FOUND', 'Booking not found.', [], 404);
        }

        if ($booking->status === 'cancelled') {
            return $this->error('BOOKING_CANCELLED', 'Cannot process a cancelled booking.', [], 409);
        }

        $newVersion = $booking->version + 1;

        DB::connection('fy')->transaction(function () use ($binaryId, $booking, $newVersion, $user) {
            DB::connection('fy')->table('bookings')->where('id', $binaryId)->update([
                'processed_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'processed_by' => BinaryUuid::uuidToBinary($user->id),
                'version' => $newVersion,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'processed',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => null,
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        return $this->success([
            'message' => 'Booking marked as processed.',
            'version' => $newVersion,
        ]);
    }

    /**
     * Reopen a processed booking.
     * POST /api/v1/bookings/{id}/reopen
     */
    public function reopen(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return $this->error('FORBIDDEN', 'Executives cannot reopen bookings.', [], 403);
        }

        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $binaryId = BinaryUuid::uuidToBinary($id);
        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryId)->first();
        if (!$booking) {
            return $this->error('NOT_FOUND', 'Booking not found.', [], 404);
        }

        $newVersion = $booking->version + 1;

        DB::connection('fy')->transaction(function () use ($binaryId, $booking, $newVersion, $user) {
            DB::connection('fy')->table('bookings')->where('id', $binaryId)->update([
                'processed_at' => null,
                'processed_by' => null,
                'version' => $newVersion,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'reopened',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => null,
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        return $this->success([
            'message' => 'Booking reopened.',
            'version' => $newVersion,
        ]);
    }

    /**
     * List quarantined offline bookings awaiting Admin/Manager approval.
     * GET /api/v1/bookings/quarantined
     */
    public function quarantinedIndex(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return $this->error('FORBIDDEN', 'Executives cannot review quarantined orders.', [], 403);
        }

        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $query = DB::connection('fy')->table('bookings')->where('status', 'quarantined');
        if (!$user->isSuperAdmin()) {
            $query->where('tenant_id', BinaryUuid::uuidToBinary($user->tenant_id));
        }

        $rows = $query->orderByDesc('created_at')->limit(50)->get();
        $bookingIds = $rows->pluck('id')->all();
        $itemsByBooking = DB::connection('fy')->table('booking_items')
            ->whereIn('booking_id', $bookingIds)
            ->get()
            ->groupBy(fn ($it) => BinaryUuid::binaryToUuid($it->booking_id));

        return $this->success([
            'items' => $rows->map(function ($b) use ($itemsByBooking) {
                $uuid = BinaryUuid::binaryToUuid($b->id);
                return [
                    'id' => $uuid,
                    'booking_no' => $b->booking_no,
                    'booking_date' => $b->booking_date,
                    'beat_name' => $b->beat_name,
                    'area_name' => $b->area_name,
                    'party_name' => $b->party_name,
                    'executive_id' => BinaryUuid::binaryToUuid($b->executive_id),
                    'status' => $b->status,
                    'item_count' => (int) $b->item_count,
                    'total_qty' => (int) $b->total_qty,
                    'total_loose_qty' => (int) ($b->total_loose_qty ?? 0),
                    'total_pieces' => (int) ($b->total_pieces ?? 0),
                    'collection_amount' => (float) ($b->collection_amount ?? 0),
                    'remarks' => $b->remarks,
                    'device_created_at' => $b->device_created_at,
                    'created_at' => $b->created_at,
                    'items' => ($itemsByBooking->get($uuid) ?? collect())->map(fn ($it) => [
                        'id' => BinaryUuid::binaryToUuid($it->id),
                        'product_name' => $it->product_name_snapshot,
                        'unit' => $it->unit_snapshot,
                        'quantity' => (int) $it->quantity,
                        'loose_quantity' => (int) ($it->loose_quantity ?? 0),
                        'secondary_unit' => $it->secondary_unit_snapshot ?? 'Nos',
                    ])->values(),
                ];
            })->values(),
        ]);
    }

    /**
     * Approve a quarantined offline booking (moves to active & updates daily summaries).
     * POST /api/v1/bookings/{id}/approve-quarantine
     */
    public function approveQuarantine(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return $this->error('FORBIDDEN', 'Executives cannot approve quarantined orders.', [], 403);
        }

        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $binaryId = BinaryUuid::uuidToBinary($id);
        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryId)->first();
        if (!$booking) {
            return $this->error('NOT_FOUND', 'Booking not found.', [], 404);
        }
        $tenantUuid = BinaryUuid::binaryToUuid($booking->tenant_id);
        if (!$user->isSuperAdmin() && $tenantUuid !== $user->tenant_id) {
            return $this->error('FORBIDDEN', 'Cross-tenant access denied.', [], 403);
        }
        if ($booking->status !== 'quarantined') {
            return $this->error('INVALID_STATE', 'Only quarantined bookings can be approved.', [], 409);
        }

        $items = DB::connection('fy')->table('booking_items')->where('booking_id', $binaryId)->get();
        $newVersion = $booking->version + 1;

        DB::connection('fy')->transaction(function () use ($binaryId, $booking, $newVersion, $user) {
            DB::connection('fy')->table('bookings')->where('id', $binaryId)->update([
                'status' => 'active',
                'version' => $newVersion,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'reopened',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => json_encode(['action' => 'quarantine_approved']),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        $productIds = $items->map(fn ($it) => BinaryUuid::binaryToUuid($it->product_id))->all();
        if (!empty($productIds)) {
            Product::withoutTenantScope()
                ->whereIn('id', $productIds)
                ->where('has_bookings', false)
                ->update([
                    'has_bookings' => true,
                    'first_booked_at' => Carbon::now('UTC'),
                ]);
        }

        UpdateDailySummariesJob::dispatch(
            $tenantUuid,
            $booking->booking_date,
            BinaryUuid::binaryToUuid($booking->beat_id),
            BinaryUuid::binaryToUuid($booking->executive_id),
            'create',
            [
                'total_qty' => (int) $booking->total_qty,
                'items' => $items->map(fn ($it) => [
                    'product_id' => BinaryUuid::binaryToUuid($it->product_id),
                    'quantity' => (int) $it->quantity,
                ])->all(),
            ]
        );

        return $this->success([
            'message' => 'Quarantined booking approved and activated.',
            'status' => 'active',
            'version' => $newVersion,
        ]);
    }

    /**
     * Discard a quarantined offline booking (moves to cancelled so it never enters active summaries).
     * POST /api/v1/bookings/{id}/discard-quarantine
     */
    public function discardQuarantine(Request $request, string $id): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return $this->error('FORBIDDEN', 'Executives cannot discard quarantined orders.', [], 403);
        }

        $date = $request->query('booking_date', Carbon::now(config('app.business_timezone', 'Asia/Kolkata'))->toDateString());
        $this->fyService->resolveForDate($date);

        $binaryId = BinaryUuid::uuidToBinary($id);
        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryId)->first();
        if (!$booking) {
            return $this->error('NOT_FOUND', 'Booking not found.', [], 404);
        }
        $tenantUuid = BinaryUuid::binaryToUuid($booking->tenant_id);
        if (!$user->isSuperAdmin() && $tenantUuid !== $user->tenant_id) {
            return $this->error('FORBIDDEN', 'Cross-tenant access denied.', [], 403);
        }
        if ($booking->status !== 'quarantined') {
            return $this->error('INVALID_STATE', 'Only quarantined bookings can be discarded.', [], 409);
        }

        $newVersion = $booking->version + 1;
        $reason = 'Discarded by Admin (offline order from deactivated executive)';

        DB::connection('fy')->transaction(function () use ($binaryId, $booking, $newVersion, $reason, $user) {
            DB::connection('fy')->table('bookings')->where('id', $binaryId)->update([
                'status' => 'cancelled',
                'cancel_reason' => $reason,
                'cancelled_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'cancelled_by' => BinaryUuid::uuidToBinary($user->id),
                'version' => $newVersion,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'cancelled',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => json_encode(['reason' => $reason, 'action' => 'quarantine_discarded']),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        return $this->success([
            'message' => 'Quarantined booking discarded.',
            'status' => 'cancelled',
            'version' => $newVersion,
        ]);
    }
}
