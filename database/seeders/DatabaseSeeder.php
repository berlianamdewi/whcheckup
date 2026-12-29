<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        foreach (['KRN', 'DMC', 'MKS', 'PKU', 'MDN', 'PLB', 'BTM', 'BPN2', 'BLI', 'BDG', 'SMG'] as $code) {
            DB::table('sites')->insert(['code' => $code]);
        }
        $dmc = DB::table('sites')->where('code', 'DMC')->value('id');

        $names = ['Inbound (Receiving)', 'Replenishment HPL', 'Replenishment Non-HPL', 'Picking HPL',
            'Picking Non-HPL', 'Packing HPL', 'Packing Non-HPL', 'Serah Terima Staging (Aging)', 'Shipment', 'TG'];
        foreach ($names as $i => $name) {
            DB::table('activities')->insert(['name' => $name, 'sort' => $i + 1]);
        }

        foreach (['Man power: absensi', 'Man power: anak magang/harian baru', 'Breakdown', 'Lain-lain'] as $name) {
            DB::table('reason_categories')->insert(['name' => $name]);
        }

        $user = fn ($data) => DB::table('users')->insertGetId($data + [
            'password' => Hash::make('password'), // khusus development
            'email_verified_at' => now(),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $user(['name' => 'Admin', 'email' => 'admin@test.local', 'role' => 'admin']);
        $spv = $user(['name' => 'SPV DMC 1', 'email' => 'spv@test.local', 'role' => 'spv', 'site_id' => $dmc, 'shift' => 1]);

        $gulung = DB::table('site_activities')->insertGetId([
            'site_id' => $dmc,
            'activity_id' => DB::table('activities')->where('name', 'Packing HPL')->value('id'),
            'variant' => 'Gulung',
            'unit_type' => 'person',
        ]);
        DB::table('targets')->insert([
            'site_activity_id' => $gulung, 'weekday' => 2340, 'saturday' => 1620, 'effective_from' => '2026-12-01',
        ]);

        foreach (['MP 1', 'MP 2', 'MP 3'] as $name) {
            $unit = DB::table('units')->insertGetId(['site_activity_id' => $gulung, 'shift' => 1, 'name' => $name]);
            DB::table('unit_members')->insert(['unit_id' => $unit, 'name' => $name]);

            for ($d = Carbon::parse('2026-12-14'); $d->lte('2026-12-23'); $d->addDay()) {
                if ($d->isSunday()) {
                    continue;
                }
                $target = $d->isSaturday() ? 1620 : 2340;
                DB::table('daily_reports')->insert([
                    'unit_id' => $unit, 'date' => $d->toDateString(), 'target' => $target,
                    'actual' => (int) ($target * random_int(75, 110) / 100),
                    'input_by' => $spv, 'created_at' => now(), 'updated_at' => now(),
                ]);
            }
        }
    }
}
