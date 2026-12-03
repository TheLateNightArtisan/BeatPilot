<?php

namespace App\Filament\Widgets;

use App\Models\Booking;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Filament\Widgets\TableWidget as BaseWidget;

class RecentBookingsWidget extends BaseWidget
{
    protected static ?int $sort = 2;
    protected int | string | array $columnSpan = 'full';

    public function table(Table $table): Table
    {
        return $table
            ->heading('Recent Field Bookings')
            ->description('Live audit feed of the latest recorded field orders in the active financial year')
            ->query(
                Booking::query()
                    ->where('status', '!=', 'cancelled')
                    ->latest('created_at')
                    ->limit(6)
            )
            ->columns([
                TextColumn::make('booking_no')
                    ->label('Booking #')
                    ->searchable()
                    ->sortable()
                    ->weight('bold')
                    ->copyable()
                    ->copyMessage('Booking number copied')
                    ->description(fn (Booking $record) => $record->booking_date ? $record->booking_date->format('M d, Y') : null),

                TextColumn::make('party_name')
                    ->label('Customer / Retailer')
                    ->searchable()
                    ->sortable()
                    ->weight('medium')
                    ->description(fn (Booking $record) => $record->area_name ? "Area: {$record->area_name}" : null),

                TextColumn::make('beat_name')
                    ->label('Route / Beat')
                    ->badge()
                    ->color('gray'),

                TextColumn::make('item_count')
                    ->label('Lines')
                    ->alignCenter()
                    ->badge()
                    ->color('info'),

                TextColumn::make('total_qty')
                    ->label('Total Units')
                    ->alignEnd()
                    ->weight('bold'),

                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'active' => 'success',
                        'synced' => 'success',
                        'cancelled' => 'gray',
                        'pending' => 'warning',
                        'conflict' => 'danger',
                        default => 'info',
                    })
                    ->formatStateUsing(fn (string $state): string => match ($state) {
                        'active' => 'Active / Confirmed',
                        'synced' => 'Synced',
                        'cancelled' => 'Cancelled',
                        'pending' => 'Pending Sync',
                        'conflict' => 'Conflict',
                        default => ucfirst($state),
                    }),

                TextColumn::make('created_at')
                    ->label('Timestamp')
                    ->dateTime('H:i:s')
                    ->sortable(),
            ])
            ->paginated(false);
    }
}
