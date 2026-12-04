<?php

namespace App\Filament\Resources\Users;

use App\Filament\Resources\Users\Pages\CreateUser;
use App\Filament\Resources\Users\Pages\EditUser;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Models\Tenant;
use App\Models\User;
use BackedEnum;
use UnitEnum;
use Filament\Actions\Action;
use Filament\Actions\BulkActionGroup;
use Filament\Notifications\Notification;
use Filament\Actions\DeleteAction;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ForceDeleteBulkAction;
use Filament\Actions\RestoreBulkAction;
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
use Illuminate\Support\Facades\Hash;

class UserResource extends Resource
{
    protected static ?string $model = User::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedUsers;
    protected static string|UnitEnum|null $navigationGroup = 'Organization & Team';

    public static function getNavigationBadge(): ?string
    {
        return (string) static::getModel()::where('is_active', true)->count();
    }

    public static function getNavigationBadgeColor(): ?string
    {
        return 'info';
    }

    public static function form(Schema $schema): Schema
    {
        return $schema
            ->components([
                Select::make('tenant_id')
                    ->label('Vendor (Tenant)')
                    ->options(Tenant::pluck('name', 'id'))
                    ->searchable()
                    ->placeholder('None (Global Head Office)'),
                Select::make('role')
                    ->options([
                        'super_admin' => 'Super Admin',
                        'admin' => 'Head Office Admin',
                        'manager' => 'Booking Manager',
                        'executive' => 'Booking Executive',
                    ])
                    ->required(),
                TextInput::make('name')
                    ->label('Full Name')
                    ->required()
                    ->maxLength(120),
                TextInput::make('username')
                    ->required()
                    ->unique(ignoreRecord: true)
                    ->maxLength(60),
                TextInput::make('phone')
                    ->tel()
                    ->maxLength(20),
                TextInput::make('password')
                    ->password()
                    ->dehydrateStateUsing(fn (?string $state) => !empty($state) ? Hash::make($state) : null)
                    ->dehydrated(fn (?string $state) => !empty($state))
                    ->helperText('Optional: Users can set their own 6-digit MPIN directly in the mobile app without needing an initial password.')
                    ->placeholder('Leave blank to allow 6-digit MPIN setup in app')
                    ->maxLength(255),
                Toggle::make('must_change_password')
                    ->label('Force Password Change on First Login')
                    ->default(false),
                Toggle::make('is_active')
                    ->label('Account Active')
                    ->default(true),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('name')
                    ->label('User Name')
                    ->weight('bold')
                    ->searchable()
                    ->sortable()
                    ->description(fn (User $record) => "@{$record->username}"),
                TextColumn::make('role')
                    ->label('Role')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'super_admin' => 'danger',
                        'admin' => 'warning',
                        'manager' => 'primary',
                        'executive' => 'info',
                        default => 'gray',
                    })
                    ->formatStateUsing(fn (string $state): string => match ($state) {
                        'super_admin' => 'Super Admin',
                        'admin' => 'Head Office Admin',
                        'manager' => 'Booking Manager',
                        'executive' => 'Booking Executive',
                        default => ucfirst($state),
                    }),
                TextColumn::make('tenant.name')
                    ->label('Vendor')
                    ->placeholder('Global Admin')
                    ->badge()
                    ->color('gray')
                    ->sortable(),
                TextColumn::make('mpin')
                    ->label('6-Digit MPIN')
                    ->badge()
                    ->state(fn (User $record) => !empty($record->mpin) ? 'MPIN Active' : 'Not Set')
                    ->color(fn (string $state): string => $state === 'MPIN Active' ? 'success' : 'gray'),
                TextColumn::make('phone')
                    ->icon('heroicon-m-phone')
                    ->searchable(),
                IconColumn::make('is_active')
                    ->label('Active')
                    ->boolean(),
                TextColumn::make('last_login_at')
                    ->label('Last Seen')
                    ->dateTime('M d, H:i')
                    ->placeholder('Never')
                    ->sortable(),
            ])
            ->filters([
                SelectFilter::make('role')
                    ->options([
                        'super_admin' => 'Super Admin',
                        'admin' => 'Admin',
                        'manager' => 'Manager',
                        'executive' => 'Executive',
                    ]),
                SelectFilter::make('tenant_id')
                    ->label('Vendor')
                    ->options(Tenant::pluck('name', 'id')),
                TrashedFilter::make(),
            ])
            ->recordActions([
                Action::make('force_logout')
                    ->label('Force Logout')
                    ->icon('heroicon-o-arrow-right-on-rectangle')
                    ->color('warning')
                    ->requiresConfirmation()
                    ->modalHeading('Force Logout User')
                    ->modalDescription('This immediately signs the user out of all mobile devices.')
                    ->action(function (User $record): void {
                        $record->forceLogout();
                        Notification::make()
                            ->title("Force logged out @{$record->username}")
                            ->success()
                            ->send();
                    }),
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
            'index' => ListUsers::route('/'),
            'create' => CreateUser::route('/create'),
            'edit' => EditUser::route('/{record}/edit'),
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
