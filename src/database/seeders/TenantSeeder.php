<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use App\Models\Tenant;
use Stancl\Tenancy\Database\Models\Domain;

class TenantSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        // Tenant utama
        $tenant = Tenant::firstOrCreate(
            ['id' => 'tenant1'],
            ['name' => 'Main Tenant']
        );

        Domain::firstOrCreate([
            'domain' => 'surat.test',
            'tenant_id' => $tenant->id,
        ]);

        // Contoh tenant fakultas
        $tenantFasilkom = Tenant::firstOrCreate(
            ['id' => 'tenant2'],
            ['name' => 'Fasilkom']
        );

        Domain::firstOrCreate([
            'domain' => 'fasilkom.surat.test',
            'tenant_id' => $tenantFasilkom->id,
        ]);
    }
}
