<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;

Route::middleware(['auth', 'role:admin'])->group(function () {
    Route::get('tugas', fn () => Inertia::render('tugas/index', [
        'spvs' => DB::table('users')->where('role', 'spv')->orderBy('name')->get(['id', 'name', 'shift']),
        'activities' => DB::table('activities')->where('active', true)->orderBy('sort')->get(['id', 'name']),
        'assigned' => DB::table('activity_user')->get()->groupBy('user_id')->map(fn ($g) => $g->pluck('activity_id')),
    ]))->name('tugas');

    Route::post('tugas/{id}', function (Request $request, int $id) {
        $data = $request->validate(['activities' => 'present|array', 'activities.*' => 'integer|exists:activities,id']);
        abort_unless(DB::table('users')->where('id', $id)->where('role', 'spv')->exists(), 404);
        DB::transaction(function () use ($data, $id) {
            DB::table('activity_user')->where('user_id', $id)->delete();
            foreach (array_unique($data['activities']) as $activity) {
                DB::table('activity_user')->insert(['user_id' => $id, 'activity_id' => $activity]);
            }
        });

        return back();
    })->name('tugas.save');
});
