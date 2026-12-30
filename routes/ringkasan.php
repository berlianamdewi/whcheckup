<?php

use App\Http\Controllers\RingkasanController;
use Illuminate\Support\Facades\Route;

Route::get('ringkasan', RingkasanController::class)
    ->middleware(['auth', 'role:admin,nasional,kepala_site'])->name('ringkasan');
