<?php

namespace App\Services;

use App\Jobs\SendPushNotificationJob;
use App\Jobs\UpdateDailySummariesJob;
use App\Models\Booking;
use App\Models\BookingCounter;
use App\Models\BookingEvent;
use App\Models\BookingItem;
use App\Models\Party;
use App\Models\Product;
use App\Models\SyncOperation;
use App\Models\User;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class BookingSyncService
{
    public function __construct(
        protected FinancialYearService $fyService
    ) {}

    /**
     * Process a batch of up to 50 operations.
     */
    public function processBatch(User $user, array $ops, array $deviceInfo): array
    {
        $results = [];

        foreach ($ops as $op) {
            $results[] = $this->processOperation($user, $op, $deviceInfo);
        }

        return $results;
    }

    /**
     * Rescue offline booking.create ops created BEFORE user deactivation into 'quarantined' state.
     */
    public function processQuarantineBatch(User $user, array $ops, array $deviceInfo): array
    {
        $cutoff = ($user->deactivated_at ?? $user->deleted_at ?? Carbon::now('UTC'))
            ->copy()
            ->utc()
            ->addSeconds(120);

        $results = [];
        foreach ($ops as $op) {
            $opId = $op['op_id'] ?? (string) Str::uuid();
            $type = $op['type'] ?? '';
            $bookingId = $op['booking_id'] ?? null;

            if ($type !== 'booking.create' || empty($bookingId)) {
                $results[] = [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'QUARANTINE_UNSUPPORTED_OP',
                    'message' => 'Only pre-deactivation new bookings can be quarantined for review.',
                ];
                continue;
            }

            $deviceCreatedAt = isset($op['device_created_at'])
                ? Carbon::parse($op['device_created_at'])->utc()
                : Carbon::now('UTC');

            if ($deviceCreatedAt->gt($cutoff)) {
                $results[] = [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'CREATED_AFTER_DEACTIVATION',
                    'message' => 'Order timestamp is after account deactivation.',
                ];
                continue;
            }

            $bookingDateStr = $op['booking_date'] ?? null;
            if (!$bookingDateStr) {
                $tz = config('app.business_timezone', 'Asia/Kolkata');
                $deviceDate = $deviceCreatedAt->copy()->setTimezone($tz);
                $nowInTz = Carbon::now($tz);
                $bookingDateStr = $deviceDate->diffInHours($nowInTz, false) < -24
                    ? $nowInTz->toDateString()
                    : $deviceDate->toDateString();
            }

            try {
                $fy = $this->fyService->resolveForDate($bookingDateStr);
            } catch (\Throwable $e) {
                $results[] = [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'FY_CLOSED',
                    'message' => $e->getMessage(),
                ];
                continue;
            }

            $binaryOpId = BinaryUuid::uuidToBinary($opId);
            $existingOp = DB::connection('fy')->table('sync_operations')->where('op_id', $binaryOpId)->first();
            if ($existingOp) {
                $results[] = [
                    'op_id' => $opId,
                    'status' => 'duplicate',
                    'original' => json_decode($existingOp->response ?: '{}', true),
                ];
                continue;
            }

            $results[] = $this->handleCreate($user, $op, $deviceInfo, $bookingDateStr, $fy, quarantined: true);
        }

        return $results;
    }

    /**
     * Process a single sync operation.
     */
    protected function processOperation(User $user, array $op, array $deviceInfo): array
    {
        $opId = $op['op_id'] ?? (string) Str::uuid();
        $type = $op['type'] ?? '';
        $bookingId = $op['booking_id'] ?? null;
        $deviceCreatedAt = isset($op['device_created_at'])
            ? Carbon::parse($op['device_created_at'])
            : Carbon::now('UTC');

        if (empty($bookingId)) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'VALIDATION_FAILED',
                'message' => 'booking_id is required.',
            ];
        }

        if (!$user->is_active) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'USER_INACTIVE',
                'message' => 'Your account has been deactivated. Please contact your manager.',
            ];
        }

        // Determine booking date & FY database
        $bookingDateStr = $op['booking_date'] ?? null;
        if (!$bookingDateStr) {
            $tz = config('app.business_timezone', 'Asia/Kolkata');
            $deviceDate = $deviceCreatedAt->copy()->setTimezone($tz);
            $nowInTz = Carbon::now($tz);

            // If device date is more than 24 hours in future, use server date
            if ($deviceDate->diffInHours($nowInTz, false) < -24) {
                $bookingDateStr = $nowInTz->toDateString();
            } else {
                $bookingDateStr = $deviceDate->toDateString();
            }
        }

        try {
            $fy = $this->fyService->resolveForDate($bookingDateStr);
        } catch (\Throwable $e) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'FY_CLOSED',
                'message' => $e->getMessage(),
            ];
        }

        // Check idempotency in FY database
        $binaryOpId = BinaryUuid::uuidToBinary($opId);
        $existingOp = DB::connection('fy')->table('sync_operations')->where('op_id', $binaryOpId)->first();
        if ($existingOp) {
            $cachedResponse = json_decode($existingOp->response ?: '{}', true);
            return [
                'op_id' => $opId,
                'status' => 'duplicate',
                'original' => $cachedResponse,
            ];
        }

        // Dispatch to specific operation type
        return match ($type) {
            'booking.create' => $this->handleCreate($user, $op, $deviceInfo, $bookingDateStr, $fy),
            'booking.edit' => $this->handleEdit($user, $op, $bookingDateStr, $fy),
            'booking.cancel' => $this->handleCancel($user, $op, $bookingDateStr, $fy),
            default => [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'UNKNOWN_OPERATION',
                'message' => "Unsupported operation type [{$type}].",
            ],
        };
    }

    /**
     * Handle booking.create
     */
    protected function handleCreate(User $user, array $op, array $deviceInfo, string $bookingDateStr, $fy, bool $quarantined = false): array
    {
        $opId = $op['op_id'];
        $bookingId = $op['booking_id'];
        $payload = $op['payload'] ?? [];
        $tenantId = $user->tenant_id;

        if ($quarantined) {
            $flags = ['quarantined_exec_deactivated'];
        } else {
            $flags = [];
        }

        if (!$this->fyService->isWritable($fy)) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'FY_CLOSED',
                'message' => 'The target financial year is closed for new bookings.',
            ];
        }

        // Validate party hierarchy from master DB
        $partyId = $payload['party_id'] ?? null;
        $party = Party::withoutTenantScope()->with(['beat', 'area'])->find($partyId);
        if (empty($tenantId) && $user->isSuperAdmin() && $party) {
            $tenantId = $party->tenant_id;
        }
        if (!$party || $party->tenant_id !== $tenantId) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'TENANT_MISMATCH',
                'message' => 'The referenced party does not belong to your vendor.',
            ];
        }

        if (!$party->is_active) {
            $flags[] = 'party_inactive';
        }

        // Validate items
        $items = $payload['items'] ?? [];
        if (empty($items)) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'VALIDATION_FAILED',
                'message' => 'At least one product line is required.',
            ];
        }

        $totalQty = 0;
        $totalLooseQty = 0;
        $totalPiecesAll = 0;
        $validatedItems = [];
        $productIds = array_column($items, 'product_id');
        $products = Product::withoutTenantScope()
            ->where('tenant_id', $tenantId)
            ->whereIn('id', $productIds)
            ->get()
            ->keyBy('id');

        foreach ($items as $idx => $item) {
            $pId = $item['product_id'] ?? null;
            $qty = (int) ($item['quantity'] ?? 0);
            $looseQty = (int) ($item['loose_quantity'] ?? 0);

            $prod = $products->get($pId);
            if (!$prod) {
                return [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'VALIDATION_FAILED',
                    'message' => "Product ID [{$pId}] not found in your catalogue.",
                ];
            }

            $packSize = (int) ($item['pack_size'] ?? $prod->pack_size ?? 1);
            if ($packSize < 1) $packSize = 1;
            $secUnit = $item['secondary_unit'] ?? $prod->secondary_unit ?? 'Nos';

            // Roll over excess loose items to full units if pack_size > 1
            if ($packSize > 1 && $looseQty >= $packSize) {
                $qty += intdiv($looseQty, $packSize);
                $looseQty = $looseQty % $packSize;
            }

            $linePieces = ($qty * $packSize) + $looseQty;
            if ($qty < 1 && $looseQty < 1) {
                return [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'VALIDATION_FAILED',
                    'message' => "Product quantity must be at least 1 unit or piece at row {$idx}.",
                ];
            }

            if (!$prod->is_active && !in_array('product_inactive', $flags, true)) {
                $flags[] = 'product_inactive';
            }

            $totalQty += $qty;
            $totalLooseQty += $looseQty;
            $totalPiecesAll += $linePieces;

            $validatedItems[] = [
                'product_id' => $pId,
                'product_name' => $item['product_name'] ?? $prod->name,
                'unit' => $item['unit'] ?? $prod->unit,
                'quantity' => $qty,
                'loose_quantity' => $looseQty,
                'pack_size' => $packSize,
                'secondary_unit' => $secUnit,
                'total_pieces' => $linePieces,
                'item_id' => $item['item_id'] ?? (string) Str::uuid(),
            ];
        }

        // Attribution: executive books for self; manager may book for specified executive or self
        $executiveId = $user->id;
        if ($user->isManager() && !empty($payload['executive_id'])) {
            $executiveId = $payload['executive_id'];
        }

        $rawAmount = $payload['collection_amount'] ?? 0;
        if ($rawAmount !== null && $rawAmount !== '' && (!is_numeric($rawAmount) || (float) $rawAmount < 0 || (float) $rawAmount > 99999999.99)) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'VALIDATION_FAILED',
                'message' => 'Collection amount must be a valid non-negative rupee amount.',
            ];
        }
        $collectionAmount = ($rawAmount === null || $rawAmount === '') ? 0.00 : round((float) $rawAmount, 2);

        $deviceCreatedAt = isset($op['device_created_at'])
            ? Carbon::parse($op['device_created_at'])
            : Carbon::now('UTC');

        // FY DB Transaction
        $resultData = DB::connection('fy')->transaction(function () use (
            $opId, $bookingId, $tenantId, $user, $executiveId, $bookingDateStr, $party,
            $payload, $validatedItems, $totalQty, $totalLooseQty, $totalPiecesAll, $collectionAmount, $deviceCreatedAt, $deviceInfo, $flags, $fy, $quarantined
        ) {
            $binaryTenantId = BinaryUuid::uuidToBinary($tenantId);
            $binaryBookingId = BinaryUuid::uuidToBinary($bookingId);

            // Sequential booking counter per vendor per FY
            $counter = DB::connection('fy')->table('booking_counters')
                ->where('tenant_id', $binaryTenantId)
                ->lockForUpdate()
                ->first();

            if ($counter) {
                $nextNo = $counter->last_no + 1;
                DB::connection('fy')->table('booking_counters')
                    ->where('tenant_id', $binaryTenantId)
                    ->update(['last_no' => $nextNo]);
            } else {
                $nextNo = 1;
                DB::connection('fy')->table('booking_counters')->insert([
                    'tenant_id' => $binaryTenantId,
                    'last_no' => 1,
                ]);
            }

            $shortYear = str_replace('-', '', substr($fy->fy_code, 2)); // '2627'
            $bookingNoStr = sprintf('BB-%s-%06d', $shortYear, $nextNo);

            // Insert booking
            DB::connection('fy')->table('bookings')->insert([
                'id' => $binaryBookingId,
                'tenant_id' => $binaryTenantId,
                'booking_no' => $nextNo,
                'booking_date' => $bookingDateStr,
                'beat_id' => BinaryUuid::uuidToBinary($party->beat_id),
                'area_id' => $party->area_id ? BinaryUuid::uuidToBinary($party->area_id) : null,
                'party_id' => BinaryUuid::uuidToBinary($party->id),
                'beat_name' => $party->beat->name ?? 'Unknown Beat',
                'area_name' => $party->area?->name,
                'party_name' => $party->name,
                'created_by_user_id' => BinaryUuid::uuidToBinary($user->id),
                'created_by_role' => $user->isAdmin()
                    ? 'admin'
                    : (in_array($user->role, ['executive', 'manager'], true) ? $user->role : 'manager'),
                'executive_id' => BinaryUuid::uuidToBinary($executiveId),
                'status' => $quarantined ? 'quarantined' : 'active',
                'version' => 1,
                'remarks' => $payload['remarks'] ?? null,
                'device_uid' => $deviceInfo['device_uid'] ?? 'unknown',
                'device_created_at' => $deviceCreatedAt->format('Y-m-d H:i:s.u'),
                'received_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'flags' => !empty($flags) ? json_encode($flags) : null,
                'item_count' => count($validatedItems),
                'total_qty' => $totalQty,
                'total_loose_qty' => $totalLooseQty,
                'total_pieces' => $totalPiecesAll,
                'collection_amount' => $collectionAmount,
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            // Insert items
            foreach ($validatedItems as $lineNo => $item) {
                DB::connection('fy')->table('booking_items')->insert([
                    'id' => BinaryUuid::uuidToBinary($item['item_id']),
                    'booking_id' => $binaryBookingId,
                    'tenant_id' => $binaryTenantId,
                    'product_id' => BinaryUuid::uuidToBinary($item['product_id']),
                    'product_name_snapshot' => $item['product_name'],
                    'unit_snapshot' => $item['unit'],
                    'quantity' => $item['quantity'],
                    'loose_quantity' => $item['loose_quantity'],
                    'pack_size_snapshot' => $item['pack_size'],
                    'secondary_unit_snapshot' => $item['secondary_unit'],
                    'total_pieces' => $item['total_pieces'],
                    'line_no' => $lineNo + 1,
                ]);
            }

            // Insert created event
            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryBookingId,
                'tenant_id' => $binaryTenantId,
                'event_type' => 'created',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => 1,
                'changes' => null,
                'device_time' => $deviceCreatedAt->format('Y-m-d H:i:s.u'),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            $response = [
                'op_id' => $opId,
                'status' => 'applied',
                'booking_id' => $bookingId,
                'booking_no' => $bookingNoStr,
                'booking_date' => $bookingDateStr,
                'collection_amount' => $collectionAmount,
                'version' => 1,
                'flags' => $flags,
            ];

            // Store in sync_operations for idempotency
            DB::connection('fy')->table('sync_operations')->insert([
                'op_id' => BinaryUuid::uuidToBinary($opId),
                'tenant_id' => $binaryTenantId,
                'booking_id' => $binaryBookingId,
                'op_type' => 'booking.create',
                'result' => 'applied',
                'response' => json_encode($response),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            return $response;
        });

        // Mark product has_bookings & update daily summaries only for approved active bookings
        if (!$quarantined) {
            Product::withoutTenantScope()
                ->whereIn('id', $productIds)
                ->where('has_bookings', false)
                ->update([
                    'has_bookings' => true,
                    'first_booked_at' => Carbon::now('UTC'),
                ]);

            UpdateDailySummariesJob::dispatch(
                $tenantId,
                $bookingDateStr,
                $party->beat_id,
                $executiveId,
                'create',
                [
                    'total_qty' => $totalQty,
                    'items' => $validatedItems,
                ]
            );
        }

        // Insert sync log in master DB
        $this->logSync($user, $deviceInfo['device_uid'] ?? null, $opId, 'booking.create', $bookingId, $quarantined ? 'quarantined' : 'applied');

        $bookingNoStr = $resultData['booking_no'] ?? 'Booking';
        SendPushNotificationJob::dispatch(
            $tenantId,
            $quarantined ? 'booking.quarantined' : 'booking.created',
            $bookingId,
            $bookingDateStr,
            $quarantined ? "Approval Needed: {$bookingNoStr}" : "New Booking {$bookingNoStr}",
            $quarantined
                ? "Offline order for {$party->name} ({$totalQty} units) was taken before {$user->name} was deactivated."
                : "Party: {$party->name} | Qty: {$totalQty} | By: {$user->name}",
            [
                'booking_no' => $bookingNoStr,
                'party_id' => $party->id,
                'party_name' => $party->name,
                'total_qty' => $totalQty,
                'item_count' => count($validatedItems),
                'quarantined' => $quarantined ? '1' : '0',
            ],
            'manager'
        );

        return $resultData;
    }

    /**
     * Handle booking.edit
     */
    protected function handleEdit(User $user, array $op, string $bookingDateStr, $fy): array
    {
        $opId = $op['op_id'];
        $bookingId = $op['booking_id'];
        $baseVersion = (int) ($op['base_version'] ?? 1);
        $payload = $op['payload'] ?? [];
        $binaryBookingId = BinaryUuid::uuidToBinary($bookingId);

        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryBookingId)->first();
        if (!$booking) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'NOT_FOUND',
                'message' => 'Booking not found.',
            ];
        }

        // Terminal state check
        if ($booking->status === 'cancelled') {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'BOOKING_CANCELLED',
                'message' => 'Cannot edit a cancelled booking.',
            ];
        }

        // Locked if processed and user is executive
        if ($booking->processed_at && $user->isExecutive()) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'BOOKING_LOCKED',
                'message' => 'Booking is marked processed and cannot be edited by an executive.',
            ];
        }

        // Optimistic concurrency check
        if ((int) $booking->version !== $baseVersion) {
            $currentItems = DB::connection('fy')->table('booking_items')
                ->where('booking_id', $binaryBookingId)
                ->get();

            return [
                'op_id' => $opId,
                'status' => 'conflict',
                'error_code' => 'VERSION_CONFLICT',
                'server_booking' => [
                    'id' => BinaryUuid::binaryToUuid($booking->id),
                    'version' => (int) $booking->version,
                    'status' => $booking->status,
                    'remarks' => $booking->remarks,
                    'total_qty' => (int) $booking->total_qty,
                    'item_count' => (int) $booking->item_count,
                    'items' => $currentItems->map(fn ($it) => [
                        'product_id' => BinaryUuid::binaryToUuid($it->product_id),
                        'product_name' => $it->product_name_snapshot,
                        'unit' => $it->unit_snapshot,
                        'quantity' => (int) $it->quantity,
                    ]),
                ],
            ];
        }

        // Apply edits in transaction
        $newVersion = $booking->version + 1;
        $items = $payload['items'] ?? [];
        $totalQty = 0;
        foreach ($items as $it) {
            $totalQty += (int) ($it['quantity'] ?? 0);
        }

        $existingItems = DB::connection('fy')->table('booking_items')
            ->where('booking_id', $binaryBookingId)
            ->get();
        $oldProductMap = [];
        foreach ($existingItems as $it) {
            $pid = BinaryUuid::binaryToUuid($it->product_id);
            $oldProductMap[$pid] = ($oldProductMap[$pid] ?? 0) + (int) $it->quantity;
        }
        $newProductMap = [];
        foreach ($items as $it) {
            $pid = $it['product_id'];
            $newProductMap[$pid] = ($newProductMap[$pid] ?? 0) + (int) ($it['quantity'] ?? 0);
        }
        $productDeltas = [];
        $allPids = array_unique(array_merge(array_keys($oldProductMap), array_keys($newProductMap)));
        foreach ($allPids as $pid) {
            $delta = ($newProductMap[$pid] ?? 0) - ($oldProductMap[$pid] ?? 0);
            if ($delta !== 0) {
                $productDeltas[$pid] = $delta;
            }
        }

        $newCollectionAmount = (float) ($booking->collection_amount ?? 0);
        if (array_key_exists('collection_amount', $payload)) {
            $rawEditAmt = $payload['collection_amount'];
            if ($rawEditAmt !== null && $rawEditAmt !== '' && (!is_numeric($rawEditAmt) || (float) $rawEditAmt < 0 || (float) $rawEditAmt > 99999999.99)) {
                return [
                    'op_id' => $opId,
                    'status' => 'rejected',
                    'error_code' => 'VALIDATION_FAILED',
                    'message' => 'Collection amount must be a valid non-negative rupee amount.',
                ];
            }
            $newCollectionAmount = ($rawEditAmt === null || $rawEditAmt === '') ? 0.00 : round((float) $rawEditAmt, 2);
        }

        DB::connection('fy')->transaction(function () use (
            $binaryBookingId, $booking, $newVersion, $payload, $items, $totalQty, $newCollectionAmount, $opId, $user, $op
        ) {
            // Delete old items and insert updated items
            DB::connection('fy')->table('booking_items')->where('booking_id', $binaryBookingId)->delete();

            foreach ($items as $idx => $it) {
                $qty = (int) ($it['quantity'] ?? 0);
                $looseQty = (int) ($it['loose_quantity'] ?? 0);
                $packSize = max(1, (int) ($it['pack_size'] ?? 1));
                DB::connection('fy')->table('booking_items')->insert([
                    'id' => BinaryUuid::uuidToBinary($it['item_id'] ?? (string) Str::uuid()),
                    'booking_id' => $binaryBookingId,
                    'tenant_id' => $booking->tenant_id,
                    'product_id' => BinaryUuid::uuidToBinary($it['product_id']),
                    'product_name_snapshot' => $it['product_name'] ?? 'Product',
                    'unit_snapshot' => $it['unit'] ?? null,
                    'quantity' => $qty,
                    'loose_quantity' => $looseQty,
                    'pack_size_snapshot' => $packSize,
                    'secondary_unit_snapshot' => $it['secondary_unit'] ?? 'Nos',
                    'total_pieces' => ($qty * $packSize) + $looseQty,
                    'line_no' => $idx + 1,
                ]);
            }

            DB::connection('fy')->table('bookings')->where('id', $binaryBookingId)->update([
                'version' => $newVersion,
                'remarks' => $payload['remarks'] ?? $booking->remarks,
                'collection_amount' => $newCollectionAmount,
                'item_count' => count($items),
                'total_qty' => $totalQty,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            // Insert edited event
            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryBookingId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'edited',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => json_encode(['payload' => $payload]),
                'device_time' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            // Save sync operation
            $resp = [
                'op_id' => $opId,
                'status' => 'applied',
                'booking_id' => BinaryUuid::binaryToUuid($binaryBookingId),
                'version' => $newVersion,
            ];

            DB::connection('fy')->table('sync_operations')->insert([
                'op_id' => BinaryUuid::uuidToBinary($opId),
                'tenant_id' => $booking->tenant_id,
                'booking_id' => $binaryBookingId,
                'op_type' => 'booking.edit',
                'result' => 'applied',
                'response' => json_encode($resp),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        $this->logSync($user, null, $opId, 'booking.edit', $bookingId, 'applied');

        UpdateDailySummariesJob::dispatch(
            BinaryUuid::binaryToUuid($booking->tenant_id),
            $booking->booking_date,
            BinaryUuid::binaryToUuid($booking->beat_id),
            BinaryUuid::binaryToUuid($booking->executive_id),
            'edit',
            [
                'qty_delta' => $totalQty - (int) $booking->total_qty,
                'product_deltas' => $productDeltas,
            ]
        );

        return [
            'op_id' => $opId,
            'status' => 'applied',
            'booking_id' => $bookingId,
            'version' => $newVersion,
        ];
    }

    /**
     * Handle booking.cancel
     */
    protected function handleCancel(User $user, array $op, string $bookingDateStr, $fy): array
    {
        $opId = $op['op_id'];
        $bookingId = $op['booking_id'];
        $payload = $op['payload'] ?? [];
        $reason = trim($payload['reason'] ?? '');

        if (strlen($reason) < 5) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'VALIDATION_FAILED',
                'message' => 'A cancellation reason of at least 5 characters is required.',
            ];
        }

        $binaryBookingId = BinaryUuid::uuidToBinary($bookingId);
        $booking = DB::connection('fy')->table('bookings')->where('id', $binaryBookingId)->first();
        if (!$booking) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'NOT_FOUND',
                'message' => 'Booking not found.',
            ];
        }

        // Terminal state check
        if ($booking->status === 'cancelled') {
            return [
                'op_id' => $opId,
                'status' => 'applied',
                'booking_id' => $bookingId,
                'version' => (int) $booking->version,
            ];
        }

        $existingItems = DB::connection('fy')->table('booking_items')
            ->where('booking_id', $binaryBookingId)
            ->get();

        if ($booking->processed_at && $user->isExecutive()) {
            return [
                'op_id' => $opId,
                'status' => 'rejected',
                'error_code' => 'BOOKING_LOCKED',
                'message' => 'Processed bookings cannot be cancelled by an executive.',
            ];
        }

        $newVersion = $booking->version + 1;

        DB::connection('fy')->transaction(function () use (
            $binaryBookingId, $booking, $newVersion, $reason, $user, $opId
        ) {
            DB::connection('fy')->table('bookings')->where('id', $binaryBookingId)->update([
                'status' => 'cancelled',
                'cancel_reason' => $reason,
                'cancelled_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'cancelled_by' => BinaryUuid::uuidToBinary($user->id),
                'version' => $newVersion,
                'updated_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            DB::connection('fy')->table('booking_events')->insert([
                'booking_id' => $binaryBookingId,
                'tenant_id' => $booking->tenant_id,
                'event_type' => 'cancelled',
                'actor_user_id' => BinaryUuid::uuidToBinary($user->id),
                'actor_role' => $user->role,
                'version_after' => $newVersion,
                'changes' => json_encode(['reason' => $reason]),
                'device_time' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);

            $resp = [
                'op_id' => $opId,
                'status' => 'applied',
                'booking_id' => BinaryUuid::binaryToUuid($binaryBookingId),
                'version' => $newVersion,
            ];

            DB::connection('fy')->table('sync_operations')->insert([
                'op_id' => BinaryUuid::uuidToBinary($opId),
                'tenant_id' => $booking->tenant_id,
                'booking_id' => $binaryBookingId,
                'op_type' => 'booking.cancel',
                'result' => 'applied',
                'response' => json_encode($resp),
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        });

        $this->logSync($user, null, $opId, 'booking.cancel', $bookingId, 'applied');

        $tenantUuid = BinaryUuid::binaryToUuid($booking->tenant_id);
        $beatUuid = BinaryUuid::binaryToUuid($booking->beat_id);
        $executiveUuid = BinaryUuid::binaryToUuid($booking->executive_id);

        UpdateDailySummariesJob::dispatch(
            $tenantUuid,
            $booking->booking_date,
            $beatUuid,
            $executiveUuid,
            'cancel',
            [
                'total_qty' => (int) $booking->total_qty,
                'items' => $existingItems->map(fn ($it) => [
                    'product_id' => BinaryUuid::binaryToUuid($it->product_id),
                    'quantity' => (int) $it->quantity,
                ])->all(),
            ]
        );

        $shortYear = str_replace('-', '', substr($fy->fy_code, 2));
        $bookingNoStr = sprintf('BB-%s-%06d', $shortYear, $booking->booking_no);

        SendPushNotificationJob::dispatch(
            $tenantUuid,
            'booking.cancelled',
            $bookingId,
            $booking->booking_date,
            "Booking Cancelled {$bookingNoStr}",
            "Reason: {$reason} | Cancelled by: {$user->name}",
            [
                'booking_no' => $bookingNoStr,
                'reason' => $reason,
                'cancelled_by' => $user->name,
            ],
            'manager'
        );

        return [
            'op_id' => $opId,
            'status' => 'applied',
            'booking_id' => $bookingId,
            'version' => $newVersion,
        ];
    }

    /**
     * Helper to write to master sync_logs table.
     */
    protected function logSync(User $user, ?string $deviceUid, string $opId, string $opType, ?string $bookingId, string $result, ?string $errorCode = null): void
    {
        try {
            DB::connection('master')->table('sync_logs')->insert([
                'tenant_id' => $user->tenant_id,
                'user_id' => $user->id,
                'device_uid' => $deviceUid,
                'op_id' => $opId,
                'op_type' => $opType,
                'booking_id' => $bookingId,
                'result' => $result,
                'error_code' => $errorCode,
                'created_at' => Carbon::now('UTC')->format('Y-m-d H:i:s.u'),
            ]);
        } catch (\Throwable) {
            // Logging failure should not abort the sync transaction
        }
    }
}
