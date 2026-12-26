<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Notification;
use App\Models\NotificationRead;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    /**
     * GET /api/v1/notifications
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Executives do not receive manager notifications.',
            ], 403);
        }

        $query = $this->scopedNotificationsQuery($user);

        $unreadCount = (clone $query)
            ->whereNotIn('id', function ($sub) use ($user) {
                $sub->select('notification_id')
                    ->from('notification_reads')
                    ->where('user_id', $user->id);
            })
            ->count();

        $notifications = $query->orderByDesc('created_at')->paginate(20);

        // Fetch read notification IDs for this user
        $readIds = NotificationRead::where('user_id', $user->id)
            ->whereIn('notification_id', collect($notifications->items())->pluck('id'))
            ->pluck('notification_id')
            ->flip();

        $items = collect($notifications->items())->map(fn ($n) => [
            'id' => $n->id,
            'type' => $n->type,
            'title' => $n->title,
            'body' => $n->body,
            'data' => $n->data,
            'booking_id' => $n->booking_id,
            'booking_date' => $n->booking_date?->toDateString(),
            'read' => isset($readIds[$n->id]),
            'created_at' => $n->created_at?->toISOString(),
        ]);

        return response()->json([
            'status' => 'success',
            'data' => $items,
            'meta' => [
                'current_page' => $notifications->currentPage(),
                'last_page' => $notifications->lastPage(),
                'total' => $notifications->total(),
                'unread_count' => $unreadCount,
            ],
        ]);
    }

    /**
     * POST /api/v1/notifications/{id}/read
     */
    public function markRead(string $id, Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Executives do not receive manager notifications.',
            ], 403);
        }

        $notification = (clone $this->scopedNotificationsQuery($user))->find($id);
        if (!$notification) {
            return response()->json([
                'status' => 'error',
                'message' => 'Notification not found.',
            ], 404);
        }

        \Illuminate\Support\Facades\DB::connection('master')->table('notification_reads')->updateOrInsert(
            ['user_id' => $user->id, 'notification_id' => $id],
            ['read_at' => Carbon::now('UTC')]
        );

        return response()->json([
            'status' => 'success',
            'message' => 'Notification marked as read.',
        ]);
    }

    /**
     * POST /api/v1/notifications/read-all
     */
    public function markAllRead(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->isExecutive()) {
            return response()->json([
                'status' => 'error',
                'message' => 'Executives do not receive manager notifications.',
            ], 403);
        }

        $unreadIds = (clone $this->scopedNotificationsQuery($user))->pluck('id');
        $now = Carbon::now('UTC');

        foreach ($unreadIds as $nId) {
            NotificationRead::firstOrCreate(
                ['user_id' => $user->id, 'notification_id' => $nId],
                ['read_at' => $now]
            );
        }

        return response()->json([
            'status' => 'success',
            'message' => 'All notifications marked as read.',
        ]);
    }

    protected function scopedNotificationsQuery($user)
    {
        $query = Notification::withoutTenantScope();

        if ($user->isSuperAdmin()) {
            return $query->where(function ($q) {
                $q->where('audience', 'admin')
                  ->orWhere('audience', 'manager');
            });
        }

        if (!empty($user->tenant_id)) {
            $query->where('tenant_id', $user->tenant_id);
        }

        if ($user->isAdmin()) {
            $query->where(function ($q) {
                $q->where('audience', 'admin')
                  ->orWhere('audience', 'manager');
            });
        } else {
            $query->where('audience', 'manager');
        }

        return $query;
    }
}
