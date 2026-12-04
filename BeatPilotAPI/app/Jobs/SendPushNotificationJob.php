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
use Illuminate\Support\Facades\Cache;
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

        // 2. Resolve FCM tokens of target devices (managers, tenant admins, and active super admins)
        $query = Device::query()->whereNotNull('fcm_token');
        if ($this->audience === 'manager' && $this->tenantId) {
            $recipientIds = User::withoutTenantScope()
                ->where('is_active', true)
                ->where(function ($q) {
                    $q->where(function ($t) {
                        $t->where('tenant_id', $this->tenantId)
                          ->whereIn('role', ['manager', 'admin']);
                    })->orWhere('role', 'super_admin');
                })
                ->pluck('id');
            $query->whereIn('user_id', $recipientIds);
        } elseif ($this->audience === 'admin') {
            $adminIds = User::withoutTenantScope()
                ->whereIn('role', ['admin', 'super_admin'])
                ->where('is_active', true);
            if ($this->tenantId) {
                $adminIds->where(function ($q) {
                    $q->where('tenant_id', $this->tenantId)
                      ->orWhereNull('tenant_id');
                });
            }
            $query->whereIn('user_id', $adminIds->pluck('id'));
        }

        $tokens = $query->pluck('fcm_token')->filter()->unique()->values()->all();

        if (empty($tokens)) {
            Log::info("Notification {$notificationId} recorded, but no FCM tokens found for {$this->audience}");
            return;
        }

        $payloadData = collect(array_merge($this->data, [
            'notification_id' => $notificationId,
            'type' => $this->type,
            'booking_id' => $this->bookingId ?? '',
            'booking_date' => $this->bookingDate ?? '',
            'tenant_id' => $this->tenantId ?? '',
        ]))->map(fn ($v) => is_scalar($v) ? (string) $v : json_encode($v))->all();

        // 3. Prefer Firebase HTTP v1 service-account credentials; fall back to legacy server key if set
        if ($this->sendViaFcmV1($tokens, $payloadData, $notificationId)) {
            return;
        }

        $fcmServerKey = config('services.fcm.server_key');
        if (!$fcmServerKey) {
            Log::info("FCM credentials not configured; skipping remote push dispatch for notification {$notificationId}");
            return;
        }

        try {
            Http::timeout(8)->withHeaders([
                'Authorization' => "key={$fcmServerKey}",
                'Content-Type' => 'application/json',
            ])->post('https://fcm.googleapis.com/fcm/send', [
                'registration_ids' => $tokens,
                'notification' => [
                    'title' => $this->title,
                    'body' => $this->body,
                ],
                'data' => $payloadData,
            ]);
        } catch (\Throwable $e) {
            Log::error("Failed to send legacy FCM push for notification {$notificationId}: " . $e->getMessage());
        }
    }

    protected function sendViaFcmV1(array $tokens, array $stringData, string $notificationId): bool
    {
        $credPath = config('services.fcm.credentials_file');
        if (empty($credPath)) {
            return false;
        }
        if (!str_starts_with($credPath, DIRECTORY_SEPARATOR)) {
            $credPath = base_path($credPath);
        }
        if (!is_file($credPath) || !is_readable($credPath)) {
            return false;
        }

        $serviceAccount = json_decode((string) file_get_contents($credPath), true);
        if (!is_array($serviceAccount) || empty($serviceAccount['client_email']) || empty($serviceAccount['private_key'])) {
            return false;
        }

        $accessToken = $this->resolveGoogleOAuthToken($serviceAccount);
        if (empty($accessToken)) {
            return false;
        }

        $projectId = $serviceAccount['project_id'] ?? config('services.fcm.project_id', 'beat-pilot');
        $endpoint = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";

        foreach ($tokens as $token) {
            try {
                $resp = Http::timeout(8)->withToken($accessToken)->post($endpoint, [
                    'message' => [
                        'token' => $token,
                        'notification' => [
                            'title' => $this->title,
                            'body' => $this->body,
                        ],
                        'android' => [
                            'priority' => 'high',
                            'notification' => [
                                'channel_id' => 'beatpilot_orders',
                                'sound' => 'default',
                            ],
                        ],
                        'data' => $stringData,
                    ],
                ]);
                if (!$resp->successful()) {
                    Log::warning("FCM v1 push returned HTTP {$resp->status()} for notification {$notificationId}: " . $resp->body());
                }
            } catch (\Throwable $e) {
                Log::warning("FCM v1 push failed for notification {$notificationId}: " . $e->getMessage());
            }
        }

        return true;
    }

    protected function resolveGoogleOAuthToken(array $serviceAccount): ?string
    {
        $cacheKey = 'fcm_v1_access_token_' . md5($serviceAccount['client_email']);
        $cached = Cache::get($cacheKey);
        if (is_string($cached) && $cached !== '') {
            return $cached;
        }

        $now = time();
        $base64Url = fn (string $raw): string => rtrim(strtr(base64_encode($raw), '+/', '-_'), '=');
        $header = $base64Url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = $base64Url(json_encode([
            'iss' => $serviceAccount['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud' => 'https://oauth2.googleapis.com/token',
            'iat' => $now,
            'exp' => $now + 3600,
        ]));

        $signatureInput = "{$header}.{$claims}";
        $signature = '';
        if (!openssl_sign($signatureInput, $signature, $serviceAccount['private_key'], OPENSSL_ALGO_SHA256)) {
            return null;
        }

        $jwt = $signatureInput . '.' . $base64Url($signature);

        try {
            $resp = Http::timeout(8)->asForm()->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ]);
            if ($resp->successful()) {
                $token = $resp->json('access_token');
                if (is_string($token) && $token !== '') {
                    Cache::put($cacheKey, $token, 3000);
                    return $token;
                }
            }
        } catch (\Throwable $e) {
            Log::error('Failed to obtain FCM v1 OAuth token: ' . $e->getMessage());
        }

        return null;
    }
}
