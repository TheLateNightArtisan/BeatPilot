<?php

namespace App\Console\Commands;

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Console\Command;

class ForceLogoutCommand extends Command
{
    protected $signature = 'beatpilot:force-logout
                            {--all : Revoke all active mobile API sessions across all tenants and users}
                            {--tenant= : Revoke sessions for a specific tenant ID or code}
                            {--username= : Revoke sessions for a specific username}';

    protected $description = 'Force logout mobile users by revoking personal access tokens and stamping force_logout_at';

    public function handle(): int
    {
        if ($username = $this->option('username')) {
            $user = User::withoutTenantScope()->where('username', $username)->first();
            if (!$user) {
                $this->error("User [{$username}] not found.");
                return self::FAILURE;
            }
            $user->forceLogout();
            $this->info("Force logged out user [{$username}].");
            return self::SUCCESS;
        }

        if ($tenantRef = $this->option('tenant')) {
            $tenant = Tenant::where('id', $tenantRef)->orWhere('code', $tenantRef)->first();
            if (!$tenant) {
                $this->error("Tenant [{$tenantRef}] not found.");
                return self::FAILURE;
            }
            $count = $tenant->forceLogoutAllUsers();
            $this->info("Force logged out tenant [{$tenant->name}] ({$count} active token(s) revoked).");
            return self::SUCCESS;
        }

        if ($this->option('all')) {
            $total = 0;
            foreach (Tenant::all() as $tenant) {
                $total += $tenant->forceLogoutAllUsers();
            }
            foreach (User::withoutTenantScope()->whereNull('tenant_id')->get() as $u) {
                $total += $u->tokens()->count();
                $u->forceLogout();
            }
            $this->info("Force logged out all users ({$total} token(s) revoked).");
            return self::SUCCESS;
        }

        $this->warn('Specify --all, --tenant=<id|code>, or --username=<username>.');
        return self::FAILURE;
    }
}
