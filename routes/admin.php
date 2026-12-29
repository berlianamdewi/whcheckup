<?php

use App\Http\Controllers\AdminController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:admin'])->prefix('admin')->group(function () {
    Route::get('/', [AdminController::class, 'index'])->name('admin');
    Route::post('users', [AdminController::class, 'saveUser'])->name('admin.users.store');
    Route::put('users/{id}', [AdminController::class, 'saveUser'])->name('admin.users.update');
    Route::post('targets', [AdminController::class, 'saveTarget'])->name('admin.targets.store');
});
