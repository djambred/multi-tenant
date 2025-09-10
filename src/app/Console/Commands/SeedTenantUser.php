<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use App\Models\Tenant;
use Stancl\Tenancy\TenantManager;
use Stancl\Tenancy\Tenancy;
use App\Models\User;

class SeedTenantUser extends Command
{
    protected $signature = 'tenant:seed-user';
    protected $description = 'Create a default test user for all tenants';

    public function handle(Tenancy $tenancy)
    {
        $tenants = Tenant::all(); // ambil semua tenant dari database

        foreach ($tenants as $tenant) {
            $tenancy->initialize($tenant); // aktifkan tenant context

            User::updateOrCreate(
                ['email' => 'test@test.com'],
                [
                    'name' => 'Test User',
                    'password' => bcrypt('test'),
                ]
            );

            $this->info("Seeded test user for tenant: " . $tenant->id);

            $tenancy->end(); // keluar dari context tenant
        }

        $this->info("✅ Done seeding all tenants.");
    }
}
