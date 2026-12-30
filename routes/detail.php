<?php

use App\Http\Controllers\DetailController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:admin,nasional,kepala_site'])->group(function () {
    Route::get('site/{site}', [DetailController::class, 'site'])->whereNumber('site')->name('site');
    Route::get('site/{site}/{activity}', [DetailController::class, 'activity'])->whereNumber(['site', 'activity'])->name('site.activity');
});
