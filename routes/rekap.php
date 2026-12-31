<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;

Route::middleware(['auth', 'role:spv'])->group(function () {
    $mine = fn (Request $r) => DB::table('activities')->join('activity_user as au', 'au.activity_id', '=', 'activities.id')
        ->where('au.user_id', $r->user()->id)->where('active', true)->orderBy('sort')->get(['activities.id', 'name']);

    Route::get('rekap', fn (Request $r) => Inertia::render('rekap/index', ['activities' => $mine($r)]))->name('rekap');

    Route::post('rekap', function (Request $request) use ($mine) {
        $today = now('Asia/Jakarta')->toDateString();
        $data = $request->validate([
            'activity_id' => 'required|integer',
            'rows' => 'required|array|max:3000',
            'rows.*.unit' => 'required|string|max:50',
            'rows.*.date' => "required|date_format:Y-m-d|before_or_equal:$today",
            'rows.*.actual' => 'required|integer|min:0|max:10000000',
            'rows.*.target' => 'required|integer|min:0|max:10000000',
        ]);
        abort_unless($mine($request)->contains('id', $data['activity_id']), 403);
        $user = $request->user();

        DB::transaction(function () use ($data, $user) {
            $key = ['site_id' => $user->site_id, 'activity_id' => $data['activity_id'], 'variant' => ''];
            $sa = DB::table('site_activities')->where($key)->value('id') ?? DB::table('site_activities')->insertGetId($key);
            DB::table('site_activities')->where('id', $sa)->whereNull('unit_type')->update(['unit_type' => 'team']);
            $units = [];

            foreach ($data['rows'] as $row) {
                $unit = ['site_activity_id' => $sa, 'shift' => $user->shift, 'name' => $row['unit']];
                $units[$row['unit']] ??= DB::table('units')->where($unit)->value('id') ?? DB::table('units')->insertGetId($unit);
                $report = ['unit_id' => $units[$row['unit']], 'date' => $row['date']];
                $values = ['actual' => $row['actual'], 'target' => $row['target'], 'input_by' => $user->id, 'updated_at' => now()];

                // Reason yang sudah diisi tidak ikut ditimpa
                if (DB::table('daily_reports')->where($report)->exists()) {
                    DB::table('daily_reports')->where($report)->update($values);
                } else {
                    DB::table('daily_reports')->insert($report + $values + ['created_at' => now()]);
                }
            }
        });

        return back();
    })->name('rekap.save');
});
