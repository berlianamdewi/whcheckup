<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;

Route::redirect('/', '/login')->name('home');

Route::middleware(['auth', 'verified'])->group(function () {
    Route::get('dashboard', fn (Request $request) => match ($request->user()->role) {
        'admin' => redirect()->route('ringkasan'),
        'spv' => redirect()->route('input'),
        default => redirect()->route('ringkasan'),
    })->name('dashboard');


});

require __DIR__.'/settings.php';
require __DIR__.'/auth.php';
require __DIR__.'/admin.php';
require __DIR__.'/input.php';
require __DIR__.'/setup.php';
require __DIR__.'/status.php';
require __DIR__.'/ringkasan.php';
require __DIR__.'/detail.php';
require __DIR__.'/import.php';
require __DIR__.'/tugas.php';
require __DIR__.'/rekap.php';
