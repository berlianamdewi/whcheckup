#!/bin/bash
# Jalankan dari folder project: bash tahapC.sh
set -e
I=app/Http/Controllers/InputController.php
[ -f $I ] || { echo "Jalankan di folder project"; exit 1; }
mkdir -p resources/js/pages/import

# biar bisa dipakai ulang oleh ImportController
sed -i 's/private function units(/protected function units(/; s/private function target(/protected function target(/' $I

cat > app/Http/Controllers/ImportController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class ImportController extends InputController
{
    private const HEAD = ['unit_id', 'tanggal', 'aktivitas', 'unit', 'target', 'aktual', 'kategori', 'why', 'what', 'happen', 'catatan'];

    private function page(array $extra = [])
    {
        return Inertia::render('import/index', $extra + [
            'reasons' => DB::table('reason_categories')->where('active', true)->pluck('name'),
            'preview' => [],
            'saved' => null,
        ]);
    }

    public function show()
    {
        return $this->page();
    }

    // Template sudah berisi unit milik SPV, jadi nama nggak perlu diketik
    public function template(Request $request)
    {
        $date = $request->validate(['date' => 'required|date_format:Y-m-d'])['date'];
        $units = $this->units($request)->join('activities as a', 'a.id', '=', 'sa.activity_id')
            ->orderBy('a.sort')->orderBy('units.name')
            ->get(['units.id', 'units.name', 'a.name as activity', 'sa.variant', 'sa.id as sa_id']);

        return response()->streamDownload(function () use ($units, $request, $date) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, self::HEAD, ';', '"', '');
            foreach ($units as $u) {
                $target = $this->target($u->sa_id, $request, $date);
                fputcsv($out, [$u->id, $date, trim("$u->activity $u->variant"), $u->name, $target, '', '', '', '', '', ''], ';', '"', '');
            }
        }, "laporan-$date.csv");
    }

    public function run(Request $request)
    {
        $data = $request->validate(['csv' => 'required|string|max:500000', 'confirm' => 'boolean']);
        $handle = fopen('php://temp', 'r+');
        fwrite($handle, preg_replace('/^\xEF\xBB\xBF/', '', $data['csv']));
        rewind($handle);
        $first = (string) fgets($handle);
        $delimiter = str_contains($first, ';') ? ';' : (str_contains($first, "\t") ? "\t" : ',');

        $reasons = DB::table('reason_categories')->where('active', true)->pluck('id', 'name')
            ->mapWithKeys(fn ($id, $name) => [mb_strtolower($name) => $id]);
        $rows = [];
        $seen = [];
        $line = 1;

        while (($cells = fgetcsv($handle, null, $delimiter, '"', '')) !== false) {
            $line++;
            $r = array_combine(self::HEAD, array_map(fn ($v) => trim((string) $v), array_slice(array_pad($cells, 11, ''), 0, 11)));
            if ($r['aktual'] === '') {
                continue; // belum diisi
            }
            $errors = [];
            $unit = $this->units($request)->where('units.id', (int) $r['unit_id'])->first(['sa.id as sa_id', 'units.name']);
            if (! $unit) {
                $errors[] = 'unit tidak dikenal';
            }

            // Excel sering mengubah format tanggal
            $date = null;
            foreach (['Y-m-d', 'd/m/Y', 'd-m-Y'] as $format) {
                if (Carbon::hasFormat($r['tanggal'], $format)) {
                    $date = Carbon::createFromFormat($format, $r['tanggal'])->toDateString();
                    break;
                }
            }
            if (! $date || $date > now('Asia/Jakarta')->toDateString()) {
                $errors[] = 'tanggal salah';
            }

            $raw = preg_match('/^\d{1,3}([.,]\d{3})+$/', $r['aktual']) ? str_replace(['.', ','], '', $r['aktual']) : $r['aktual'];
            $actual = ctype_digit($raw) && strlen($raw) <= 8 ? (int) $raw : null;
            if ($actual === null) {
                $errors[] = 'aktual harus angka';
            }

            $key = "{$r['unit_id']}|$date";
            if (isset($seen[$key])) {
                $errors[] = 'baris dobel';
            }
            $seen[$key] = true;

            $old = $unit && $date ? DB::table('daily_reports')->where('unit_id', $r['unit_id'])->where('date', $date)->first() : null;
            $target = $old->target ?? ($unit && $date ? $this->target($unit->sa_id, $request, $date) : null);
            $reason = $reasons[mb_strtolower($r['kategori'])] ?? null;
            if ($r['kategori'] !== '' && ! $reason) {
                $errors[] = 'kategori tidak ada di daftar';
            }
            if ($target && $actual !== null && $actual < $target && (! $reason || $r['why'] === '' || $r['what'] === '' || $r['happen'] === '')) {
                $errors[] = 'di bawah target: isi kategori, why, what, happen';
            }

            $rows[] = [
                'line' => $line, 'date' => $date, 'unit' => $unit->name ?? $r['unit'], 'target' => $target, 'actual' => $r['aktual'],
                'error' => implode(', ', $errors),
                'save' => $errors ? null : [
                    'key' => ['unit_id' => (int) $r['unit_id'], 'date' => $date],
                    'values' => ['actual' => $actual, 'target' => $target, 'reason_category_id' => $reason,
                        'why' => $r['why'] ?: null, 'what' => $r['what'] ?: null, 'happened' => $r['happen'] ?: null,
                        'comment' => $r['catatan'] ?: null],
                    'exists' => (bool) $old,
                ],
            ];
        }

        $valid = $rows && collect($rows)->every(fn ($r) => $r['error'] === '');
        if ($request->boolean('confirm') && $valid) {
            DB::transaction(function () use ($rows, $request) {
                foreach ($rows as ['save' => $s]) {
                    DB::table('daily_reports')->updateOrInsert($s['key'], $s['values']
                        + ['input_by' => $request->user()->id, 'updated_at' => now()]
                        + ($s['exists'] ? [] : ['created_at' => now()]));
                }
            });

            return $this->page(['saved' => count($rows)]);
        }

        return $this->page([
            'preview' => array_map(fn ($r) => collect($r)->except('save'), $rows),
            'saved' => $rows ? null : 0,
        ]);
    }
}
EOF

cat > routes/import.php << 'EOF'
<?php

use App\Http\Controllers\ImportController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('import', [ImportController::class, 'show'])->name('import');
    Route::post('import', [ImportController::class, 'run'])->name('import.run');
    Route::get('import/template', [ImportController::class, 'template'])->name('import.template');
});
EOF
grep -q "import.php" routes/web.php || echo "require __DIR__.'/import.php';" >> routes/web.php

cat > resources/js/pages/import/index.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { useState } from 'react';

type Row = { line: number; date: string | null; unit: string; target: number | null; actual: string; error: string };
const box = 'w-full rounded-md border bg-background px-3 py-2 text-sm';

export default function Import({ reasons, preview, saved }: { reasons: string[]; preview: Row[]; saved: number | null }) {
    const [date, setDate] = useState(new Date().toLocaleDateString('en-CA'));
    const [csv, setCsv] = useState('');
    const { processing } = useForm({});
    const send = (text: string, confirm: boolean) => router.post(route('import.run'), { csv: text, confirm }, { preserveState: true, preserveScroll: true });
    const valid = preview.length > 0 && preview.every((r) => !r.error);

    return (
        <AppLayout>
            <Head title="Impor Excel" />
            <div className="mx-auto w-full max-w-3xl space-y-4 p-4">
                <Link className="text-sm underline" href={route('input')}>← Input manual</Link>
                <h1 className="text-xl font-semibold">Impor Excel</h1>

                <section className="space-y-2 rounded-xl border p-4">
                    <h2 className="font-semibold">1. Unduh template</h2>
                    <input className={box} type="date" value={date} onChange={(e) => setDate(e.target.value)} />
                    <a className="inline-block rounded-md border px-4 py-2 text-sm font-medium" href={route('import.template', { date })}>Unduh template</a>
                    <p className="text-muted-foreground text-sm">Isi di Excel, simpan tetap sebagai CSV. Kategori harus sama persis: {reasons.join('; ')}.</p>
                </section>

                <section className="space-y-2 rounded-xl border p-4">
                    <h2 className="font-semibold">2. Unggah dan periksa</h2>
                    <input className={box} type="file" accept=".csv" onChange={async (e) => {
                        const file = e.target.files?.[0];
                        if (!file) return;
                        const text = await file.text();
                        setCsv(text);
                        send(text, false);
                        e.target.value = '';
                    }} />
                </section>

                {saved !== null && <p className="rounded-md bg-green-100 p-3 text-sm text-green-800">{saved ? `${saved} laporan berhasil diimpor.` : 'Tidak ada baris yang kolom aktualnya terisi.'}</p>}

                {preview.length > 0 && (
                    <section className="space-y-3 rounded-xl border p-4">
                        <div className="overflow-x-auto">
                            <table className="w-full text-left text-sm">
                                <thead><tr>{['Baris', 'Tanggal', 'Unit', 'Target', 'Aktual', 'Status'].map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                                <tbody>
                                    {preview.map((r) => (
                                        <tr key={r.line} className="border-t">
                                            <td className="p-2">{r.line}</td><td className="p-2">{r.date ?? '-'}</td><td className="p-2">{r.unit}</td>
                                            <td className="p-2">{r.target ?? '-'}</td><td className="p-2">{r.actual}</td>
                                            <td className={`p-2 ${r.error ? 'text-red-600' : 'text-green-600'}`}>{r.error || 'Valid'}</td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                        <button className="rounded-md bg-blue-700 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50" disabled={!valid || processing} onClick={() => send(csv, true)}>Impor {preview.length} laporan</button>
                        {!valid && <p className="text-sm text-red-600">Perbaiki baris yang merah di file, lalu unggah ulang.</p>}
                    </section>
                )}
            </div>
        </AppLayout>
    );
}
EOF

P=resources/js/pages/input/index.tsx
grep -q "route('import')" $P || sed -i "/Input harian · {site}/a\                <Link className=\"block text-sm underline\" href={route('import')}>Impor Excel</Link>" $P

php artisan route:clear
npm run build
echo "Selesai."
