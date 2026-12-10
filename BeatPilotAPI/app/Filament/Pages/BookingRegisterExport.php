<?php

namespace App\Filament\Pages;

use App\Models\Beat;
use App\Models\Tenant;
use App\Models\User;
use App\Services\BookingRegisterExportService;
use BackedEnum;
use Carbon\Carbon;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Toggle;
use Filament\Forms\Concerns\InteractsWithForms;
use Filament\Forms\Contracts\HasForms;
use Filament\Pages\Page;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\StreamedResponse;
use UnitEnum;

class BookingRegisterExport extends Page implements HasForms
{
    use InteractsWithForms;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedDocumentArrowDown;

    protected static string|UnitEnum|null $navigationGroup = 'System & Financial Year';

    protected static ?string $navigationLabel = 'Daily Booking Register';

    protected static ?string $title = 'Export Booking Register (A4 PDF / Excel)';

    protected string $view = 'filament.pages.booking-register-export';

    public ?array $data = [];

    public function mount(): void
    {
        $tz = config('app.business_timezone', 'Asia/Kolkata');
        $today = Carbon::now($tz)->toDateString();
        $user = Auth::user();

        $this->form->fill([
            'tenant_id' => $user?->tenant_id,
            'period' => 'daily',
            'from_date' => $today,
            'to_date' => $today,
            'beat_id' => null,
            'executive_id' => null,
            'format' => 'pdf',
            'page_mode' => 'auto_pack',
            'include_zero_items' => true,
        ]);
    }

    public function form(Schema $schema): Schema
    {
        $user = Auth::user();
        $isSuperAdmin = $user && $user->isSuperAdmin();

        return $schema
            ->statePath('data')
            ->components([
                Select::make('tenant_id')
                    ->label('Vendor (Tenant)')
                    ->options(fn () => Tenant::pluck('name', 'id'))
                    ->searchable()
                    ->visible($isSuperAdmin)
                    ->required($isSuperAdmin)
                    ->live(),
                Select::make('period')
                    ->label('Report Period')
                    ->options([
                        'daily' => 'Daily (Single Day)',
                        'weekly' => 'Weekly (7 Days Day-by-Day)',
                        'monthly' => 'Monthly (Month Day-by-Day)',
                        'custom' => 'Custom Date Range',
                    ])
                    ->default('daily')
                    ->required()
                    ->live()
                    ->afterStateUpdated(function (?string $state, callable $set) {
                        $tz = config('app.business_timezone', 'Asia/Kolkata');
                        $now = Carbon::now($tz);
                        if ($state === 'daily') {
                            $set('from_date', $now->toDateString());
                            $set('to_date', $now->toDateString());
                        } elseif ($state === 'weekly') {
                            $set('from_date', $now->copy()->subDays(6)->toDateString());
                            $set('to_date', $now->toDateString());
                        } elseif ($state === 'monthly') {
                            $set('from_date', $now->copy()->startOfMonth()->toDateString());
                            $set('to_date', $now->toDateString());
                        }
                    }),
                DatePicker::make('from_date')
                    ->label('From Date')
                    ->required(),
                DatePicker::make('to_date')
                    ->label('To Date')
                    ->required(),
                Select::make('beat_id')
                    ->label('Beat (Optional)')
                    ->placeholder('All Beats')
                    ->options(function (callable $get) use ($user) {
                        $tid = $get('tenant_id') ?: $user?->tenant_id;
                        return Beat::withoutTenantScope()
                            ->when($tid, fn ($q) => $q->where('tenant_id', $tid))
                            ->orderBy('name')
                            ->pluck('name', 'id');
                    })
                    ->searchable(),
                Select::make('executive_id')
                    ->label('Executive (Optional)')
                    ->placeholder('All Executives')
                    ->options(function (callable $get) use ($user) {
                        $tid = $get('tenant_id') ?: $user?->tenant_id;
                        return User::withoutTenantScope()
                            ->where('role', 'executive')
                            ->when($tid, fn ($q) => $q->where('tenant_id', $tid))
                            ->orderBy('name')
                            ->pluck('name', 'id');
                    })
                    ->searchable(),
                Select::make('format')
                    ->label('Export File Format')
                    ->options([
                        'pdf' => 'A4 Landscape Print PDF (.pdf)',
                        'xlsx' => 'Excel Matrix Spreadsheet (.xlsx)',
                    ])
                    ->default('pdf')
                    ->required()
                    ->live(),
                Select::make('page_mode')
                    ->label('PDF Day Layout')
                    ->options([
                        'auto_pack' => 'Auto-Pack Multiple Light Days Per A4 Page (Recommended)',
                        'one_per_page' => 'Strict 1 Day Per Page',
                    ])
                    ->default('auto_pack')
                    ->visible(fn (callable $get) => ($get('format') ?? 'pdf') === 'pdf'),
                Toggle::make('include_zero_items')
                    ->label('Include All Catalog Products (Recommended for 22–25 SKU Register)')
                    ->default(true),
            ]);
    }

    public function downloadRegister(BookingRegisterExportService $exportService): StreamedResponse
    {
        $state = $this->form->getState();
        $user = Auth::user();

        $tenantId = $user && $user->isSuperAdmin()
            ? ($state['tenant_id'] ?? $user->tenant_id)
            : $user?->tenant_id;

        $format = in_array($state['format'] ?? 'pdf', ['pdf', 'xlsx'], true)
            ? $state['format']
            : 'pdf';

        $filters = [
            'tenant_id' => $tenantId,
            'period' => $state['period'] ?? 'daily',
            'from_date' => $state['from_date'],
            'to_date' => $state['to_date'],
            'beat_id' => $state['beat_id'] ?: null,
            'executive_id' => $state['executive_id'] ?: null,
            'include_zero_items' => (bool) ($state['include_zero_items'] ?? true),
        ];

        $dataset = $exportService->buildDataset($filters);

        $tmpDir = storage_path('app/exports');
        if (!file_exists($tmpDir)) {
            mkdir($tmpDir, 0755, true);
        }
        $fileName = 'beatpilot_register_' . ($state['period'] ?? 'daily') . '_' . ($state['from_date'] ?? date('Y-m-d')) . '.' . $format;
        $tempPath = $tmpDir . '/filament_' . Str::uuid() . '.' . $format;

        if ($format === 'pdf') {
            $exportService->renderPdf($dataset, $tempPath, $state['page_mode'] ?? 'auto_pack');
        } else {
            $exportService->renderXlsx($dataset, $tempPath);
        }

        $mime = $format === 'pdf'
            ? 'application/pdf'
            : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

        return response()->streamDownload(function () use ($tempPath) {
            readfile($tempPath);
            @unlink($tempPath);
        }, $fileName, [
            'Content-Type' => $mime,
        ]);
    }
}
