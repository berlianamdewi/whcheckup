<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;

Route::redirect('/', '/login')->name('home');

Route::middleware(['auth', 'verified'])->group(function () {
    Route::get('dashboard', fn (Request $request) => match ($request->user()->role) {
        'admin' => redirect()->route('admin'),
        'spv' => redirect()->route('input'),
        default => Inertia::render('dashboard'),
    })->name('dashboard');

    Route::inertia('admin', 'admin/index')->middleware('role:admin')->name('admin');

    Route::get('input', function (Request $request) {
        $user = $request->user();

        // Site dan shift diambil dari akun, bukan dari URL
        return Inertia::render('input/index', [
            'site' => DB::table('sites')->where('id', $user->site_id)->value('code'),
            'shift' => $user->shift,
            'units' => DB::table('units')
                ->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
                ->join('activities as a', 'a.id', '=', 'sa.activity_id')
                ->where('sa.site_id', $user->site_id)
                ->where('units.shift', $user->shift)
                ->where('units.active', true)
                ->orderBy('a.sort')->orderBy('units.name')
                ->get(['units.id', 'units.name', 'a.name as activity', 'sa.variant']),
        ]);
    })->middleware('role:spv')->name('input');
});

require __DIR__.'/settings.php';
require __DIR__.'/auth.php';
