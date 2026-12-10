<?php

namespace App\Filament\Resources\Parties;

use App\Filament\Resources\Parties\Pages\CreateParty;
use App\Filament\Resources\Parties\Pages\EditParty;
use App\Filament\Resources\Parties\Pages\ListParties;
use App\Models\Area;
use App\Models\Beat;
use App\Models\Party;
use App\Models\Tenant;
use BackedEnum;
use UnitEnum;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ForceDeleteBulkAction;
use Filament\Actions\RestoreBulkAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TrashedFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\SoftDeletingScope;

class PartyResource extends Resource
{
    protected static ?string $model = Party::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBuildingStorefront;
    protected static string|UnitEnum|null $navigationGroup = 'Master Catalog';
    protected static ?string $modelLabel = 'Shop / Party';
    protected static ?string $pluralModelLabel = 'Shops & Parties';

    public static function getNavigationBadge(): ?string
    {
        return (string) static::getModel()::where('is_active', true)->count();
    }

    public static function getNavigationBadgeColor(): ?string
    {
        return 'primary';
    }

    public static function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                Select::make('tenant_id')
                    ->label('Vendor (Tenant)')
                    ->options(Tenant::pluck('name', 'id'))
                    ->searchable()
                    ->reactive()
                    ->required(),
                Select::make('beat_id')
                    ->label('Beat')
                    ->options(fn (callable $get) => Beat::when($get('tenant_id'), fn ($q, $tid) => $q->where('tenant_id', $tid))->pluck('name', 'id'))
                    ->searchable()
                    ->reactive()
                    ->required(),
                Select::make('area_id')
                    ->label('Area (Optional)')
                    ->options(fn (callable $get) => Area::when($get('beat_id'), fn ($q, $bid) => $q->where('beat_id', $bid))->pluck('name', 'id'))
                    ->searchable()
                    ->nullable(),
                TextInput::make('name')
                    ->label('Shop / Party Name')
                    ->required()
                    ->maxLength(150),
                TextInput::make('owner_name')
                    ->label('Owner / Contact Person')
                    ->maxLength(120),
                TextInput::make('phone')
                    ->tel()
                    ->maxLength(20),
                Textarea::make('address')
                    ->rows(2),
                Textarea::make('notes')
                    ->rows(2),
                Toggle::make('is_active')
                    ->label('Active for Bookings')
                    ->default(true),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')
                    ->label('Shop / Retailer')
                    ->weight('bold')
                    ->searchable()
                    ->sortable()
                    ->description(fn (Party $record) => $record->owner_name ? "Contact: {$record->owner_name}" : null),
                TextColumn::make('phone')
                    ->icon('heroicon-m-phone')
                    ->searchable(),
                TextColumn::make('beat.name')
                    ->label('Beat')
                    ->badge()
                    ->color('gray')
                    ->sortable(),
                TextColumn::make('area.name')
                    ->label('Area')
                    ->badge()
                    ->color('info')
                    ->sortable(),
                IconColumn::make('is_active')
                    ->label('Active')
                    ->boolean(),
            ])
            ->filters([
                SelectFilter::make('beat_id')
                    ->label('Beat')
                    ->options(Beat::pluck('name', 'id')),
                TrashedFilter::make(),
            ])
            ->recordActions([
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                    ForceDeleteBulkAction::make(),
                    RestoreBulkAction::make(),
                ]),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListParties::route('/'),
            'create' => CreateParty::route('/create'),
            'edit' => EditParty::route('/{record}/edit'),
        ];
    }

    public static function getRecordRouteKeyName(): string
    {
        return 'id';
    }

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()
            ->withoutGlobalScopes([
                SoftDeletingScope::class,
            ]);
    }
}
