<?php

namespace App\Filament\Resources\FyDatabases;

use App\Filament\Resources\FyDatabases\Pages\CreateFyDatabase;
use App\Filament\Resources\FyDatabases\Pages\EditFyDatabase;
use App\Filament\Resources\FyDatabases\Pages\ListFyDatabases;
use App\Models\FyDatabase;
use BackedEnum;
use UnitEnum;
use Filament\Actions\Action;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class FyDatabaseResource extends Resource
{
    protected static ?string $model = FyDatabase::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCircleStack;
    protected static string|UnitEnum|null $navigationGroup = 'System & Financial Year';
    protected static ?string $modelLabel = 'Financial Year Database';
    protected static ?string $pluralModelLabel = 'Financial Year Databases';

    public static function getNavigationBadge(): ?string
    {
        $open = static::getModel()::where('status', 'open')->first();
        return $open?->fy_code;
    }

    public static function getNavigationBadgeColor(): ?string
    {
        return 'success';
    }

    public static function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('fy_code')
                    ->label('FY Code')
                    ->placeholder('e.g. 2026-27')
                    ->required()
                    ->maxLength(7),
                TextInput::make('db_key')
                    ->label('Database Key')
                    ->placeholder('e.g. fy_2026_27')
                    ->required()
                    ->maxLength(40),
                TextInput::make('db_name')
                    ->label('MySQL Database Name')
                    ->placeholder('e.g. beatpilot_fy_2026_27')
                    ->required()
                    ->maxLength(64),
                DatePicker::make('start_date')
                    ->required(),
                DatePicker::make('end_date')
                    ->required(),
                Select::make('status')
                    ->options([
                        'open' => 'Open (Accepting Bookings)',
                        'readonly' => 'Read Only (Auditing)',
                        'closed' => 'Closed (Archived)',
                    ])
                    ->default('open')
                    ->required(),
                TextInput::make('size_mb')
                    ->numeric()
                    ->suffix('MB')
                    ->disabled(),
                DateTimePicker::make('last_archived_at')
                    ->disabled(),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('fy_code')
                    ->label('Financial Year')
                    ->weight('bold')
                    ->searchable()
                    ->sortable(),
                TextColumn::make('db_name')
                    ->label('MySQL Database')
                    ->badge()
                    ->color('gray')
                    ->searchable(),
                TextColumn::make('start_date')
                    ->label('Start')
                    ->date('M d, Y')
                    ->sortable(),
                TextColumn::make('end_date')
                    ->label('End')
                    ->date('M d, Y')
                    ->sortable(),
                TextColumn::make('status')
                    ->label('Operational Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'open' => 'success',
                        'readonly' => 'warning',
                        'closed' => 'danger',
                        default => 'gray',
                    })
                    ->formatStateUsing(fn (string $state): string => match ($state) {
                        'open' => 'Open (Active)',
                        'readonly' => 'Read Only',
                        'closed' => 'Closed (Archived)',
                        default => ucfirst($state),
                    }),
                TextColumn::make('size_mb')
                    ->label('Storage Size')
                    ->numeric(2)
                    ->suffix(' MB')
                    ->alignEnd(),
            ])
            ->recordActions([
                EditAction::make(),
                Action::make('migrate')
                    ->label('Run Migrations')
                    ->icon('heroicon-o-arrow-path')
                    ->color('warning')
                    ->requiresConfirmation()
                    ->action(function (FyDatabase $record) {
                        \Illuminate\Support\Facades\Artisan::call('migrate', [
                            '--database' => 'fy',
                            '--path' => 'database/migrations/fy',
                            '--force' => true,
                        ]);
                    }),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                ]),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListFyDatabases::route('/'),
            'create' => CreateFyDatabase::route('/create'),
            'edit' => EditFyDatabase::route('/{record}/edit'),
        ];
    }

    public static function getRecordRouteKeyName(): string
    {
        return 'id';
    }
}
