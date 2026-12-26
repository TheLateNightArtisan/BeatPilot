<?php

namespace App\Services;

use App\Support\BinaryUuid;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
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
     * Build structured daily/weekly/monthly booking register data enriched with Category Master,
     * Product Group/Variant headers, SKU, and Alias Code to match the attached Nirma Order Sheet template.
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

        // Load Category Master metadata (backward-compatible if table not present)
        $categoriesById = [];
        $hasCategoriesTable = Schema::connection('master')->hasTable('categories');
        if ($hasCategoriesTable) {
            $catQuery = DB::connection('master')->table('categories')->whereNull('deleted_at');
            if ($tenantId) {
                $catQuery->where('tenant_id', $tenantId);
            }
            foreach ($catQuery->get(['id', 'name', 'code', 'color_hex', 'sort_order']) as $cat) {
                $categoriesById[$cat->id] = [
                    'id' => $cat->id,
                    'name' => $cat->name,
                    'code' => $cat->code,
                    'color_hex' => $cat->color_hex ?: '#2B4C7E',
                    'sort_order' => (int) ($cat->sort_order ?? 0),
                ];
            }
        }

        // Load primary Product Aliases (original sheet codes)
        $aliasesByProduct = [];
        if (Schema::connection('master')->hasTable('product_aliases')) {
            $aliasQuery = DB::connection('master')->table('product_aliases')
                ->whereNull('deleted_at')
                ->where('is_active', true)
                ->orderByDesc('is_primary')
                ->orderBy('alias_code');
            if ($tenantId) {
                $aliasQuery->where('tenant_id', $tenantId);
            }
            foreach ($aliasQuery->get(['product_id', 'alias_code']) as $al) {
                if (!isset($aliasesByProduct[$al->product_id])) {
                    $aliasesByProduct[$al->product_id] = $al->alias_code;
                }
            }
        }

        // 1. Load active tenant products in category & sort order
        $selectCols = ['id', 'name', 'short_name', 'unit', 'pack_size', 'secondary_unit', 'sort_order'];
        foreach (['category_id', 'sku', 'report_group_label', 'variant_label', 'report_notes'] as $optCol) {
            if (Schema::connection('master')->hasColumn('products', $optCol)) {
                $selectCols[] = $optCol;
            }
        }

        $productQuery = DB::connection('master')->table('products')
            ->whereNull('deleted_at')
            ->where('is_active', true)
            ->orderBy('sort_order')
            ->orderBy('name');
        if ($tenantId) {
            $productQuery->where('tenant_id', $tenantId);
        }
        $catalogRows = $productQuery->get($selectCols);

        $productsById = [];
        foreach ($catalogRows as $p) {
            $cat = (!empty($p->category_id) && isset($categoriesById[$p->category_id]))
                ? $categoriesById[$p->category_id]
                : null;
            $productsById[$p->id] = [
                'id' => $p->id,
                'name' => $p->name,
                'label' => !empty($p->short_name) ? $p->short_name : $p->name,
                'sku' => $p->sku ?? null,
                'alias_code' => $aliasesByProduct[$p->id] ?? ($p->sku ?? ''),
                'category_id' => $cat['id'] ?? null,
                'category_name' => $cat['name'] ?? 'General',
                'category_color' => $cat['color_hex'] ?? '#1E3A5F',
                'category_sort' => $cat['sort_order'] ?? 9999,
                'report_group_label' => !empty($p->report_group_label) ? $p->report_group_label : (!empty($p->short_name) ? $p->short_name : $p->name),
                'variant_label' => !empty($p->variant_label) ? $p->variant_label : ($p->unit ?: ''),
                'report_notes' => $p->report_notes ?? '',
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
        $allCatalogMeta = $productsById;
        foreach ($itemsByBooking as $lineList) {
            foreach ($lineList as $it) {
                $pid = BinaryUuid::binaryToUuid($it->product_id);
                if ($pid && !isset($allCatalogMeta[$pid])) {
                    $allCatalogMeta[$pid] = [
                        'id' => $pid,
                        'name' => $it->product_name_snapshot,
                        'label' => $it->product_name_snapshot,
                        'sku' => null,
                        'alias_code' => '',
                        'category_id' => null,
                        'category_name' => 'General',
                        'category_color' => '#1E3A5F',
                        'category_sort' => 99999,
                        'report_group_label' => $it->product_name_snapshot,
                        'variant_label' => $it->unit_snapshot ?: '',
                        'report_notes' => 'Archived item',
                        'unit' => $it->unit_snapshot ?: 'Bag',
                        'pack_size' => max(1, (int) ($it->pack_size_snapshot ?? 1)),
                        'secondary_unit' => $it->secondary_unit_snapshot ?: 'Nos',
                        'sort_order' => 99999,
                    ];
                }
            }
        }

        // Sort columns by category_sort, then sort_order, then name (groups categories contiguously!)
        uasort($allCatalogMeta, function ($a, $b) {
            if ($a['category_sort'] !== $b['category_sort']) {
                return $a['category_sort'] <=> $b['category_sort'];
            }
            if ($a['category_name'] !== $b['category_name']) {
                return strcmp($a['category_name'], $b['category_name']);
            }
            if ($a['sort_order'] !== $b['sort_order']) {
                return $a['sort_order'] <=> $b['sort_order'];
            }
            return strcmp($a['name'], $b['name']);
        });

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
            $rowMainTotal = 0;
            $rowLooseTotal = 0;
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
                $rowMainTotal += $m;
                $rowLooseTotal += $l;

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
                    'total_qty' => 0,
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
                'row_total_qty' => $rowMainTotal,
                'row_total_loose' => $rowLooseTotal,
            ];
            $daysMap[$dateKey]['total_amount'] += $amount;
            $daysMap[$dateKey]['total_qty'] += $rowMainTotal;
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
        $grandQtyTotal = 0;
        foreach ($columns as $col) {
            $pid = $col['id'];
            $raw = $rawGrandByProduct[$pid] ?? ['main' => 0, 'loose' => 0];
            $norm = $this->normalizePair($raw['main'], $raw['loose'], $col['pack_size']);
            $grandTotals[$pid] = $norm;
            $grandQtyTotal += $norm['main'];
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
            'grand_qty' => $grandQtyTotal,
            'grand_totals' => $grandTotals,
            'total_orders' => $bookings->count(),
            'generated_at' => Carbon::now($tz)->format('d-M-Y H:i'),
        ];
    }

    /**
     * Build contiguous category header spans for the 3-row grouped header.
     *
     * @return array<int, array{name:string, color_hex:string, count:int}>
     */
    public function buildCategorySpans(array $columns): array
    {
        $spans = [];
        foreach ($columns as $col) {
            $name = $col['category_name'] ?? 'General';
            $color = $col['category_color'] ?? '#1E3A5F';
            $lastIdx = count($spans) - 1;
            if ($lastIdx >= 0 && $spans[$lastIdx]['name'] === $name) {
                $spans[$lastIdx]['count']++;
            } else {
                $spans[] = ['name' => $name, 'color_hex' => $color, 'count' => 1];
            }
        }
        return $spans;
    }

    /**
     * Render A4 Landscape PDF matching the Nirma Product Order Sheet — Reorganized by Category.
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

        $mpdf->SetTitle("{$dataset['tenant_name']} — Product Order Sheet ({$dataset['from_date']})");
        $mpdf->SetFooter(
            "{$dataset['tenant_name']} Product Order Sheet — Reorganized by Category|Page {PAGENO} of {nbpg}|Printed {$dataset['generated_at']}"
        );

        $columns = $dataset['columns'];
        $days = $dataset['days'];

        $mpdf->WriteHTML($this->pdfStylesheet(), \Mpdf\HTMLParserMode::HEADER_CSS);

        if (empty($days)) {
            $emptyHtml = '<div class="title-banner">' . e(strtoupper($dataset['tenant_name'])) . ' — WHOLESALE ORDER SHEET</div>'
                . '<div class="header-strip">'
                . '<span><b>Salesman / Name:</b> ' . e($dataset['executive_name']) . '</span>'
                . ' &nbsp;|&nbsp; <span><b>Route / Area:</b> ' . e($dataset['beat_label']) . '</span>'
                . ' &nbsp;|&nbsp; <span><b>Date:</b> ' . e($dataset['from_date']) . ' to ' . e($dataset['to_date']) . '</span>'
                . '</div>'
                . '<div class="empty-box">No active orders found for the selected period and filters.</div>';
            $mpdf->WriteHTML($emptyHtml, \Mpdf\HTMLParserMode::HTML_BODY);
            $mpdf->Output($outputPath, \Mpdf\Output\Destination::FILE);
            return;
        }

        // Up to 24 product columns fit cleanly on 1 A4 Landscape width alongside Sr/Area/Party/Amount/TotalQty
        $colChunks = !empty($columns) ? array_chunk($columns, 24) : [[]];
        $printableHeightMm = 190.0;

        foreach ($colChunks as $chunkIdx => $colSlice) {
            if ($chunkIdx > 0) {
                $mpdf->AddPage();
            }

            $usedHeightMm = 0.0;
            $chunkLabel = count($colChunks) > 1
                ? ' [Items ' . (($chunkIdx * 24) + 1) . '–' . (($chunkIdx * 24) + count($colSlice)) . ']'
                : '';

            foreach ($days as $dayIdx => $day) {
                $rowCount = count($day['rows']);
                $estimatedBlockMm = 44.0 + ($rowCount * 5.6);

                if ($dayIdx > 0) {
                    if ($pageMode === 'one_per_page' || ($usedHeightMm + $estimatedBlockMm) > $printableHeightMm) {
                        $mpdf->AddPage();
                        $usedHeightMm = 0.0;
                    } else {
                        $usedHeightMm += 4.0;
                    }
                }

                $mpdf->WriteHTML(
                    $this->renderPdfDayBlock($dataset, $day, $colSlice, $chunkLabel, $rowCount <= 22),
                    \Mpdf\HTMLParserMode::HTML_BODY
                );
                $usedHeightMm += $estimatedBlockMm;
            }

            if (count($days) > 1) {
                if (($usedHeightMm + 42.0) > $printableHeightMm) {
                    $mpdf->AddPage();
                }
                $mpdf->WriteHTML(
                    $this->renderPdfGrandTotalBlock($dataset, $colSlice, $chunkLabel),
                    \Mpdf\HTMLParserMode::HTML_BODY
                );
            }
        }

        $mpdf->Output($outputPath, \Mpdf\Output\Destination::FILE);
    }

    /**
     * Render Excel (.xlsx) workbook matching the attached Nirma template:
     *   Sheet 1: "Order Sheet" (3-row grouped category header, Sr. No., Area, Party/Shop Name, Amount ₹, SKUs, Total Qty, live SUM formulas)
     *   Sheet 2: "Product Reference & Summary" (Catalog + live cross-sheet qty links + Category-Wise Order Summary with COUNTIF/SUMIF)
     */
    public function renderXlsx(array $dataset, string $outputPath): void
    {
        $spreadsheet = new Spreadsheet();
        $sheet = $spreadsheet->getActiveSheet();
        $sheet->setTitle('Order Sheet');

        $sheet->getPageSetup()
            ->setOrientation(PageSetup::ORIENTATION_LANDSCAPE)
            ->setPaperSize(PageSetup::PAPERSIZE_A4)
            ->setFitToWidth(1)
            ->setFitToHeight(0);
        $sheet->getPageMargins()->setTop(0.25)->setBottom(0.25)->setLeft(0.2)->setRight(0.2);

        $columns = $dataset['columns'];
        $days = $dataset['days'];
        $skuCount = count($columns);
        // Fixed left: A=Sr. No., B=Area, C=Party / Shop Name, D=Amount (₹) => 4 cols
        // Dynamic SKUs: E .. (4 + skuCount)
        // Fixed right: Total Qty => (5 + skuCount)
        $fixedLeft = 4;
        $totalQtyColIdx = $fixedLeft + $skuCount + 1;
        $lastColLetter = Coordinate::stringFromColumnIndex(max(5, $totalQtyColIdx));
        $firstSkuLetter = Coordinate::stringFromColumnIndex($fixedLeft + 1);
        $lastSkuLetter = $skuCount > 0 ? Coordinate::stringFromColumnIndex($fixedLeft + $skuCount) : $firstSkuLetter;
        $totalQtyLetter = Coordinate::stringFromColumnIndex($totalQtyColIdx);

        // Row 1: Title Banner
        $sheet->setCellValue('A1', strtoupper($dataset['tenant_name']) . ' — WHOLESALE ORDER SHEET');
        $sheet->mergeCells("A1:{$lastColLetter}1");
        $sheet->getStyle("A1:{$lastColLetter}1")->applyFromArray([
            'font' => ['bold' => true, 'size' => 13, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
            'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER],
        ]);
        $sheet->getRowDimension(1)->setRowHeight(24);

        // Row 2: Salesman / Route / Date bar
        $sheet->setCellValue('A2', 'Salesman / Name:');
        $sheet->mergeCells('A2:B2');
        $sheet->setCellValue('C2', $dataset['executive_name']);
        $sheet->mergeCells('C2:D2');
        $dateText = ($dataset['from_date'] === $dataset['to_date'])
            ? Carbon::parse($dataset['from_date'])->format('d-M-Y')
            : ($dataset['from_date'] . ' to ' . $dataset['to_date']);
        $sheet->setCellValue('E2', "Route / Area: {$dataset['beat_label']}   |   Date: {$dateText}");
        if ($totalQtyColIdx >= 5) {
            $sheet->mergeCells("E2:{$lastColLetter}2");
        }
        $sheet->getStyle("A2:{$lastColLetter}2")->applyFromArray([
            'font' => ['bold' => true, 'size' => 9.5, 'color' => ['rgb' => '0F172A']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'F1F5F9']],
            'alignment' => ['vertical' => Alignment::VERTICAL_CENTER],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => 'CBD5E1']]],
        ]);
        $sheet->getRowDimension(2)->setRowHeight(20);

        // Row 4–6: 3-Row Grouped Category Header
        $headerTop = 4;
        $headerMid = 5;
        $headerBot = 6;

        $fixedHeaders = [
            'A' => "Sr.\nNo.",
            'B' => 'Area',
            'C' => 'Party / Shop Name',
            'D' => "Amount\n(₹)",
        ];
        foreach ($fixedHeaders as $colLet => $label) {
            $sheet->setCellValue("{$colLet}{$headerTop}", $label);
            $sheet->mergeCells("{$colLet}{$headerTop}:{$colLet}{$headerBot}");
            $sheet->getStyle("{$colLet}{$headerTop}:{$colLet}{$headerBot}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 9.5, 'color' => ['rgb' => 'FFFFFF']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
                'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER, 'wrapText' => true],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
        }

        // Category Group spans on Row 4
        $c = $fixedLeft + 1;
        foreach ($this->buildCategorySpans($columns) as $span) {
            $startLet = Coordinate::stringFromColumnIndex($c);
            $endLet = Coordinate::stringFromColumnIndex($c + $span['count'] - 1);
            $sheet->setCellValue("{$startLet}{$headerTop}", strtoupper($span['name']));
            if ($span['count'] > 1) {
                $sheet->mergeCells("{$startLet}{$headerTop}:{$endLet}{$headerTop}");
            }
            $hex = ltrim((string) $span['color_hex'], '#');
            if (strlen($hex) !== 6) {
                $hex = '2B4C7E';
            }
            $sheet->getStyle("{$startLet}{$headerTop}:{$endLet}{$headerTop}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 9, 'color' => ['rgb' => 'FFFFFF']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => strtoupper($hex)]],
                'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER, 'wrapText' => true],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
            $c += $span['count'];
        }

        // Row 5 (Product Group Label) & Row 6 (Variant / Pack Size Label)
        $c = $fixedLeft + 1;
        foreach ($columns as $prod) {
            $let = Coordinate::stringFromColumnIndex($c);
            $sheet->setCellValue("{$let}{$headerMid}", $prod['report_group_label']);
            $sheet->setCellValue("{$let}{$headerBot}", $prod['variant_label']);
            $sheet->getColumnDimension($let)->setWidth(9);
            $c++;
        }
        if ($skuCount > 0) {
            $sheet->getStyle("{$firstSkuLetter}{$headerMid}:{$lastSkuLetter}{$headerMid}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 8.5, 'color' => ['rgb' => '0F172A']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'E2E8F0']],
                'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER, 'wrapText' => true],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
            $sheet->getStyle("{$firstSkuLetter}{$headerBot}:{$lastSkuLetter}{$headerBot}")->applyFromArray([
                'font' => ['bold' => true, 'size' => 8, 'color' => ['rgb' => '334155']],
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'F1F5F9']],
                'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER, 'wrapText' => true],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
            ]);
        }

        // Fixed Right: Total Qty
        $sheet->setCellValue("{$totalQtyLetter}{$headerTop}", "Total\nQty");
        $sheet->mergeCells("{$totalQtyLetter}{$headerTop}:{$totalQtyLetter}{$headerBot}");
        $sheet->getStyle("{$totalQtyLetter}{$headerTop}:{$totalQtyLetter}{$headerBot}")->applyFromArray([
            'font' => ['bold' => true, 'size' => 9.5, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
            'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER, 'vertical' => Alignment::VERTICAL_CENTER, 'wrapText' => true],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);

        $sheet->getColumnDimension('A')->setWidth(6);
        $sheet->getColumnDimension('B')->setWidth(14);
        $sheet->getColumnDimension('C')->setWidth(26);
        $sheet->getColumnDimension('D')->setWidth(12);
        $sheet->getColumnDimension($totalQtyLetter)->setWidth(9);
        $sheet->getRowDimension($headerTop)->setRowHeight(20);
        $sheet->getRowDimension($headerMid)->setRowHeight(26);
        $sheet->getRowDimension($headerBot)->setRowHeight(18);
        $sheet->freezePane('E7');

        // Flatten all order rows chronologically
        $flatRows = [];
        foreach ($days as $day) {
            foreach ($day['rows'] as $r) {
                $flatRows[] = $r;
            }
        }

        $firstDataRow = 7;
        $row = $firstDataRow;
        $sr = 1;
        foreach ($flatRows as $orderRow) {
            $sheet->setCellValueExplicit("A{$row}", $sr, DataType::TYPE_NUMERIC);
            $sheet->setCellValue("B{$row}", $orderRow['area_name']);
            $sheet->setCellValue("C{$row}", $orderRow['party_name']);
            if ($orderRow['collection_amount'] > 0) {
                $sheet->setCellValueExplicit("D{$row}", $orderRow['collection_amount'], DataType::TYPE_NUMERIC);
                $sheet->getStyle("D{$row}")->getNumberFormat()->setFormatCode('₹#,##0');
            }

            $c = $fixedLeft + 1;
            foreach ($columns as $prod) {
                $pair = $orderRow['items'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                $let = Coordinate::stringFromColumnIndex($c++);
                if ($pair['main'] > 0 && $pair['loose'] === 0) {
                    $sheet->setCellValueExplicit("{$let}{$row}", $pair['main'], DataType::TYPE_NUMERIC);
                } elseif ($pair['main'] > 0 || $pair['loose'] > 0) {
                    $sheet->setCellValueExplicit("{$let}{$row}", $this->formatMainLoose($pair['main'], $pair['loose']), DataType::TYPE_STRING);
                }
            }

            if ($skuCount > 0) {
                $sheet->setCellValue("{$totalQtyLetter}{$row}", "=SUM({$firstSkuLetter}{$row}:{$lastSkuLetter}{$row})");
            } else {
                $sheet->setCellValueExplicit("{$totalQtyLetter}{$row}", 0, DataType::TYPE_NUMERIC);
            }
            $sheet->getStyle("{$totalQtyLetter}{$row}")->getNumberFormat()->setFormatCode('#,##0;-#,##0;""');
            $sheet->getStyle("{$totalQtyLetter}{$row}")->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setRGB('EEF2F6');

            $bg = ($sr % 2 === 1) ? 'FFFFFF' : 'F8FAFC';
            $sheet->getStyle("A{$row}:D{$row}")->getFill()->setFillType(Fill::FILL_SOLID)->getStartColor()->setRGB($bg);
            $sheet->getStyle("A{$row}:{$totalQtyLetter}{$row}")->applyFromArray([
                'font' => ['size' => 9],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => 'CBD5E1']]],
            ]);
            $sheet->getStyle("A{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);
            $sheet->getStyle("D{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_RIGHT);
            $sheet->getStyle("E{$row}:{$totalQtyLetter}{$row}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);

            $row++;
            $sr++;
        }

        $lastDataRow = max($firstDataRow, $row - 1);

        // TOTAL Row
        $totalRow = $row;
        $sheet->setCellValue("A{$totalRow}", 'TOTAL');
        $sheet->mergeCells("A{$totalRow}:C{$totalRow}");
        if (!empty($flatRows)) {
            $sheet->setCellValue("D{$totalRow}", "=SUM(D{$firstDataRow}:D{$lastDataRow})");
        } else {
            $sheet->setCellValueExplicit("D{$totalRow}", 0, DataType::TYPE_NUMERIC);
        }
        $sheet->getStyle("D{$totalRow}")->getNumberFormat()->setFormatCode('₹#,##0');

        $c = $fixedLeft + 1;
        foreach ($columns as $_) {
            $let = Coordinate::stringFromColumnIndex($c++);
            if (!empty($flatRows)) {
                $sheet->setCellValue("{$let}{$totalRow}", "=SUM({$let}{$firstDataRow}:{$let}{$lastDataRow})");
            } else {
                $sheet->setCellValueExplicit("{$let}{$totalRow}", 0, DataType::TYPE_NUMERIC);
            }
            $sheet->getStyle("{$let}{$totalRow}")->getNumberFormat()->setFormatCode('#,##0');
        }
        if (!empty($flatRows)) {
            $sheet->setCellValue("{$totalQtyLetter}{$totalRow}", "=SUM({$totalQtyLetter}{$firstDataRow}:{$totalQtyLetter}{$lastDataRow})");
        } else {
            $sheet->setCellValueExplicit("{$totalQtyLetter}{$totalRow}", 0, DataType::TYPE_NUMERIC);
        }
        $sheet->getStyle("{$totalQtyLetter}{$totalRow}")->getNumberFormat()->setFormatCode('#,##0');
        $sheet->getStyle("A{$totalRow}:{$totalQtyLetter}{$totalRow}")->applyFromArray([
            'font' => ['bold' => true, 'size' => 9.5, 'color' => ['rgb' => '0F172A']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'E8EEF5']],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);
        $sheet->getStyle("A{$totalRow}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);
        $sheet->getStyle("D{$totalRow}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_RIGHT);
        $sheet->getStyle("E{$totalRow}:{$totalQtyLetter}{$totalRow}")->getAlignment()->setHorizontal(Alignment::HORIZONTAL_CENTER);

        // Footnote if any product has report_notes
        $notes = [];
        foreach ($columns as $col) {
            if (!empty($col['report_notes'])) {
                $notes[] = "{$col['report_group_label']} ({$col['variant_label']}): {$col['report_notes']}";
            }
        }
        if (!empty($notes)) {
            $noteRow = $totalRow + 2;
            $sheet->setCellValue("A{$noteRow}", '*Notes: ' . implode(' | ', $notes));
            $sheet->mergeCells("A{$noteRow}:{$totalQtyLetter}{$noteRow}");
            $sheet->getStyle("A{$noteRow}")->getFont()->setItalic(true)->setSize(8.5)->getColor()->setRGB('475569');
        }

        // --- Sheet 2: Product Reference & Summary ---
        $this->buildReferenceSummarySheet($spreadsheet, $dataset, $totalRow);

        $spreadsheet->setActiveSheetIndex(0);
        $writer = new Xlsx($spreadsheet);
        $writer->save($outputPath);
    }

    protected function buildReferenceSummarySheet(Spreadsheet $spreadsheet, array $dataset, int $orderSheetTotalRow): void
    {
        $summary = $spreadsheet->createSheet();
        $summary->setTitle('Product Reference & Summary');

        $columns = $dataset['columns'];
        $summary->setCellValue('A1', strtoupper($dataset['tenant_name']) . ' PRODUCT CATALOG & LIVE ORDER SUMMARY');
        $summary->mergeCells('A1:G1');
        $summary->getStyle('A1:G1')->applyFromArray([
            'font' => ['bold' => true, 'size' => 12, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
            'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER],
        ]);

        $headers = ['Sr.', 'Category', 'Full Product Name', 'Pack Size', 'SKU / Original Sheet Code', 'Total Ordered Qty', 'Notes / Corrections'];
        foreach ($headers as $idx => $h) {
            $col = Coordinate::stringFromColumnIndex($idx + 1);
            $summary->setCellValue("{$col}3", $h);
        }
        $summary->getStyle('A3:G3')->applyFromArray([
            'font' => ['bold' => true, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '2F527A']],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);
        $summary->freezePane('A4');

        $r = 4;
        $uniqueCats = [];
        foreach ($columns as $idx => $col) {
            $orderLet = Coordinate::stringFromColumnIndex(5 + $idx);
            $catName = $col['category_name'] ?? 'General';
            $uniqueCats[$catName] = true;

            $summary->setCellValue("A{$r}", $idx + 1);
            $summary->setCellValue("B{$r}", $catName);
            $summary->setCellValue("C{$r}", $col['name']);
            $summary->setCellValue("D{$r}", $col['variant_label']);
            $summary->setCellValue("E{$r}", $col['alias_code'] ?: ($col['sku'] ?? ''));
            $summary->setCellValue("F{$r}", "='Order Sheet'!{$orderLet}{$orderSheetTotalRow}");
            $summary->setCellValue("G{$r}", $col['report_notes'] ?? '');
            $summary->getStyle("F{$r}")->getNumberFormat()->setFormatCode('#,##0');

            $bg = ($idx % 2 === 0) ? 'FFFFFF' : 'F8FAFC';
            $summary->getStyle("A{$r}:G{$r}")->applyFromArray([
                'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => $bg]],
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => 'CBD5E1']]],
            ]);
            $r++;
        }

        $lastCatalogRow = max(4, $r - 1);
        $grandRow = $r;
        $summary->setCellValue("A{$grandRow}", 'GRAND TOTAL UNITS ORDERED');
        $summary->mergeCells("A{$grandRow}:E{$grandRow}");
        $summary->setCellValue("F{$grandRow}", !empty($columns) ? "=SUM(F4:F{$lastCatalogRow})" : 0);
        $summary->setCellValue("G{$grandRow}", 'Matches Order Sheet Grand Total');
        $summary->getStyle("F{$grandRow}")->getNumberFormat()->setFormatCode('#,##0');
        $summary->getStyle("A{$grandRow}:G{$grandRow}")->applyFromArray([
            'font' => ['bold' => true],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'E8EEF5']],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);

        // Category-Wise Order Summary table
        $catTitleRow = $grandRow + 3;
        $summary->setCellValue("B{$catTitleRow}", 'CATEGORY-WISE ORDER SUMMARY');
        $summary->mergeCells("B{$catTitleRow}:D{$catTitleRow}");
        $summary->getStyle("B{$catTitleRow}:D{$catTitleRow}")->applyFromArray([
            'font' => ['bold' => true, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '1E3A5F']],
            'alignment' => ['horizontal' => Alignment::HORIZONTAL_CENTER],
        ]);

        $catHeaderRow = $catTitleRow + 1;
        $summary->setCellValue("B{$catHeaderRow}", 'Category');
        $summary->setCellValue("C{$catHeaderRow}", 'SKU Count');
        $summary->setCellValue("D{$catHeaderRow}", 'Total Units');
        $summary->getStyle("B{$catHeaderRow}:D{$catHeaderRow}")->applyFromArray([
            'font' => ['bold' => true, 'color' => ['rgb' => 'FFFFFF']],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => '2F527A']],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);

        $cr = $catHeaderRow + 1;
        $catStartRow = $cr;
        foreach (array_keys($uniqueCats) as $catName) {
            $summary->setCellValue("B{$cr}", $catName);
            $summary->setCellValue("C{$cr}", "=COUNTIF(\$B\$4:\$B\${$lastCatalogRow}, B{$cr})");
            $summary->setCellValue("D{$cr}", "=SUMIF(\$B\$4:\$B\${$lastCatalogRow}, B{$cr}, \$F\$4:\$F\${$lastCatalogRow})");
            $summary->getStyle("D{$cr}")->getNumberFormat()->setFormatCode('#,##0');
            $summary->getStyle("B{$cr}:D{$cr}")->applyFromArray([
                'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => 'CBD5E1']]],
            ]);
            $cr++;
        }
        $catLastRow = max($catStartRow, $cr - 1);
        $summary->setCellValue("B{$cr}", 'TOTAL');
        $summary->setCellValue("C{$cr}", !empty($uniqueCats) ? "=SUM(C{$catStartRow}:C{$catLastRow})" : 0);
        $summary->setCellValue("D{$cr}", !empty($uniqueCats) ? "=SUM(D{$catStartRow}:D{$catLastRow})" : 0);
        $summary->getStyle("D{$cr}")->getNumberFormat()->setFormatCode('#,##0');
        $summary->getStyle("B{$cr}:D{$cr}")->applyFromArray([
            'font' => ['bold' => true],
            'fill' => ['fillType' => Fill::FILL_SOLID, 'startColor' => ['rgb' => 'E8EEF5']],
            'borders' => ['allBorders' => ['borderStyle' => Border::BORDER_THIN, 'color' => ['rgb' => '334155']]],
        ]);

        foreach (['A' => 6, 'B' => 20, 'C' => 36, 'D' => 12, 'E' => 24, 'F' => 18, 'G' => 30] as $colLet => $w) {
            $summary->getColumnDimension($colLet)->setWidth($w);
        }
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
            body { font-family: dejavusans, sans-serif; font-size: 7pt; color: #0f172a; }
            .title-banner {
                background: #1e3a5f;
                color: #ffffff;
                text-align: center;
                font-size: 10pt;
                font-weight: bold;
                padding: 4px 6px;
            }
            .day-block { margin-bottom: 5mm; }
            .day-block-keep { page-break-inside: avoid; margin-bottom: 5mm; }
            .header-strip {
                background: #f1f5f9;
                border: 0.7pt solid #334155;
                border-bottom: none;
                padding: 3px 6px;
                font-size: 7.2pt;
                font-weight: bold;
            }
            .reg-table {
                width: 100%;
                border-collapse: collapse;
                table-layout: fixed;
            }
            .reg-table th, .reg-table td {
                border: 0.5pt solid #475569;
                padding: 2px 1.5px;
                vertical-align: middle;
            }
            .th-fixed {
                background: #1e3a5f;
                color: #ffffff;
                font-weight: bold;
                font-size: 6.5pt;
                text-align: center;
            }
            .th-cat {
                color: #ffffff;
                font-weight: bold;
                font-size: 6pt;
                text-align: center;
                padding: 2px 1px;
            }
            .th-grp {
                background: #e2e8f0;
                color: #0f172a;
                font-weight: bold;
                font-size: 5.8pt;
                text-align: center;
                padding: 2px 1px;
            }
            .th-var {
                background: #f1f5f9;
                color: #334155;
                font-weight: bold;
                font-size: 5.6pt;
                text-align: center;
                padding: 1.5px 1px;
            }
            .td-sr { font-size: 6.2pt; text-align: center; color: #334155; }
            .td-area { font-size: 6.2pt; color: #334155; overflow: hidden; }
            .td-amt { font-size: 6.4pt; text-align: right; font-weight: bold; padding-right: 2px; }
            .td-party { font-size: 6.6pt; font-weight: bold; padding-left: 2px; text-align: left; overflow: hidden; }
            .td-qty { font-size: 6.4pt; text-align: center; font-weight: bold; }
            .td-row-total { font-size: 6.4pt; text-align: center; font-weight: bold; background: #eef2f6; }
            .qty-loose { color: #1d4ed8; }
            .row-alt td { background: #f8fafc; }
            .row-alt .td-row-total { background: #e2e8f0; }
            .subtotal-row td {
                background: #e8eef5;
                font-weight: bold;
                font-size: 6.5pt;
                border-top: 1pt solid #0f172a;
            }
            .grand-row td {
                background: #dbeafe;
                color: #0a2d6b;
                font-weight: bold;
                font-size: 6.8pt;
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

    protected function renderPdfDayBlock(array $dataset, array $day, array $colSlice, string $chunkLabel, bool $keepTogether): string
    {
        $blockClass = $keepTogether ? 'day-block-keep' : 'day-block';
        $dateLabel = Carbon::parse($day['date'])->format('d-M-Y (D)');
        $colCount = count($colSlice);
        $srW = 7.0;
        $areaW = 16.0;
        $partyW = 35.0;
        $amtW = 14.0;
        $totW = 10.0;
        $skuW = $colCount > 0 ? round((285.0 - $srW - $areaW - $partyW - $amtW - $totW) / $colCount, 2) : 10.0;

        $html = '<div class="' . $blockClass . '">';
        $html .= '<div class="title-banner">' . e(strtoupper($dataset['tenant_name'])) . ' — WHOLESALE ORDER SHEET' . e($chunkLabel) . '</div>';
        $html .= '<div class="header-strip">'
            . '<span>Name: ' . e($dataset['executive_name']) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Area / Beat: ' . e($dataset['beat_label']) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Date: ' . e($dateLabel) . '</span>'
            . ' &nbsp;&nbsp;|&nbsp;&nbsp; <span>Orders: ' . count($day['rows']) . '</span>'
            . '</div>';

        $html .= '<table class="reg-table"><thead>';
        // Row 1: Category Group Headers
        $html .= '<tr>';
        $html .= '<th class="th-fixed" rowspan="3" style="width:' . $srW . 'mm;">Sr.</th>';
        $html .= '<th class="th-fixed" rowspan="3" style="width:' . $areaW . 'mm;">Area</th>';
        $html .= '<th class="th-fixed" rowspan="3" style="width:' . $partyW . 'mm; text-align:left; padding-left:2px;">Party / Shop Name</th>';
        $html .= '<th class="th-fixed" rowspan="3" style="width:' . $amtW . 'mm;">Amount<br/>(₹)</th>';
        foreach ($this->buildCategorySpans($colSlice) as $span) {
            $bg = preg_match('/^#[0-9A-Fa-f]{6}$/', $span['color_hex']) ? $span['color_hex'] : '#2b4c7e';
            $html .= '<th class="th-cat" colspan="' . $span['count'] . '" style="background:' . e($bg) . ';">' . e($span['name']) . '</th>';
        }
        $html .= '<th class="th-fixed" rowspan="3" style="width:' . $totW . 'mm;">Total<br/>Qty</th>';
        $html .= '</tr>';

        // Row 2: Product Group Labels
        $html .= '<tr>';
        foreach ($colSlice as $prod) {
            $html .= '<th class="th-grp" style="width:' . $skuW . 'mm;">' . e($prod['report_group_label']) . '</th>';
        }
        $html .= '</tr>';

        // Row 3: Variant / Pack Size Labels
        $html .= '<tr>';
        foreach ($colSlice as $prod) {
            $html .= '<th class="th-var" style="width:' . $skuW . 'mm;">' . e($prod['variant_label']) . '</th>';
        }
        $html .= '</tr></thead><tbody>';

        foreach ($day['rows'] as $idx => $r) {
            $cls = ($idx % 2 === 1) ? ' class="row-alt"' : '';
            $html .= '<tr' . $cls . '>';
            $html .= '<td class="td-sr">' . ($idx + 1) . '</td>';
            $html .= '<td class="td-area">' . e($r['area_name']) . '</td>';
            $html .= '<td class="td-party">' . e($r['party_name']) . '</td>';
            $amtTxt = $r['collection_amount'] > 0 ? number_format($r['collection_amount'], 0) : '';
            $html .= '<td class="td-amt">' . e($amtTxt) . '</td>';

            foreach ($colSlice as $prod) {
                $pair = $r['items'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
                $qtyText = $this->formatMainLoose($pair['main'], $pair['loose']);
                $isLooseOnly = ($pair['main'] === 0 && $pair['loose'] > 0);
                $qCls = $isLooseOnly ? 'td-qty qty-loose' : 'td-qty';
                $html .= '<td class="' . $qCls . '">' . e($qtyText) . '</td>';
            }
            $rowTotTxt = $r['row_total_qty'] > 0 ? number_format($r['row_total_qty']) : '';
            $html .= '<td class="td-row-total">' . e($rowTotTxt) . '</td>';
            $html .= '</tr>';
        }

        // Daily TOTAL Row
        $html .= '<tr class="subtotal-row">';
        $html .= '<td colspan="3" style="text-align:center;">TOTAL (' . count($day['rows']) . ' Parties)</td>';
        $html .= '<td class="td-amt">₹' . number_format($day['total_amount'], 0) . '</td>';
        foreach ($colSlice as $prod) {
            $t = $day['totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
            $tTxt = $this->formatMainLoose($t['main'], $t['loose'], showZero: true);
            $html .= '<td class="td-qty">' . e($tTxt) . '</td>';
        }
        $html .= '<td class="td-row-total">' . number_format($day['total_qty']) . '</td>';
        $html .= '</tr></tbody></table></div>';

        return $html;
    }

    protected function renderPdfGrandTotalBlock(array $dataset, array $colSlice, string $chunkLabel): string
    {
        $colCount = count($colSlice);
        $srW = 7.0;
        $areaW = 16.0;
        $partyW = 35.0;
        $amtW = 14.0;
        $totW = 10.0;
        $skuW = $colCount > 0 ? round((285.0 - $srW - $areaW - $partyW - $amtW - $totW) / $colCount, 2) : 10.0;

        $html = '<div class="day-block-keep">';
        $html .= '<div class="header-strip">'
            . 'PERIOD GRAND TOTAL (' . strtoupper(e($dataset['period'])) . ': '
            . e($dataset['from_date']) . ' to ' . e($dataset['to_date']) . ')' . e($chunkLabel)
            . '</div>';

        $html .= '<table class="reg-table"><thead><tr>';
        $html .= '<th class="th-fixed" colspan="3" style="width:' . ($srW + $areaW + $partyW) . 'mm;">Summary</th>';
        $html .= '<th class="th-fixed" style="width:' . $amtW . 'mm;">Total (₹)</th>';
        foreach ($colSlice as $prod) {
            $html .= '<th class="th-grp" style="width:' . $skuW . 'mm;">' . e($prod['report_group_label']) . '<br/>' . e($prod['variant_label']) . '</th>';
        }
        $html .= '<th class="th-fixed" style="width:' . $totW . 'mm;">Total Qty</th>';
        $html .= '</tr></thead><tbody><tr class="grand-row">';
        $html .= '<td colspan="3" style="text-align:center;">' . $dataset['total_orders'] . ' Orders Total</td>';
        $html .= '<td class="td-amt">₹' . number_format($dataset['grand_amount'], 0) . '</td>';
        foreach ($colSlice as $prod) {
            $gt = $dataset['grand_totals'][$prod['id']] ?? ['main' => 0, 'loose' => 0];
            $gtTxt = $this->formatMainLoose($gt['main'], $gt['loose'], showZero: true);
            $html .= '<td class="td-qty">' . e($gtTxt) . '</td>';
        }
        $html .= '<td class="td-row-total">' . number_format($dataset['grand_qty']) . '</td>';
        $html .= '</tr></tbody></table></div>';

        return $html;
    }
}
