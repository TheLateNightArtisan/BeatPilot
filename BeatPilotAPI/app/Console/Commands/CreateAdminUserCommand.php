<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class CreateAdminUserCommand extends Command
{
    protected $signature = 'beatpilot:create-admin
                            {--username= : The admin username}
                            {--name= : The admin full name}
                            {--password= : The admin password}';

    protected $aliases = ['beatbook:create-admin'];

    protected $description = 'Securely create a Super Administrator account for developer/owner access';

    public function handle(): int
    {
        $this->info("=== BeatPilot Super Admin Account Creator ===");

        $username = $this->option('username') ?: $this->ask('Enter Administrator Username', 'developer');
        $name = $this->option('name') ?: $this->ask('Enter Administrator Full Name', 'System Developer');
        $password = $this->option('password') ?: $this->secret('Enter Administrator Password (hidden input)');

        if (empty($password)) {
            $this->error('Password cannot be empty!');
            return self::FAILURE;
        }

        $existing = User::where('username', $username)->first();
        if ($existing) {
            if (!$this->confirm("User [{$username}] already exists. Overwrite password and elevate to super_admin?", false)) {
                $this->warn('Aborted.');
                return self::FAILURE;
            }

            $existing->update([
                'name' => $name,
                'role' => 'super_admin',
                'password' => Hash::make($password),
                'is_active' => true,
                'must_change_password' => false,
            ]);

            $this->info("User [{$username}] successfully updated as Super Administrator.");
            return self::SUCCESS;
        }

        $user = User::create([
            'id' => (string) Str::uuid(),
            'username' => $username,
            'name' => $name,
            'role' => 'super_admin',
            'password' => Hash::make($password),
            'is_active' => true,
            'must_change_password' => false,
        ]);

        $this->info("✓ Super Administrator [{$user->username}] created successfully!");
        $this->info("You can now log into the web admin portal at: /admin");

        return self::SUCCESS;
    }
}
