<?php

namespace App\Providers\Filament;

use Filament\Http\Middleware\Authenticate;
use Filament\Http\Middleware\AuthenticateSession;
use Filament\Http\Middleware\DisableBladeIconComponents;
use Filament\Http\Middleware\DispatchServingFilamentEvent;
use Filament\Navigation\NavigationGroup;
use Filament\Pages\Dashboard;
use Filament\Panel;
use Filament\PanelProvider;
use Filament\Support\Colors\Color;
use Filament\Support\Icons\Heroicon;
use Illuminate\Cookie\Middleware\AddQueuedCookiesToResponse;
use Illuminate\Cookie\Middleware\EncryptCookies;
use Illuminate\Foundation\Http\Middleware\PreventRequestForgery;
use Illuminate\Routing\Middleware\SubstituteBindings;
use Illuminate\Session\Middleware\StartSession;
use Illuminate\View\Middleware\ShareErrorsFromSession;

class AdminPanelProvider extends PanelProvider
{
    public function panel(Panel $panel): Panel
    {
        return $panel
            ->default()
            ->id('admin')
            ->path('admin')
            ->login(\App\Filament\Pages\Auth\Login::class)
            ->profile(\App\Filament\Pages\Auth\EditProfile::class)
            ->brandName('BeatPilot')
            ->brandLogo(fn () => asset('images/beatpilot_logo.png'))
            ->darkModeBrandLogo(fn () => asset('images/beatpilot_logo_dark.png'))
            ->brandLogoHeight('2.4rem')
            ->font('Montserrat')
            ->colors([
                'primary' => Color::hex('#0A2D6B'),   // Deep Blue
                'secondary' => Color::hex('#FF8C00'), // Primary Orange
                'info' => Color::hex('#1546B0'),      // Royal Blue
                'warning' => Color::hex('#FFC107'),   // Accent Yellow
                'gray' => Color::Slate,
                'success' => Color::hex('#16A34A'),
                'danger' => Color::hex('#DC2626'),
            ])
            ->sidebarCollapsibleOnDesktop()
            ->navigationGroups([
                NavigationGroup::make('Master Catalog')
                    ->icon(Heroicon::OutlinedBuildingStorefront)
                    ->collapsible(),
                NavigationGroup::make('Organization & Team')
                    ->icon(Heroicon::OutlinedUsers)
                    ->collapsible(),
                NavigationGroup::make('System & Financial Year')
                    ->icon(Heroicon::OutlinedCircleStack)
                    ->collapsible(),
            ])
            ->discoverResources(in: app_path('Filament/Resources'), for: 'App\Filament\Resources')
            ->discoverPages(in: app_path('Filament/Pages'), for: 'App\Filament\Pages')
            ->pages([
                Dashboard::class,
            ])
            ->discoverWidgets(in: app_path('Filament/Widgets'), for: 'App\Filament\Widgets')
            ->widgets([
                \App\Filament\Widgets\StatsOverviewWidget::class,
                \App\Filament\Widgets\RecentBookingsWidget::class,
            ])
            ->middleware([
                EncryptCookies::class,
                AddQueuedCookiesToResponse::class,
                StartSession::class,
                AuthenticateSession::class,
                ShareErrorsFromSession::class,
                PreventRequestForgery::class,
                SubstituteBindings::class,
                DisableBladeIconComponents::class,
                DispatchServingFilamentEvent::class,
            ])
            ->authMiddleware([
                Authenticate::class,
                \App\Http\Middleware\EnforcePasswordChange::class,
            ]);
    }
}
