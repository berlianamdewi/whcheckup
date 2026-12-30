<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('daily_reports', function (Blueprint $t) {
            $t->text('why')->nullable();
            $t->text('what')->nullable();
            $t->text('happened')->nullable();
        });

        $rename = [
            'Man power: absensi' => 'Manpower: absensi / kurang orang',
            'Man power: anak magang/harian baru' => 'Manpower: anak magang / harian baru',
            'Breakdown' => 'Sistem & peralatan: breakdown',
            'Lain-lain' => 'Lainnya',
        ];
        foreach ($rename as $old => $new) {
            DB::table('reason_categories')->where('name', $old)->update(['name' => $new]);
        }
        foreach ([...array_values($rename), 'Proses & antrean', 'Material & stok'] as $name) {
            DB::table('reason_categories')->updateOrInsert(['name' => $name]);
        }
    }

    public function down(): void
    {
        Schema::table('daily_reports', fn (Blueprint $t) => $t->dropColumn(['why', 'what', 'happened']));
    }
};
