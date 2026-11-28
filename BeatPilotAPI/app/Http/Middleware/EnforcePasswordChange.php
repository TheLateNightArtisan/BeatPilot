<?php

namespace App\Http\Middleware;

use Closure;
use Filament\Facades\Filament;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnforcePasswordChange
{
    /**
     * Handle an incoming request.
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = Filament::auth()->user() ?? $request->user();

        if ($user && (bool) $user->must_change_password) {
            // Allow profile edit page, logout, and livewire requests
            if (
                !$request->is('admin/profile*') &&
                !$request->is('admin/logout*') &&
                !$request->is('livewire/*')
            ) {
                return redirect()->to(Filament::getProfileUrl() ?? url('/admin/profile'));
            }
        }

        return $next($request);
    }
}
