<?php

namespace App\Services;

use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Mpdf\Mpdf;
use PhpOffice\PhpSpreadsheet\Cell\Coordinate;
use PhpOffice\PhpSpreadsheet\Cell\DataType;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Style\Alignment;
use PhpOffice\PhpSpreadsheet\Style\Border;
use PhpOffice\PhpSpreadsheet\Style\Fill;
use PhpOffice\PhpSpreadsheet\Worksheet\PageSetup;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;

class BookingRegisterExportService
{
    public function __construct(
        protected FinancialYearService $fyService
    ) {}

    /**
     * Build structured daily/weekly/monthly booking register data for A4 Landscape PDF or Excel (.xlsx).
     */
    public function buildDataset(array $filters): array
    {
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $period = strtolower((string) ($filters['period'] ?? 'daily'));
        if (!in_array($period, ['daily', 'weekly', 'monthly', 'custom'], true)) {
            $period = 'daily';
        }

        $todayStr = Carbon::now($tz)->toDateString();
        $fromDate = $filters['from_date'] ?? $todayStr;
        $toDate = $filters['to_date'] ?? $fromDate;

        if (empty($filters['from_date']) || empty($filters['to_date'])) {
            $anchor = Carbon::parse($toDate, $tz);
            if ($period === 'daily') {
                $fromDate = $anchor->toDateString();
                $toDate = $fromDate;
            } elseif ($period === 'weekly') {
                $fromDate = $anchor->copy()->subDays(6)->toDateString();
                $toDate = $anchor->toDateString();
            } elseif ($period === 'monthly') {
                $fromDate = $anchor->copy()->startOfMonth()->toDateString();
                $toDate = $anchor->toDateString();
            }
        }

        $tenantId = $filters['tenant_id'] ?? null;
        $beatId = !empty($filters['beat_id']) ? (string) $filters['beat_id'] : null;
        $areaId = !empty($filters['area_id']) ? (string) $filters['area_id'] : null;
        $executiveId = !empty($filters['executive_id']) ? (string) $filters['executive_id'] : null;
        $includeZeroItems = array_key_exists('include_zero_items', $filters)
            ? filter_var($filters['include_zero_items'], FILTER_VALIDATE_BOOLEAN)
            : true;

        $fy = $this->fyService->resolveForDate($fromDate);
        $this->fyService->switchToDatabase($fy->db_name);

        // 1. Load active tenant products in sort_order
        $productQuery = DB::connection('master')->table('products')
            ->whereNull('deleted_at')
            ->where('is_active', true)
            ->orderBy('sort_order')
            ->orderBy('name');
        if ($tenantId) {
            $productQuery->where('tenant_id', $tenantId);
        }
        $catalogRows = $productQuery->get(['id', 'name', 'short_name', 'unit', 'pack_size', 'secondary_unit', 'sort_order']);

        $productsById = [];
        foreach ($catalogRows as $p) {
            $productsById[$p->id] = [
                'id' => $p->id,
                'name' => $p->name,
                'label' => !empty($p->short_name) ? $p->short_name : $p->name,
                'unit' => $p->unit ?: 'Bag',
                'pack_size' => max(1, (int) ($p->pack_size ?? 1)),
                'secondary_unit' => $p->secondary_unit ?: 'Nos',
                'sort_order' => (int) ($p->sort_order ?? 0),
            ];
        }

        // 2. Query active bookings within date window
        $bookingQuery = DB::connection('fy')->table('bookings')
            ->whereBetween('booking_date', [$fromDate, $toDate])
            ->where('status', 'active')
            ->orderBy('booking_date', 'asc')
            ->orderBy('booking_no', 'asc');

        if ($tenantId) {
            $bookingQuery->where('tenant_id', BinaryUuid::uuidToBinary($tenantId));
        }
        if ($beatId) {
            $bookingQuery->where('beat_id', BinaryUuid::uuidToBinary($beatId));
        }
        if ($areaId) {
            $bookingQuery->where('area_id', BinaryUuid::uuidToBinary($areaId));
        }
        if ($executiveId) {
            $bookingQuery->where('executive_id', BinaryUuid::uuidToBinary($executiveId));
        }

        $bookings = $bookingQuery->get();

        // 3. Load line items for matched bookings
        $bookingIds = $bookings->pluck('id')->all();
        $itemsByBooking = collect();
        if (!empty($bookingIds)) {
            $itemsByBooking = DB::connection('fy')->table('booking_items')
                ->whereIn('booking_id', $bookingIds)
                ->get()
                ->groupBy(fn ($it) => BinaryUuid::binaryToUuid($it->booking_id));
        }

        // Ensure archived/ordered products missing from active list still appear as columns
        $allCatalogMeta = [];
        foreach ($productsById as $pid => $meta) {
            $allCatalogMeta[$pid] = $meta;
        }
        $missingPids = [];
        foreach ($itemsByBooking as $lineList) {
            foreach ($lineList as $it) {
                $pid = BinaryUuid::binaryToUuid($it->product_id);
                if ($pid && !isset($allCatalogMeta[$pid])) {
                    $missingPids[$pid] = [
                        'id' => $pid,
                        'name' => $it->product_name_snapshot,
                        'label' => $it->product_name_snapshot,
                        'unit' => $it->unit_snapshot ?: 'Bag',
                        'pack_size' => max(1, (int) ($it->pack_size_snapshot ?? 1)),
                        'secondary_unit' => $it->secondary_unit_snapshot ?: 'Nos',
                        'sort_order' => 99999,
                    ];
                }
            }
        }
        foreach ($missingPids as $pid => $meta) {
            $allCatalogMeta[$pid] = $meta;
        }

        // Lookup Master labels for Executive, Beat, Tenant
        $execName = 'All Executives';
        if ($executiveId) {
            $uName = DB::connection('master')->table('users')->where('id', $executiveId)->value('name');
            if ($uName) {
                $execName = $uName;
            }
        }
        $beatLabel = 'All Beats';
        if ($beatId) {
            $bName = DB::connection('master')->table('beats')->where('id', $beatId)->value('name');
            if ($bName) {
                $beatLabel = $bName;
            }
        }
        $tenantName = $tenantId
            ? (DB::connection('master')->table('tenants')->where('id', $tenantId)->value('name') ?: 'BeatPilot')
            : 'BeatPilot';

        // Build rows grouped by day + grand totals
        $daysMap = [];
        $rawGrandByProduct = [];
        $grandAmount = 0.0;
        $hasAnyArea = false;

        foreach ($bookings as $b) {
            $bUuid = BinaryUuid::binaryToUuid($b->id);
            $dateKey = (string) $b->booking_date;
            $areaName = $b->area_name ? trim((string) $b->area_name) : '';
            if ($areaName !== '') {
                $hasAnyArea = true;
            }
            $amount = round((float) ($b->collection_amount ?? 0), 2);
            $grandAmount += $amount;

            $itemPairs = [];
            foreach ($itemsByBooking->get($bUuid, collect()) as $it) {
                $pid = BinaryUuid::binaryToUuid($it->product_id);
                if (!$pid) continue;
                $m = (int) $it->quantity;
                $l = (int) ($it->loose_quantity ?? 0);
                if (!isset($itemPairs[$pid])) {
                    $itemPairs[$pid] = ['main' => 0, 'loose' => 0];
                }
                $itemPairs[$pid]['main'] += $m;
                $itemPairs[$pid]['loose'] += $l;

                if (!isset($rawGrandByProduct[$pid])) {
                    $rawGrandByProduct[$pid] = ['main' => 0, 'loose' => 0];
                }
                $rawGrandByProduct[$pid]['main'] += $m;
                $rawGrandByProduct[$pid]['loose'] += $l;
            }

            if (!isset($daysMap[$dateKey])) {
                $daysMap[$dateKey] = [
                    'date' => $dateKey,
                    'rows' => [],
                    'total_amount' => 0.0,
                    'raw_totals' => [],
                ];
            }

            $daysMap[$dateKey]['rows'][] = [
                'booking_id' => $bUuid,
                'booking_no' => $b->booking_no,
                'area_name' => $areaName !== '' ? $areaName : '—',
                'beat_name' => $b->beat_name ?: '',
                'party_name' => $b->party_name,
                'collection_amount' => $amount,
                'items' => $itemPairs,
            ];
            $daysMap[$dateKey]['total_amount'] += $amount;
            foreach ($itemPairs as $pid => $pair) {
                if (!isset($daysMap[$dateKey]['raw_totals'][$pid])) {
                    $daysMap[$dateKey]['raw_totals'][$pid] = ['main' => 0, 'loose' => 0];
                }
                $daysMap[$dateKey]['raw_totals'][$pid]['main'] += $pair['main'];
                $daysMap[$dateKey]['raw_totals'][$pid]['loose'] += $pair['loose'];
            }
        }

        // Filter columns if include_zero_items is false
        $columns = array_values(array_filter($allCatalogMeta, function ($p) use ($includeZeroItems, $rawGrandByProduct) {
            if ($includeZeroItems) {
                return true;
            }
            $t = $rawGrandByProduct[$p['id']] ?? ['main' => 0, 'loose' => 0];
            return ($t['main'] + $t['loose']) > 0;
        }));

        // Normalize day subtotals & grand totals via pack_size rollover
        $days = [];
        foreach ($daysMap as $dayData) {
            $dayTotals = [];
            foreach ($columns as $col) {
                $pid = $col['id'];
                $raw = $dayData['raw_totals'][$pid] ?? ['main' => 0, 'loose' => 0];
                $dayTotals[$pid] = $this->normalizePair($raw['main'], $raw['loose'], $col['pack_size']);
            }
            $dayData['totals'] = $dayTotals;
            unset($dayData['raw_totals']);
            $days[] = $dayData;
        }

        $grandTotals = [];
        foreach ($columns as $col) {
            $pid = $col['id'];
            $raw = $rawGrandByProduct[$pid] ?? ['main' => 0, 'loose' => 0];
            $grandTotals[$pid] = $this->normalizePair($raw['main'], $raw['loose'], $col['pack_size']);
        }

        return [
            'tenant_name' => $tenantName,
            'executive_name' => $execName,
            'beat_label' => $beatLabel,
            'period' => $period,
            'from_date' => $fromDate,
            'to_date' => $toDate,
            'fy_code' => $fy->fy_code,
            'has_area' => $hasAnyArea,
            'columns' => $columns,
            'days' => $days,
            'grand_amount' => round($grandAmount, 2),
            'grand_totals' => $grandTotals,
            'total_orders' => $bookings->count(),
            'generated_at' => Carbon::now($tz)->format('d-M-Y H:i'),
        ];
    }

    /**
     * Render A4 Landscape PDF with automatic multi-day packing to save paper.
     */
    public function renderPdf(array $dataset, string $outputPath, string $pageMode = 'auto_pack'): void
    {
        $tmpDir = storage_path('app/mpdf_tmp');
        if (!file_exists($tmpDir)) {
            mkdir($tmpDir, 0755, true);
        }

        $mpdf = new Mpdf([
            'mode' => 'utf-8',
            'format' => 'A4-L',
            'margin_left' => 6,
            'margin_right' => 6,
            'margin_top' => 6,
            'margin_bottom' => 8,
            'margin_footer' => 2,
            'tempDir' => $tmpDir,
            'default_font' => 'dejavusans',
        ]);

        $mpdf->SetTitle("BeatPilot Daily Booking Register ({$dataset['from_date']})");
        $mpdf->SetFooter(
            "BeatPilot Enterprise • {$dataset['tenant_name']} ({$dataset['from_date']} to {$dataset['to_date']})|Page {PAGENO} of {nbpg}|Printed {$dataset['generated_at']}"
        );

        $columns = $dataset['columns'];
        $days = $dataset['days'];
        $hasArea = $dataset['has_area'];

        // Common stylesheet matched closely to paper register
        $mpdf->WriteHTML($this->pdfStylesheet(), \Mpdf\HTMLParserMode::HEADER_CSS);

        if (empty($days)) {
            $emptyHtml = '<div class="header-strip">'
                . '<span><b>Executive:</b> ' . e($dataset['executive_name']) . '</span>'
                . ' &nbsp;|&nbsp; <span><b>Beat:</b> ' . e($dataset['beat_label']) . '</span>'
                . ' &nbsp;|&nbsp; <span><b>Period:</b> ' . e($dataset['from_date']) . ' to ' . e($dataset['to_date']) . '</span>'
                . '</div>'
                . '<div class="empty-box">No active orders found for the selected period and filters.</div>';
            $mpdf->WriteHTML($emptyHtml, \Mpdf\HTMLParserMode::HTML_BODY);
            $mpdf->Output($outputPath, \Mpdf\Output\Destination::FILE);
            return;
        }

        // Up to 25 product columns fit cleanly on 1 A4 Landscape width; overflow chunks onto continuation sheets
        $colChunks = !empty($columns) ? array_chunk($columns, 25) : [[]];
        $printableHeightMm = 192.0;

        foreach ($colChunks as $chunkIdx => $colSlice) {
            if ($chunkIdx > 0) {
                $mpdf->AddPage();
            }

            $usedHeightMm = 0.0;
            $chunkLabel = count($colChunks) > 1
                ? ' [Items ' . (($chunkIdx * 25) + 1) . '–' . (($chunkIdx * 25) + count($colSlice)) . ']'
                : '';

            foreach ($days as $dayIdx => $day) {
                $rowCount = count($day['rows']);
                $estimatedBlockMm = 40.0 + ($rowCount * 5.6);

                if ($dayIdx > 0) {
                    if ($pageMode === 'one_per_page' || ($usedHeightMm + $estimatedBlockMm) > $printableHeightMm) {
                        $mpdf->AddPage();
                        $usedHeightMm = 0.0;
                    } else {
                        $usedHeightMm += 4.0;
                    }
                }

                $dayHtml = $this->renderPdfDayBlock(
                    $dataset,
                    $day,
                    $colSlice,
                    $hasArea,
                    $chunkLabel,
                    $rowCount <= 22
                );
                $mpdf->WriteHTML($dayHtml, \Mpdf\HTMLParserMode::HTML_BODY);
                $usedHeightMm += $estimatedBlockMm;
            }

            // Append consolidated Period Grand Total when Weekly/Monthly spans >1 active day
            if (count($days) > 1) {
                $summaryHeightMm = 42.0;
                if (($usedHeightMm + $summaryHeightMm) > $printableHeightMm) {
                    $mpdf->AddPage();
                }
                $mpdf->WriteHTML(
                    $this->renderPdfGrandTotalBlock($dataset, $colSlice, $hasArea, $chunkLabel),
                    \Mpdf\HTMLParserMode::HTML_BODY
                );
            }
        }

        $mpdf->Output($outputPath, \Mpdf\Output\Destination::FILE);
    }

    /**
     * Render Excel (.xlsx) Matrix Register on A4 Landscape print setup with frozen fixed headers.
     */
    public function renderXlsx(array $dataset, string $outputPath): void
    {
        $spreadsheet = new Spreadsheet();
        $sheet = $spreadsheet->getActiveSheet();
        $sheet->setTitle('Booking Register');

        $sheet->getPageSetup()
            ->setOrientation(PageSetup::ORIENTATION_LANDSCAPE)
            ->setPaperSize(PageSetup::PAPERSIZE_A4)
            ->setFitToWidth(1)
            ->setFitToHeight(0);
        $sheet->getPageMargins()->setTop(0.3)->setBottom(0.3)->setLeft(0.25)->setRight(0.25);

        $columns = $dataset['columns'];
        $days = $dataset['days'];
        $hasArea = $dataset['has_area'];
        $fixedCount = $hasArea ? 3 : 2;
        $totalCols = $fixedCount + count($columns);
        $lastColLetter = Coordinate::stringFromColumnIndex(max(1, $totalCols));

        $row = 1;
        // Title Banner
        $sheet->setCellValue("A{$row}", "{$dataset['tenant_name']} — Daily Booking & Collection Register ({$dataset['from_date']} to {$dataset['to_date']})");
        $sheet->mergeCells("A{$row}:{$lastColLetter}{$row}");
        $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
            'font' => ['bold' => true, 'size' => 12, 'color' => ['rgb' => '0A2D6B']],
            'alignment' => ['horizontal' => Alignment::HORIZONTAL_LEFT],
        ]);
        $row++;

        $sheet->setCellValue("A{$row}", "Executive: {$dataset['executive_name']}   |   Beat: {$dataset['beat_label']}   |   Orders: {$dataset['total_orders']}");
        $sheet->mergeCells("A{$row}:{$lastColLetter}{$row}");
        $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
            'font' => ['size' => 9, 'color' => ['rgb' => '475569']],
        ]);
        $row += 2;

        if (empty($days)) {
            $sheet->setCellValue("A{$row}", 'No active orders found for the selected period and filters.');
            $writer = new Xlsx($spreadsheet);
            $writer->save($outputPath);
            return;
        }

        // Fixed widths
        $colIdx = 1;
        if ($hasArea) {
            $sheet->getColumnDimension(Coordinate::stringFromColumnIndex($colIdx++))->setWidth(14);
        }
        $sheet->getColumnDimension(Coordinate::stringFromColumnIndex($colIdx++))->setWidth(13);
        $sheet->getColumnDimension(Coordinate::stringFromColumnIndex($colIdx++))->setWidth(26);
        foreach ($columns as $_) {
            $sheet->getColumnDimension(Coordinate::stringFromColumnIndex($colIdx++))->setWidth(7.5);
        }

        $dayTotalRows = [];

        foreach ($days as $day) {
            $dateFormatted = Carbon::parse($day['date'])->format('d-M-Y (D)');
            $sheet->setCellValue("A{$row}", "Date: {$dateFormatted}   |   Beat: {$dataset['beat_label']}   |   Executive: {$dataset['executive_name']}");
            $sheet->mergeCells("A{$row}:{$lastColLetter}{$row}");
            $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 10, 'color' => ['rgb' => '0F172A']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'E2E8F0']],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
            $row++;

            // Table Header Row (Rotated Product Names)
            $c = 1;
            if ($hasArea) {
                $sheet->setCellValue(Coordinate::stringFromColumnIndex($c++) . $row, 'AREA');
            }
            $amtColIdx = $c;
            $amtColLetter = Coordinate::stringFromColumnIndex($c);
            $sheet->setCellValue(Coordinate::stringFromColumnIndex($c++) . $row, 'Amount (₹)');
            $partyColLetter = Coordinate::stringFromColumnIndex($c);
            $sheet->setCellValue(Coordinate::stringFromColumnIndex($c++) . $row, 'Party Name');

            foreach ($columns as $prod) {
                $cellCoord = Coordinate::stringFromColumnIndex($c) . $row;
                $sheet->setCellValue($cellCoord, $prod['label']);
                $sheet->getStyle($cellCoord)->getAlignment()->setTextRotation(90)->setWrapText(true);
                $c++;
            }

            $sheet->getRowDimension($row)->setRowHeight(84);
            $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 9],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'F8FAFC']],
                'alignment' => ['vertical' => Alignment::VERTICAL_BOTTOM, 'horizontal' => Alignment::HORIZONTAL_CENTER],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
            $row++;

            $firstDataRow = $row;
            foreach ($day['rows'] as $orderRow) {
                $c = 1;
                if ($hasArea) {
                    $sheet->setCellValue(Coordinate::stringFromColumnIndex($c++) . $row, $orderRow['area_name']);
                }
                $amtCoord = Coordinate::stringFromColumnIndex($c++) . $row;
                $sheet->setCellValueExplicit($amtCoord, $orderRow['collection_amount'], DataType::TYPE_NUMERIC);
                $sheet->getStyle($amtCoord)->getNumberFormat()->setFormatCode('₹#,##0.00');

                $sheet->setCellValue(Coordinate::stringFromColumnIndex($c++) . $row, $orderRow['party_name']);

                foreach ($columns as $prod) {
                    $pair = $orderRow['items'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                    $formatted = $this->formatMainLoose($pair['main'], $pair['loose']);
                    $cellCoord = Coordinate::stringFromColumnIndex($c++) . $row;
                    if ($formatted !== '') {
                        $sheet->setCellValueExplicit($cellCoord, $formatted, DataType::TYPE_STRING);
                    }
                }

                $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
                    'font' => ['size' => 9],
                    'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => 'CBD5E1']]],
                ]);
                $sheet->getStyle("{$partyColLetter}{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_LEFT);
                $centerStart = Coordinate::stringFromColumnIndex($fixedCount + 1);
                if ($fixedCount + 1 <= $totalCols) {
                    $sheet->getStyle("{$centerStart}{$row}:{$lastColLetter}{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);
                }
                $row++;
            }
            $lastDataRow = $row - 1;

            // Day Total Row
            $dayTotalRows[] = $row;
            if ($hasArea) {
                $sheet->setCellValue("A{$row}", 'Day Total');
            } else {
                $sheet->setCellValue("{$partyColLetter}{$row}", 'Day Total');
            }
            $dayAmtCoord = "{$amtColLetter}{$row}";
            $sheet->setCellValue($dayAmtCoord, "=SUM({$amtColLetter}{$firstDataRow}:{$amtColLetter}{$lastDataRow})");
            $sheet->getStyle($dayAmtCoord)->getNumberFormat()->setFormatCode('₹#,##0.00');

            $sheet->setCellValue("{$partyColLetter}{$row}", ($hasArea ? '' : 'Day Total • ') . count($day['rows']) . ' Orders');
            $c = $fixedCount + 1;
            foreach ($columns as $prod) {
                $t = $day['totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                $formatted = $this->formatMainLoose($t['main'], $t['loose'], showZero: true);
                $sheet->setCellValueExplicit(Coordinate::stringFromColumnIndex($c++) . $row, $formatted, DataType::TYPE_STRING);
            }
            $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 9.5],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'FEF3C7']],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
            if ($fixedCount + 1 <= $totalCols) {
                $centerStart = Coordinate::stringFromColumnIndex($fixedCount + 1);
                $sheet->getStyle("{$centerStart}{$row}:{$lastColLetter}{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);
            }

            $row += 2;
        }

        // Multi-day Grand Total Row across the entire exported period
        if (count($days) > 1) {
            if ($hasArea) {
                $sheet->setCellValue("A{$row}", 'GRAND TOTAL');
            }
            $amtRefs = implode(',', array_map(fn ($rNum) => "{$amtColLetter}{$rNum}", $dayTotalRows));
            $sheet->setCellValue("{$amtColLetter}{$row}", "=SUM({$amtRefs})");
            $sheet->getStyle("{$amtColLetter}{$row}")->getNumberFormat()->setFormatCode('₹#,##0.00');
            $sheet->setCellValue("{$partyColLetter}{$row}", "Period Grand Total ({$dataset['total_orders']} Orders)");

            $c = $fixedCount + 1;
            foreach ($columns as $prod) {
                $gt = $dataset['grand_totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                $formatted = $this->formatMainLoose($gt['main'], $gt['loose'], showZero: true);
                $sheet->setCellValueExplicit(Coordinate::stringFromColumnIndex($c++) . $row, $formatted, DataType::TYPE_STRING);
            }
            $sheet->getStyle("A{$row}:{$lastColLetter}{$row}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 10, 'color' => ['rgb' => '0A2D6B']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'DBEAFE']],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_MEDIUM, 'color' => ['rgb' => '0A2D6B']]],
            ]);
            if ($fixedCount + 1 <= $totalCols) {
                $centerStart = Coordinate::stringFromColumnIndex($fixedCount + 1);
                $sheet->getStyle("{$centerStart}{$row}:{$lastColLetter}{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);
            }
        }

        $writer = new Xlsx($spreadsheet);
        $writer->save($outputPath);
    }

    public function normalizePair(int $main, int $loose, int $packSize): array
    {
        if ($packSize > 1 && $loose >= $packSize) {
            $main += intdiv($loose, $packSize);
            $loose = $loose % $packSize;
        }
        return ['main' => $main, 'loose' => $loose];
    }

    public function formatMainLoose(int $main, int $loose, bool $showZero = false): string
    {
        if ($main === 0 && $loose === 0) {
            return $showZero ? '0' : '';
        }
        if ($main > 0 && $loose > 0) {
            return "{$main}.{$loose}";
        }
        if ($main > 0) {
            return (string) $main;
        }
        return "0.{$loose}";
    }

    protected function pdfStylesheet(): string
    {
        return '
            body { font-family: dejavusans, sans-serif; font-size: 7.5pt; color: #0f172a; }
            .day-block { margin-bottom: 5mm; }
            .day-block-keep { page-break-inside: avoid; margin-bottom: 5mm; }
            .header-strip {
                background: #e2e8f0;
                border: 0.7pt solid #334155;
                border-bottom: none;
                padding: 3px 6px;
                font-size: 7.5pt;
                font-weight: bold;
            }
            .reg-table {
                width: 100%;
                border-collapse: collapse;
                table-layout: fixed;
            }
            .reg-table th, .reg-table td {
                border: 0.5pt solid #475569;
                padding: 2.2px 2px;
                vertical-align: middle;
            }
            .th-fixed {
                background: #f1f5f9;
                font-weight: bold;
                font-size: 7pt;
                text-align: center;
            }
            .th-rot {
                background: #f8fafc;
                font-weight: bold;
                font-size: 6.4pt;
                height: 27mm;
                text-align: center;
                vertical-align: bottom;
                padding: 2px 1px;
            }
            .td-area { font-size: 6.5pt; color: #334155; overflow: hidden; }
            .td-amt { font-size: 6.8pt; text-align: right; font-weight: bold; padding-right: 3px; }
            .td-party { font-size: 7pt; font-weight: bold; padding-left: 3px; text-align: left; overflow: hidden; }
            .td-qty { font-size: 6.8pt; text-align: center; font-weight: bold; }
            .qty-loose { color: #1d4ed8; }
            .row-alt td { background: #f8fafc; }
            .subtotal-row td {
                background: #fef3c7;
                font-weight: bold;
                font-size: 6.8pt;
                border-top: 1pt solid #0f172a;
            }
            .grand-row td {
                background: #dbeafe;
                color: #0a2d6b;
                font-weight: bold;
                font-size: 7.2pt;
                border-top: 1.2pt solid #0a2d6b;
                border-bottom: 1.2pt solid #0a2d6b;
            }
            .empty-box {
                border: 0.7pt solid #cbd5e1;
                padding: 20px;
                text-align: center;
                color: #64748b;
                font-size: 9pt;
            }
        ';
    }

    protected function renderPdfDayBlock(array $dataset, array $day, array $colSlice, bool $hasArea, string $chunkLabel, bool $keepTogether): string
    {
        $blockClass = $keepTogether ? 'day-block-keep' : 'day-block';
        $dateLabel = Carbon::parse($day['date'])->format('d-M-Y (D)');
        $colCount = count($colSlice);
        $areaW = $hasArea ? 17.0 : 0.0;
        $amtW = 15.0;
        $partyW = $hasArea ? 38.0 : 48.0;
        $skuW = $colCount > 0 ? round((285.0 - $areaW - $amtW - $partyW) / $colCount, 2) : 10.0;

        $html = '<div class="' . $blockClass . '">';
        $html .= '<div class="header-strip">'
            . '<span>Date: ' . e($dateLabel) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Beat: ' . e($dataset['beat_label']) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Executive: ' . e($dataset['executive_name']) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Orders: ' . count($day['rows']) . e($chunkLabel) . '</span>'
            . '</div>';

        $html .= '<table class="reg-table"><thead><tr>';
        if ($hasArea) {
            $html .= '<th class="th-fixed" style="width:' . $areaW . 'mm;">AREA</th>';
        }
        $html .= '<th class="th-fixed" style="width:' . $amtW . 'mm;">Amount (₹)</th>';
        $html .= '<th class="th-fixed" style="width:' . $partyW . 'mm; text-align:left; padding-left:3px;">Party Name</th>';

        foreach ($colSlice as $prod) {
            $html .= '<th class="th-rot" text-rotate="90" style="width:' . $skuW . 'mm;">' . e($prod['label']) . '</th>';
        }
        $html .= '</tr></thead><tbody>';

        foreach ($day['rows'] as $idx => $r) {
            $cls = ($idx % 2 === 1) ? ' class="row-alt"' : '';
            $html .= '<tr' . $cls . '>';
            if ($hasArea) {
                $html .= '<td class="td-area">' . e($r['area_name']) . '</td>';
            }
            $amtTxt = $r['collection_amount'] > 0 ? number_format($r['collection_amount'], 0) : '—';
            $html .= '<td class="td-amt">' . e($amtTxt) . '</td>';
            $html .= '<td class="td-party">' . e($r['party_name']) . '</td>';

            foreach ($colSlice as $prod) {
                $pair = $r['items'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                $qtyText = $this->formatMainLoose($pair['main'], $pair['loose']);
                $isLooseOnly = ($pair['main'] === 0 && $pair['loose'] > 0);
                $qCls = $isLooseOnly ? 'td-qty qty-loose' : 'td-qty';
                $html .= '<td class="' . $qCls . '">' . e($qtyText) . '</td>';
            }
            $html .= '</tr>';
        }

        // Daily Sub-Total Row
        $html .= '<tr class="subtotal-row">';
        if ($hasArea) {
            $html .= '<td style="text-align:center;">Total</td>';
        }
        $html .= '<td class="td-amt">₹' . number_format($day['total_amount'], 0) . '</td>';
        $html .= '<td class="td-party">' . count($day['rows']) . ' Parties Total</td>';
        foreach ($colSlice as $prod) {
            $t = $day['totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
            $tTxt = $this->formatMainLoose($t['main'], $t['loose'], showZero: true);
            $html .= '<td class="td-qty">' . e($tTxt) . '</td>';
        }
        $html .= '</tr></tbody></table></div>';

        return $html;
    }

    protected function renderPdfGrandTotalBlock(array $dataset, array $colSlice, bool $hasArea, string $chunkLabel): string
    {
        $colCount = count($colSlice);
        $areaW = $hasArea ? 17.0 : 0.0;
        $amtW = 15.0;
        $partyW = $hasArea ? 38.0 : 48.0;
        $skuW = $colCount > 0 ? round((285.0 - $areaW - $amtW - $partyW) / $colCount, 2) : 10.0;

        $html = '<div class="day-block-keep">';
        $html .= '<div class="header-strip">'
            . 'PERIOD GRAND TOTAL (' . strtoupper(e($dataset['period'])) . ': '
            . e($dataset['from_date']) . ' to ' . e($dataset['to_date']) . ')' . e($chunkLabel)
            . '</div>';

        $html .= '<table class="reg-table"><thead><tr>';
        if ($hasArea) {
            $html .= '<th class="th-fixed" style="width:' . $areaW . 'mm;">Summary</th>';
        }
        $html .= '<th class="th-fixed" style="width:' . $amtW . 'mm;">Total (₹)</th>';
        $html .= '<th class="th-fixed" style="width:' . $partyW . 'mm; text-align:left; padding-left:3px;">Item Totals</th>';
        foreach ($colSlice as $prod) {
            $html .= '<th class="th-rot" text-rotate="90" style="width:' . $skuW . 'mm;">' . e($prod['label']) . '</th>';
        }
        $html .= '</tr></thead><tbody><tr class="grand-row">';
        if ($hasArea) {
            $html .= '<td style="text-align:center;">ALL</td>';
        }
        $html .= '<td class="td-amt">₹' . number_format($dataset['grand_amount'], 0) . '</td>';
        $html .= '<td class="td-party">' . $dataset['total_orders'] . ' Orders Total</td>';
        foreach ($colSlice as $prod) {
            $gt = $dataset['grand_totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
            $gtTxt = $this->formatMainLoose($gt['main'], $gt['loose'], showZero: true);
            $html .= '<td class="td-qty">' . e($gtTxt) . '</td>';
        }
        $html .= '</tr></tbody></table></div>';

        return $html;
    }
}
