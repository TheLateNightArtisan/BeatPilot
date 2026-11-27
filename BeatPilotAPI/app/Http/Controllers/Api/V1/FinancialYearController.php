<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\FyDatabase;
use Illuminate\Http\JsonResponse;

class FinancialYearController extends Controller
{
    /**
     * GET /api/v1/fy
     */
    public function index(): JsonResponse
    {
        $fys = FyDatabase::orderByDesc('start_date')->get()->map(fn ($row) => [
            'id' => $row->id,
            'fy_code' => $row->fy_code,
            'name' => $row->name,
            'status' => $row->status,
            'start_date' => $row->start_date?->toDateString(),
            'end_date' => $row->end_date?->toDateString(),
            'grace_end_date' => $row->grace_end_date?->toDateString(),
        ]);

        return response()->json([
            'status' => 'success',
            'data' => $fys,
        ]);
    }
}
