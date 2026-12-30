<?php

use App\Http\Controllers\ImportController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('import', [ImportController::class, 'show'])->name('import');
    Route::post('import', [ImportController::class, 'run'])->name('import.run');
    Route::get('import/template', [ImportController::class, 'template'])->name('import.template');
});
