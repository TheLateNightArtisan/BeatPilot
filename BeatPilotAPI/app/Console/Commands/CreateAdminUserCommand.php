<?php

namespace App\Console\Commands;

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class CreateAdminUserCommand extends Command
{
    protected $signature = 'beatpilot:create-admin
                            {--username= : The admin username}
                            {--name= : The admin full name}
                            {--password= : The admin password}
                            {--mpin= : 6-digit MPIN for instant mobile login}
                            {--role= : User role (super_admin or admin)}
                            {--tenant-id= : Optional Tenant ID to associate with}';

    protected $aliases = ['beatbook:create-admin'];

    protected $description = 'Securely create an Administrator / Super Admin account for web portal and mobile app access';

    public function handle(): int
    {
        $this->info("=== BeatPilot Administrator Account Creator ===");

        $username = $this->option('username') ?: $this->ask('Enter Administrator Username', 'admin');
        $name = $this->option('name') ?: $this->ask('Enter Administrator Full Name', 'System Administrator');
        $role = $this->option('role') ?: $this->choice('Select Account Role', ['super_admin', 'admin'], 0);
        $password = $this->option('password') ?: $this->secret('Enter Administrator Password (hidden input)');

        if (empty($password)) {
            $this->error('Password cannot be empty!');
            return self::FAILURE;
        }

        $mpin = $this->option('mpin');
        if (empty($mpin)) {
            $mpinInput = $this->ask('Enter 6-digit MPIN for instant mobile login (optional, press Enter to skip)');
            if (!empty($mpinInput) && preg_match('/^\d{6}$/', trim($mpinInput))) {
                $mpin = trim($mpinInput);
            }
        }

        // Resolve Tenant
        $tenantId = $this->option('tenant-id');
        if (empty($tenantId)) {
            $firstTenant = Tenant::where('status', 'active')->first();
            if ($firstTenant) {
                $tenantId = $firstTenant->id;
            }
        }

        $existing = User::where('username', $username)->first();
        if ($existing) {
            if (!$this->confirm("User [{$username}] already exists. Overwrite password and elevate permissions?", false)) {
                $this->warn('Aborted.');
                return self::FAILURE;
            }

            $updateData = [
                'name' => $name,
                'role' => $role,
                'password' => Hash::make($password),
                'is_active' => true,
                'must_change_password' => false,
            ];

            if (!empty($tenantId) && empty($existing->tenant_id)) {
                $updateData['tenant_id'] = $tenantId;
            }

            if (!empty($mpin)) {
                $updateData['mpin'] = Hash::make($mpin);
            }

            $existing->update($updateData);

            $this->info("✓ User [{$username}] successfully updated as [{$role}].");
            return self::SUCCESS;
        }

        $user = User::create([
            'id' => (string) Str::uuid(),
            'tenant_id' => $tenantId,
            'username' => $username,
            'name' => $name,
            'role' => $role,
            'password' => Hash::make($password),
            'mpin' => !empty($mpin) ? Hash::make($mpin) : null,
            'is_active' => true,
            'must_change_password' => false,
        ]);

        $this->newLine();
        $this->info("=====================================================");
        $this->info("✓ Administrator [{$user->username}] created successfully!");
        $this->info("  • Role: {$user->role}");
        $this->info("  • Name: {$user->name}");
        if ($user->tenant) {
            $this->info("  • Organization/Vendor: {$user->tenant->name} ({$user->tenant->code})");
        }
        if (!empty($mpin)) {
            $this->info("  • Mobile Quick MPIN: Configured");
        }
        $this->info("=====================================================");
        $this->info("Access Channels:");
        $this->line(" 1. Web Administration Portal: /admin");
        $this->line(" 2. Mobile App: Log in with username [{$user->username}] + password" . (!empty($mpin) ? " or 6-digit MPIN" : ""));
        $this->newLine();

        return self::SUCCESS;
    }
}
