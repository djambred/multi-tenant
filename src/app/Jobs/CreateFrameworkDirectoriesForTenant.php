<?php

namespace App\Jobs;

use App\Models\Tenant;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Bus\Dispatchable;
use Illuminate\Queue\InteractsWithQueue;
use Illuminate\Queue\SerializesModels;

class CreateFrameworkDirectoriesForTenant implements ShouldQueue
{
    use Dispatchable, InteractsWithQueue, Queueable, SerializesModels;

    protected $tenant;

    public function __construct(Tenant $tenant)
    {
        $this->tenant = $tenant;
    }

    public function handle()
    {
        $this->tenant->run(function ($tenant) {
            $storagePath = storage_path();
            $suffixBase = config('tenancy.filesystem.suffix_base');

            // Pastikan folder base ada
            if (!is_dir(public_path($suffixBase))) {
                @mkdir(public_path($suffixBase), 0777, true);
            }

            // Pastikan storage subdir ada
            if (!is_dir("{$storagePath}/app/public")) {
                @mkdir("{$storagePath}/app/public", 0777, true);
            }

            if (!is_dir("{$storagePath}/framework/cache")) {
                @mkdir("{$storagePath}/framework/cache", 0777, true);
            }

            $link   = public_path("{$suffixBase}{$tenant->id}");
            $target = "{$storagePath}/app/public";

            // Hapus link lama kalau ada
            if (is_link($link) || file_exists($link)) {
                @unlink($link);
            }

            // Coba bikin symlink, kalau gagal fallback ke copy
            if (!@symlink($target, $link)) {
                exec("cp -r {$target} {$link}");
            }
        });
    }
}
