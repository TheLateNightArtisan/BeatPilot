<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponseTrait;
use App\Models\Device;
use Carbon\Carbon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DeviceController extends Controller
{
    use ApiResponseTrait;

    /**
     * Register or update FCM push token for the device.
     */
    public function register(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'device_uid' => 'required|string|max:64',
            'fcm_token' => 'required|string|max:255',
            'platform' => 'nullable|string|max:20',
            'app_version' => 'nullable|string|max:20',
        ]);

        $user = $request->user();

        $device = Device::updateOrCreate(
            [
                'user_id' => $user->id,
                'device_uid' => $validated['device_uid'],
            ],
            [
                'tenant_id' => $user->tenant_id,
                'fcm_token' => $validated['fcm_token'],
                'platform' => $validated['platform'] ?? 'android',
                'app_version' => $validated['app_version'] ?? '1.0.0',
                'last_seen_at' => Carbon::now('UTC'),
            ]
        );

        return $this->success([
            'device_id' => $device->id,
            'registered' => true,
        ]);
    }

    /**
     * Heartbeat reporting pending outbox ops and sync status.
     */
    public function heartbeat(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'device_uid' => 'required|string|max:64',
            'pending_ops' => 'nullable|integer|min:0',
            'last_sync_at' => 'nullable|date',
            'app_version' => 'nullable|string|max:20',
        ]);

        $user = $request->user();

        $device = Device::where('user_id', $user->id)
            ->where('device_uid', $validated['device_uid'])
            ->first();

        if ($device) {
            if (isset($validated['pending_ops'])) {
                $device->pending_ops = $validated['pending_ops'];
            }
            if (isset($validated['last_sync_at'])) {
                $device->last_sync_at = Carbon::parse($validated['last_sync_at']);
            }
            if (isset($validated['app_version'])) {
                $device->app_version = $validated['app_version'];
            }
            $device->last_seen_at = Carbon::now('UTC');
            $device->save();
        }

        return $this->success([
            'acknowledged' => true,
        ]);
    }
}
