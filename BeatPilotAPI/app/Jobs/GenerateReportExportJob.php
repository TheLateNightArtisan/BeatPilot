<?php

namespace App\Jobs;

use App\Services\BookingRegisterExportService;
use App\Services\FinancialYearService;
use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class GenerateReportExportJob implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    public function __construct(
        public string $exportId,
        public array $filters
    ) {}

    public function handle(FinancialYearService $fyService, BookingRegisterExportService $registerService): void
    {
        $format = strtolower((string) ($this->filters['format'] ?? 'csv'));
        if (!in_array($format, ['csv', 'xlsx', 'pdf'], true)) {
            $format = 'csv';
        }
        $layout = strtolower((string) ($this->filters['layout'] ?? (in_array($format, ['pdf', 'xlsx'], true) ? 'register' : 'flat')));

        $exportDir = storage_path('app/exports');
        if (!file_exists($exportDir)) {
            mkdir($exportDir, 0755, true);
        }

        $filePath = "{$exportDir}/{$this->exportId}.{$format}";

        try {
            if ($layout === 'register' && in_array($format, ['pdf', 'xlsx'], true)) {
                $dataset = $registerService->buildDataset($this->filters);
                $pageMode = (string) ($this->filters['page_mode'] ?? 'auto_pack');
                if ($format === 'pdf') {
                    $registerService->renderPdf($dataset, $filePath, $pageMode);
                } else {
                    $registerService->renderXlsx($dataset, $filePath);
                }
            } else {
                $fromDate = $this->filters['from_date'] ?? Carbon::now()->subDays(30)->toDateString();
                $toDate = $this->filters['to_date'] ?? Carbon::now()->toDateString();

                $fy = $fyService->resolveForDate($fromDate);
                $fyService->switchToDatabase($fy->db_name);

                $query = DB::connection('fy')->table('bookings')
                    ->whereBetween('booking_date', [$fromDate, $toDate])
                    ->orderBy('booking_date')
                    ->orderBy('booking_no');

                if (!empty($this->filters['tenant_id'])) {
                    $query->where('tenant_id', BinaryUuid::uuidToBinary($this->filters['tenant_id']));
                }
                if (!empty($this->filters['beat_id'])) {
                    $query->where('beat_id', BinaryUuid::uuidToBinary($this->filters['beat_id']));
                }
                if (!empty($this->filters['area_id'])) {
                    $query->where('area_id', BinaryUuid::uuidToBinary($this->filters['area_id']));
                }
                if (!empty($this->filters['executive_id'])) {
                    $query->where('executive_id', BinaryUuid::uuidToBinary($this->filters['executive_id']));
                }
                if (!empty($this->filters['status'])) {
                    $query->where('status', $this->filters['status']);
                } else {
                    $query->where('status', '!=', 'cancelled');
                }

                $bookings = $query->get();

                $fp = fopen($filePath, 'w');
                fputcsv($fp, [
                    'Booking No',
                    'Date',
                    'Status',
                    'Beat',
                    'Area',
                    'Party',
                    'Items Count',
                    'Total Qty',
                    'Collection Amount (INR)',
                    'Remarks',
                    'Created At',
                ]);

                $shortYear = str_replace('-', '', substr($fy->fy_code, 2));

                foreach ($bookings as $b) {
                    fputcsv($fp, [
                        sprintf('BB-%s-%06d', $shortYear, $b->booking_no),
                        $b->booking_date,
                        $b->status,
                        $b->beat_name,
                        $b->area_name ?? '',
                        $b->party_name,
                        $b->item_count,
                        $b->total_qty,
                        number_format((float) ($b->collection_amount ?? 0), 2, '.', ''),
                        $b->remarks ?? '',
                        $b->created_at,
                    ]);
                }

                fclose($fp);
            }

            Cache::put("export_{$this->exportId}", [
                'status' => 'completed',
                'format' => $format,
                'layout' => $layout,
                'user_id' => $this->filters['user_id'] ?? null,
                'tenant_id' => $this->filters['tenant_id'] ?? null,
                'file_size' => file_exists($filePath) ? filesize($filePath) : 0,
                'completed_at' => Carbon::now()->toISOString(),
            ], 3600);
        } catch (\Throwable $e) {
            Log::error("Export job {$this->exportId} failed: " . $e->getMessage());

            Cache::put("export_{$this->exportId}", [
                'status' => 'failed',
                'format' => $format,
                'user_id' => $this->filters['user_id'] ?? null,
                'tenant_id' => $this->filters['tenant_id'] ?? null,
                'error' => 'Report generation failed. Please try again or contact support.',
                'failed_at' => Carbon::now()->toISOString(),
            ], 3600);
        }
    }
}
