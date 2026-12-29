#!/bin/bash
# Jalankan dari folder project: bash langkah5.sh
set -e
[ -f artisan ] || { echo "Jalankan di folder project"; exit 1; }

cat > app/Http/Controllers/InputController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;

class InputController extends Controller
{
    // Hanya unit milik site dan shift SPV yang login
    private function units(Request $request)
    {
        return DB::table('units')
            ->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
            ->where('sa.site_id', $request->user()->site_id)
            ->where('units.shift', $request->user()->shift)
            ->where('units.active', true);
    }

    private function target(int $siteActivity, Request $request, string $date): ?int
    {
        $day = Carbon::parse($date);
        $holiday = DB::table('holidays')->whereDate('date', $date)
            ->where(fn ($q) => $q->whereNull('site_id')->orWhere('site_id', $request->user()->site_id))
            ->exists();
        if ($day->isSunday() || $holiday) {
            return 0;
        }

        $row = DB::table('targets')
            ->where('site_activity_id', $siteActivity)
            ->where('effective_from', '<=', $date)
            ->where(fn ($q) => $q->whereNull('shift')->orWhere('shift', $request->user()->shift))
            ->orderByRaw('shift is null')->orderByDesc('effective_from')
            ->first();

        return $row ? ($day->isSaturday() ? $row->saturday : $row->weekday) : null;
    }

    private function date(Request $request): string
    {
        $today = now('Asia/Jakarta')->toDateString();
        $request->validate(['date' => "nullable|date_format:Y-m-d|before_or_equal:$today"]);

        return $request->input('date') ?? $today;
    }

    public function index(Request $request)
    {
        $date = $this->date($request);
        $selected = $request->integer('sa') ?: null;

        $activities = $this->units($request)
            ->join('activities as a', 'a.id', '=', 'sa.activity_id')
            ->leftJoin('daily_reports as r', fn ($j) => $j->on('r.unit_id', '=', 'units.id')->where('r.date', $date))
            ->groupBy('sa.id', 'a.name', 'a.sort', 'sa.variant')
            ->orderBy('a.sort')
            ->selectRaw('sa.id, a.name, sa.variant, count(units.id) as total, count(r.actual) as filled')
            ->get();

        $rows = [];
        if ($selected) {
            $target = $this->target($selected, $request, $date);
            $rows = $this->units($request)
                ->leftJoin('daily_reports as r', fn ($j) => $j->on('r.unit_id', '=', 'units.id')->where('r.date', $date))
                ->where('sa.id', $selected)
                ->orderBy('units.name')
                ->get(['units.id as unit_id', 'units.name', 'r.actual', 'r.target', 'r.reason_category_id', 'r.comment'])
                ->map(function ($row) use ($target) {
                    $row->target ??= $target;

                    return $row;
                });
        }

        return Inertia::render('input/index', [
            'site' => DB::table('sites')->where('id', $request->user()->site_id)->value('code'),
            'shift' => $request->user()->shift,
            'date' => $date,
            'selected' => $selected,
            'activities' => $activities,
            'rows' => $rows,
            'reasons' => DB::table('reason_categories')->where('active', true)->orderBy('id')->get(['id', 'name']),
        ]);
    }

    public function store(Request $request)
    {
        $date = $this->date($request);
        $data = $request->validate([
            'rows' => 'required|array',
            'rows.*.unit_id' => 'required|integer',
            'rows.*.actual' => 'nullable|integer|min:0|max:10000000',
            'rows.*.reason_category_id' => 'nullable|exists:reason_categories,id',
            'rows.*.comment' => 'nullable|string|max:500',
        ]);

        DB::transaction(function () use ($data, $request, $date) {
            foreach ($data['rows'] as $i => $row) {
                if (($row['actual'] ?? null) === null) {
                    continue; // belum diisi
                }
                $unit = $this->units($request)->where('units.id', $row['unit_id'])->first(['sa.id as sa_id']);
                abort_unless($unit, 403);

                $key = ['unit_id' => $row['unit_id'], 'date' => $date];
                $old = DB::table('daily_reports')->where($key)->first();
                $target = $old->target ?? $this->target($unit->sa_id, $request, $date);
                $reason = $row['reason_category_id'] ?? null;

                if ($target && (int) $row['actual'] !== (int) $target && ! $reason) {
                    throw ValidationException::withMessages(["rows.$i.reason_category_id" => 'Pilih reason, angkanya beda dari target.']);
                }

                DB::table('daily_reports')->updateOrInsert($key, [
                    'actual' => $row['actual'],
                    'target' => $target,
                    'reason_category_id' => $reason,
                    'comment' => $row['comment'] ?? null,
                    'input_by' => $request->user()->id,
                    'updated_at' => now(),
                ] + ($old ? [] : ['created_at' => now()]));
            }
        });

        return back();
    }
}
EOF

cat > routes/input.php << 'EOF'
<?php

use App\Http\Controllers\InputController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('input', [InputController::class, 'index'])->name('input');
    Route::post('input', [InputController::class, 'store'])->name('input.store');
});
EOF
sed -i "/Route::get('input'/,/name('input');/d" routes/web.php
grep -q "input.php" routes/web.php || echo "require __DIR__.'/input.php';" >> routes/web.php

cat > resources/js/pages/input/index.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Row = { unit_id: number; name: string; actual: number | null; target: number | null; reason_category_id: number | null; comment: string | null };
type Props = {
    site: string; shift: number; date: string; selected: number | null; rows: Row[];
    activities: { id: number; name: string; variant: string; total: number; filled: number }[];
    reasons: { id: number; name: string }[];
};

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';

function Entry({ date, rows, reasons }: Pick<Props, 'date' | 'rows' | 'reasons'>) {
    const form = useForm({
        date,
        rows: rows.map((r) => ({ unit_id: r.unit_id, actual: String(r.actual ?? ''), reason_category_id: String(r.reason_category_id ?? ''), comment: r.comment ?? '' })),
    });
    const set = (i: number, key: 'actual' | 'reason_category_id' | 'comment', value: string) =>
        form.setData('rows', form.data.rows.map((r, n) => (n === i ? { ...r, [key]: value } : r)));
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('input.store'), { preserveScroll: true });
    };
    const errors = form.errors as Record<string, string>;

    return (
        <form onSubmit={submit} className="space-y-3">
            {rows.map((r, i) => {
                const value = form.data.rows[i];
                const differs = !!r.target && value.actual !== '' && Number(value.actual) !== r.target;
                return (
                    <div key={r.unit_id} className="space-y-2 rounded-lg border p-3">
                        <div className="flex justify-between text-sm">
                            <span className="font-medium">{r.name}</span>
                            <span className="text-muted-foreground">Target {r.target ?? 'belum diset'}</span>
                        </div>
                        <input className={box} type="number" inputMode="numeric" min="0" placeholder="Aktual" value={value.actual} onChange={(e) => set(i, 'actual', e.target.value)} />
                        {differs && (
                            <>
                                <select className={box} value={value.reason_category_id} onChange={(e) => set(i, 'reason_category_id', e.target.value)}>
                                    <option value="">Pilih reason</option>
                                    {reasons.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                                </select>
                                <input className={box} placeholder="Komentar (opsional)" value={value.comment} onChange={(e) => set(i, 'comment', e.target.value)} />
                            </>
                        )}
                        <p className="text-sm text-red-600">{errors[`rows.${i}.reason_category_id`] ?? errors[`rows.${i}.actual`]}</p>
                    </div>
                );
            })}
            <button className="w-full rounded-md bg-primary py-3 text-primary-foreground disabled:opacity-50" disabled={form.processing}>Simpan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}

export default function Input({ site, shift, date, selected, activities, rows, reasons }: Props) {
    return (
        <AppLayout>
            <Head title="Input harian" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Input harian · {site} · Shift {shift}</h1>
                <input className={box} type="date" value={date} onChange={(e) => e.target.value && router.get(route('input'), { date: e.target.value })} />
                {selected ? (
                    <>
                        <Link className="text-sm underline" href={route('input', { date })}>← Semua aktivitas</Link>
                        <Entry key={`${selected}-${date}`} date={date} rows={rows} reasons={reasons} />
                    </>
                ) : (
                    <div className="divide-y rounded-lg border">
                        {activities.length === 0 && <p className="p-3 text-sm">Belum ada unit untuk site dan shift ini.</p>}
                        {activities.map((a) => (
                            <Link key={a.id} className="flex justify-between p-3" href={route('input', { date, sa: a.id })}>
                                <span>{a.name} {a.variant}</span>
                                <span className="text-sm text-muted-foreground">{a.filled}/{a.total} terisi</span>
                            </Link>
                        ))}
                    </div>
                )}
            </div>
        </AppLayout>
    );
}
EOF
php artisan route:clear
npm run build
echo "Selesai."
