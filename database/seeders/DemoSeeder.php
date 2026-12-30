<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class DemoSeeder extends Seeder
{
    public function run(): void
    {
        abort_unless(app()->environment('local'), 403);
        $admin = DB::table('users')->where('role', 'admin')->value('id');
        foreach (DB::table('sites')->pluck('id') as $site) {
            foreach (DB::table('activities')->pluck('id') as $activity) {
                $sa = DB::table('site_activities')->insertGetId(['site_id' => $site, 'activity_id' => $activity, 'variant' => 'DEMO', 'unit_type' => 'shift']);
                $unit = DB::table('units')->insertGetId(['site_activity_id' => $sa, 'shift' => 1, 'name' => 'Demo']);
                $base = random_int(85, 103);
                for ($i = 0; $i < 14; $i++) {
                    DB::table('daily_reports')->insert([
                        'unit_id' => $unit, 'date' => now('Asia/Jakarta')->subDays($i)->toDateString(),
                        'target' => 100, 'actual' => $base + random_int(-4, 4), 'input_by' => $admin,
                    ]);
                }
            }
        }
    }
}
