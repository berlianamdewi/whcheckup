<?php

use App\Http\Controllers\InputController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('input', [InputController::class, 'index'])->name('input');
    Route::post('input', [InputController::class, 'store'])->name('input.store');
});
