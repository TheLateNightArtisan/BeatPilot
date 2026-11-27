<?php

namespace App\Http\Traits;

use Carbon\Carbon;
use Illuminate\Http\JsonResponse;

trait ApiResponseTrait
{
    /**
     * Return a standardized success response.
     */
    protected function success(mixed $data = [], int $status = 200, array $meta = []): JsonResponse
    {
        $meta['server_time'] = Carbon::now('UTC')->format('Y-m-d\TH:i:s.u\Z');

        return response()->json([
            'data' => $data,
            'meta' => $meta,
        ], $status);
    }

    /**
     * Return a standardized error response.
     */
    protected function error(string $code, string $message, array $details = [], int $status = 400): JsonResponse
    {
        $payload = [
            'code' => $code,
            'message' => $message,
        ];

        if (!empty($details)) {
            $payload['details'] = $details;
        }

        return response()->json([
            'error' => $payload,
        ], $status);
    }
}
