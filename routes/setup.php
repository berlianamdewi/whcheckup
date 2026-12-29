<?php

use App\Http\Controllers\SetupController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('setup', [SetupController::class, 'index'])->name('setup');
    Route::post('setup', [SetupController::class, 'store'])->name('setup.store');
    Route::delete('setup/{id}', [SetupController::class, 'deactivate'])->name('setup.deactivate');
});
