<?php

namespace App\Filament\Resources\Products;

use App\Filament\Resources\Products\Pages\CreateProduct;
use App\Filament\Resources\Products\Pages\EditProduct;
use App\Filament\Resources\Products\Pages\ListProducts;
use App\Models\Product;
use App\Models\Tenant;
use BackedEnum;
use UnitEnum;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ForceDeleteBulkAction;
use Filament\Actions\RestoreBulkAction;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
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

class ProductResource extends Resource
{
    protected static ?string $model = Product::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedShoppingBag;
    protected static string|UnitEnum|null $navigationGroup = 'Master Catalog';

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
                    ->required(),
                TextInput::make('name')
                    ->label('Product Name')
                    ->required()
                    ->maxLength(150)
                    ->disabled(fn (?Product $record) => (bool) $record?->has_bookings)
                    ->helperText(fn (?Product $record) => $record?->has_bookings ? '🔒 Permanently locked: this product has recorded bookings in the financial year database and cannot be renamed.' : 'Standard commercial product name.'),
                TextInput::make('short_name')
                    ->label('Short Print Label (Optional)')
                    ->placeholder('e.g. Yellow Pow 500g')
                    ->maxLength(40)
                    ->helperText('Optional compact column header used on A4 Landscape exports (defaults to full Product Name).'),
                TextInput::make('unit')
                    ->label('Primary Packaging Unit (UoM)')
                    ->placeholder('e.g. Bag, Box, Case, Carton, Tin, Pcs')
                    ->default('Bag')
                    ->required()
                    ->maxLength(20),
                TextInput::make('pack_size')
                    ->label('Pack Size (Single pieces/nos in 1 Unit)')
                    ->numeric()
                    ->default(1)
                    ->minValue(1)
                    ->required()
                    ->helperText('Number of single items/pieces contained in 1 Bag/Box (e.g. 48, 56, 90). Used for loose quantity bookings like .24.'),
                TextInput::make('secondary_unit')
                    ->label('Secondary Unit (Loose item unit)')
                    ->default('Nos')
                    ->placeholder('e.g. Nos, Pcs, Units')
                    ->maxLength(20),
                TextInput::make('sort_order')
                    ->numeric()
                    ->default(0),
                Toggle::make('is_active')
                    ->label('Active for Field Bookings')
                    ->default(true),
                Toggle::make('has_bookings')
                    ->label('Has Existing Bookings (Locked)')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('first_booked_at')
                    ->disabled()
                    ->dehydrated(false),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('tenant.name')
                    ->label('Vendor')
                    ->badge()
                    ->color('primary')
                    ->searchable()
                    ->sortable(),
                TextColumn::make('name')
                    ->label('Product')
                    ->searchable()
                    ->sortable()
                    ->weight('bold')
                    ->description(fn (Product $record) => $record->has_bookings ? '🔒 Locked (has bookings)' : null),
                TextColumn::make('unit')
                    ->label('Packaging Unit')
                    ->badge()
                    ->color('gray')
                    ->searchable(),
                TextColumn::make('pack_size')
                    ->label('Pack Size')
                    ->formatStateUsing(fn ($state, Product $record) => ($state > 1) ? "1 {$record->unit} = {$state} " . ($record->secondary_unit ?? 'Nos') : "1 {$record->unit}")
                    ->badge()
                    ->color(fn ($state) => $state > 1 ? 'info' : 'gray'),
                TextColumn::make('sort_order')
                    ->label('Order')
                    ->numeric()
                    ->sortable()
                    ->alignCenter(),
                IconColumn::make('has_bookings')
                    ->label('Lock Status')
                    ->boolean()
                    ->trueIcon('heroicon-s-lock-closed')
                    ->falseIcon('heroicon-o-lock-open')
                    ->trueColor('warning')
                    ->falseColor('gray'),
                IconColumn::make('is_active')
                    ->label('Active')
                    ->boolean(),
                TextColumn::make('first_booked_at')
                    ->label('First Booked')
                    ->dateTime('M d, Y H:i')
                    ->sortable()
                    ->placeholder('Never'),
                TextColumn::make('updated_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                SelectFilter::make('tenant_id')
                    ->label('Vendor')
                    ->options(Tenant::pluck('name', 'id')),
                TrashedFilter::make(),
            ])
            ->recordActions([
                EditAction::make(),
                DeleteAction::make()
                    ->hidden(fn (Product $record) => (bool) $record->has_bookings),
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
            'index' => ListProducts::route('/'),
            'create' => CreateProduct::route('/create'),
            'edit' => EditProduct::route('/{record}/edit'),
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
