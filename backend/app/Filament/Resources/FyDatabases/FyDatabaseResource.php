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
use Illuminate\Support\Facades\Artisan;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\BadgeColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class FyDatabaseResource extends Resource
{
    protected static ?string $model = FyDatabase::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCircleStack;
    protected static string|UnitEnum|null $navigationGroup = 'System & FY';
    protected static ?string $modelLabel = 'Financial Year Database';
    protected static ?string $pluralModelLabel = 'Financial Year Databases';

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
                    ->placeholder('e.g. beatbook_fy_2026_27')
                    ->required()
                    ->maxLength(64),
                DatePicker::make('start_date')
                    ->required(),
                DatePicker::make('end_date')
                    ->required(),
                Select::make('status')
                    ->options([
                        'upcoming' => 'Upcoming (Read-only setup)',
                        'open' => 'Open (Current FY - Writable)',
                        'grace' => 'Grace (Closing 30-day window)',
                        'readonly' => 'Read-only (Closed)',
                        'archived' => 'Archived',
                    ])
                    ->default('open')
                    ->required(),
                DateTimePicker::make('writable_until')
                    ->label('Writable Until (Grace Deadline)'),
                TextInput::make('approx_size_mb')
                    ->numeric()
                    ->label('Approx Size (MB)')
                    ->disabled(),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('fy_code')
                    ->label('FY Code')
                    ->sortable()
                    ->searchable(),
                TextColumn::make('db_key')
                    ->label('Key')
                    ->searchable(),
                TextColumn::make('db_name')
                    ->label('Database')
                    ->searchable(),
                TextColumn::make('start_date')
                    ->date()
                    ->sortable(),
                TextColumn::make('end_date')
                    ->date()
                    ->sortable(),
                TextColumn::make('status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'open' => 'success',
                        'grace' => 'warning',
                        'upcoming' => 'info',
                        'readonly' => 'gray',
                        'archived' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('writable_until')
                    ->dateTime(),
            ])
            ->recordActions([
                Action::make('setGrace')
                    ->label('Enter Grace')
                    ->icon(Heroicon::OutlinedClock)
                    ->color('warning')
                    ->visible(fn (FyDatabase $record): bool => $record->status === 'open')
                    ->form([
                        DateTimePicker::make('writable_until')
                            ->label('Grace Period Deadline')
                            ->default(now()->addDays(30))
                            ->required(),
                    ])
                    ->action(function (FyDatabase $record, array $data): void {
                        $record->update([
                            'status' => 'grace',
                            'writable_until' => $data['writable_until'],
                        ]);
                    }),
                Action::make('closeFy')
                    ->label('Close FY')
                    ->icon(Heroicon::OutlinedLockClosed)
                    ->color('danger')
                    ->requiresConfirmation()
                    ->modalHeading('Close Financial Year')
                    ->modalDescription('This will run the final reconciliation, snapshot metrics, and permanently set this database to READONLY. Are you sure?')
                    ->visible(fn (FyDatabase $record): bool => in_array($record->status, ['open', 'grace'], true))
                    ->action(function (FyDatabase $record): void {
                        Artisan::call('beatbook:fy:close', [
                            'fy_code' => $record->fy_code,
                            '--force' => true,
                        ]);
                    }),
                EditAction::make(),
                DeleteAction::make(),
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
}
