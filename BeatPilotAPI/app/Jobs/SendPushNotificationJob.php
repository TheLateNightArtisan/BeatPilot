<?php

namespace App\Jobs;

use App\Models\Device;
use App\Models\Notification;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class SendPushNotificationJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(
        public ?string $tenantId,
        public string $type,
        public ?string $bookingId,
        public ?string $bookingDate,
        public string $title,
        public string $body,
        public array $data = [],
        public string $audience = 'manager'
    ) {}

    public function handle(): void
    {
        $notificationId = (string) Str::uuid();

        // 1. Store in master notifications table
        Notification::withoutTenantScope()->create([
            'id' => $notificationId,
            'tenant_id' => $this->tenantId,
            'type' => $this->type,
            'title' => $this->title,
            'body' => $this->body,
            'data' => $this->data,
            'booking_id' => $this->bookingId,
            'booking_date' => $this->bookingDate,
            'audience' => $this->audience,
            'created_at' => Carbon::now('UTC'),
        ]);

        // 2. Resolve FCM tokens of target devices
        $query = Device::query()->whereNotNull('fcm_token');
        if ($this->audience === 'manager' && $this->tenantId) {
            $managerIds = User::withoutTenantScope()
                ->where('tenant_id', $this->tenantId)
                ->where('role', 'manager')
                ->where('is_active', true)
                ->pluck('id');
            $query->whereIn('user_id', $managerIds);
        } elseif ($this->audience === 'admin') {
            $adminIds = User::withoutTenantScope()
                ->whereIn('role', ['admin', 'super_admin'])
                ->where('is_active', true)
                ->pluck('id');
            $query->whereIn('user_id', $adminIds);
        }

        $tokens = $query->pluck('fcm_token')->filter()->values()->all();

        if (empty($tokens)) {
            Log::info("Notification {$notificationId} recorded, but no FCM tokens found for {$this->audience}");
            return;
        }

        $fcmServerKey = config('services.fcm.server_key');
        if (!$fcmServerKey) {
            Log::info("FCM server key not configured; skipping remote push dispatch for notification {$notificationId}");
            return;
        }

        // 3. Dispatch to FCM
        try {
            Http::withHeaders([
                'Authorization' => "key={$fcmServerKey}",
                'Content-Type' => 'application/json',
            ])->post('https://fcm.googleapis.com/fcm/send', [
                'registration_ids' => $tokens,
                'notification' => [
                    'title' => $this->title,
                    'body' => $this->body,
                ],
                'data' => array_merge($this->data, [
                    'notification_id' => $notificationId,
                    'type' => $this->type,
                    'booking_id' => $this->bookingId,
                    'booking_date' => $this->bookingDate,
                    'tenant_id' => $this->tenantId,
                ]),
            ]);
        } catch (\Throwable $e) {
            Log::error("Failed to send FCM push for notification {$notificationId}: " . $e->getMessage());
        }
    }
}
