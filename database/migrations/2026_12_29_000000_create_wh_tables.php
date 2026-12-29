<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('sites', function (Blueprint $t) {
            $t->id();
            $t->string('code')->unique();
        });

        Schema::table('users', function (Blueprint $t) {
            $t->string('role')->default('spv'); // admin, spv, kepala_site, nasional
            $t->foreignId('site_id')->nullable()->constrained();
            $t->unsignedTinyInteger('shift')->nullable();
        });

        Schema::create('activities', function (Blueprint $t) {
            $t->id();
            $t->string('name')->unique();
            $t->unsignedTinyInteger('sort');
        });

        // Pengaturan aktivitas per site, diisi lewat web
        Schema::create('site_activities', function (Blueprint $t) {
            $t->id();
            $t->foreignId('site_id')->constrained();
            $t->foreignId('activity_id')->constrained();
            $t->string('variant')->default(''); // Gulung, Peti, HPL, ACP
            $t->string('unit_type')->nullable(); // person, team, line, shift
            $t->string('uom')->nullable();
            $t->unique(['site_id', 'activity_id', 'variant']);
        });

        Schema::create('units', function (Blueprint $t) {
            $t->id();
            $t->foreignId('site_activity_id')->constrained();
            $t->unsignedTinyInteger('shift');
            $t->string('name');
            $t->boolean('active')->default(true);
        });

        Schema::create('unit_members', function (Blueprint $t) {
            $t->id();
            $t->foreignId('unit_id')->constrained();
            $t->string('name');
        });

        Schema::create('targets', function (Blueprint $t) {
            $t->id();
            $t->foreignId('site_activity_id')->constrained();
            $t->unsignedTinyInteger('shift')->nullable(); // null = semua shift
            $t->unsignedInteger('weekday');
            $t->unsignedInteger('saturday');
            $t->date('effective_from');
        });

        Schema::create('holidays', function (Blueprint $t) {
            $t->id();
            $t->foreignId('site_id')->nullable()->constrained(); // null = nasional
            $t->date('date');
            $t->string('note')->nullable();
        });

        Schema::create('reason_categories', function (Blueprint $t) {
            $t->id();
            $t->string('name')->unique();
            $t->boolean('active')->default(true);
        });

        Schema::create('daily_reports', function (Blueprint $t) {
            $t->id();
            $t->foreignId('unit_id')->constrained();
            $t->date('date')->index();
            $t->unsignedInteger('actual')->nullable(); // null = belum diisi, 0 = nol
            $t->unsignedInteger('target')->nullable(); // disalin saat input
            $t->foreignId('reason_category_id')->nullable()->constrained();
            $t->text('comment')->nullable();
            $t->foreignId('input_by')->constrained('users');
            $t->timestamps();
            $t->unique(['unit_id', 'date']);
        });

        Schema::create('member_statuses', function (Blueprint $t) {
            $t->id();
            $t->foreignId('unit_member_id')->constrained();
            $t->date('date');
            $t->string('status'); // hadir, sakit, cuti, izin, tugas_lain
            $t->unique(['unit_member_id', 'date']);
        });
    }

    public function down(): void
    {
        foreach (['member_statuses', 'daily_reports', 'reason_categories', 'holidays',
            'targets', 'unit_members', 'units', 'site_activities', 'activities'] as $table) {
            Schema::dropIfExists($table);
        }
        Schema::table('users', function (Blueprint $t) {
            $t->dropConstrainedForeignId('site_id');
            $t->dropColumn(['role', 'shift']);
        });
        Schema::dropIfExists('sites');
    }
};
