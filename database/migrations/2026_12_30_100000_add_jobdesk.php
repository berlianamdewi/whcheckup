<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('activities', fn (Blueprint $t) => $t->boolean('active')->default(true));
        Schema::table('reason_categories', fn (Blueprint $t) => $t->string('category')->nullable());
        Schema::create('activity_user', function (Blueprint $t) {
            $t->foreignId('user_id')->constrained()->cascadeOnDelete();
            $t->foreignId('activity_id')->constrained();
            $t->primary(['user_id', 'activity_id']);
        });

        $list = [
            'Manusia' => 'Absensi (cuti, izin, sakit, alpa);MP belum hafal lokasi/zona warehouse;MP kelelahan jalan jauh (mapping sequence);MP kelelahan karena overtime sebagai tim pengganti;MP tidak overtime mengimbangi overtime tim pick-pack;MP pengganti tidak tersedia di shift yang kekurang MP;MP harian pengganti tidak hadir;Salah qty replenish;Sering salah ambil;MP masih ramp up',
            'Material/Stok' => 'Barang tercampur di 1 lokasi active;Barang picking tidak lengkap (assignment not fulfill);Barang rusak dari vendor;Satu peti SKU campur;Barang kosong;Barang re-pack;Qty fisik ≠ sistem;SKU mirip (tertukar SKU);SKU receh;Stock system ≠ fisik',
            'Metode' => 'Prioritas replenishment tidak jelas;Replenish dijalankan saat picking jalan;Task tidak merata',
            'Mesin/Sistem' => 'Alat kerja rusak;Alat berat breakdown;RF error;RF lemot/baterai habis;Alat berat downtime;Mesin breakdown;Printer label macet;Printer bermasalah;Mesin downtime;WMS task tidak muncul;Repair (alat kerja);Corrective Maintenance;Preventive Maintenance',
            'Lingkungan' => '5R buruk;Area kerja gelap;Area staging penuh;Lorong terhalang peti;Staging receiving penuh',
        ];
        DB::table('reason_categories')->update(['active' => false]); // daftar lama disembunyikan
        foreach ($list as $category => $names) {
            foreach (explode(';', $names) as $name) {
                DB::table('reason_categories')->updateOrInsert(['name' => $name], ['category' => $category, 'active' => true]);
            }
        }

        $focus = ['Replenishment HPL', 'Replenishment Non-HPL', 'Picking HPL', 'Picking Non-HPL', 'Packing HPL', 'Packing Non-HPL'];
        DB::table('activities')->whereNotIn('name', $focus)->update(['active' => false]);
        // SPV yang sudah ada diberi 6 kegiatan dulu, lalu dikurangi di menu Tugas SPV
        foreach (DB::table('users')->where('role', 'spv')->pluck('id') as $user) {
            foreach (DB::table('activities')->where('active', true)->pluck('id') as $activity) {
                DB::table('activity_user')->insert(['user_id' => $user, 'activity_id' => $activity]);
            }
        }
    }
};
