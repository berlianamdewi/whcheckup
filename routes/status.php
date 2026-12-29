<?php

use App\Http\Controllers\StatusController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('status', [StatusController::class, 'index'])->name('status');
    Route::post('status', [StatusController::class, 'store'])->name('status.store');
});
