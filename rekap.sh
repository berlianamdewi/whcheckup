#!/bin/bash
# Jalankan dari folder project: bash rekap.sh  (setelah jobdesk.sh)
set -e
[ -f resources/js/lib/excel.ts ] && [ -f routes/tugas.php ] || { echo "Jalankan menu.sh dan jobdesk.sh dulu"; exit 1; }
mkdir -p resources/js/pages/rekap

cat > routes/rekap.php << 'EOF'
<?php

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Inertia\Inertia;

Route::middleware(['auth', 'role:spv'])->group(function () {
    $mine = fn (Request $r) => DB::table('activities')->join('activity_user as au', 'au.activity_id', '=', 'activities.id')
        ->where('au.user_id', $r->user()->id)->where('active', true)->orderBy('sort')->get(['activities.id', 'name']);

    Route::get('rekap', fn (Request $r) => Inertia::render('rekap/index', ['activities' => $mine($r)]))->name('rekap');

    Route::post('rekap', function (Request $request) use ($mine) {
        $today = now('Asia/Jakarta')->toDateString();
        $data = $request->validate([
            'activity_id' => 'required|integer',
            'rows' => 'required|array|max:3000',
            'rows.*.unit' => 'required|string|max:50',
            'rows.*.date' => "required|date_format:Y-m-d|before_or_equal:$today",
            'rows.*.actual' => 'required|integer|min:0|max:10000000',
            'rows.*.target' => 'required|integer|min:0|max:10000000',
        ]);
        abort_unless($mine($request)->contains('id', $data['activity_id']), 403);
        $user = $request->user();

        DB::transaction(function () use ($data, $user) {
            $key = ['site_id' => $user->site_id, 'activity_id' => $data['activity_id'], 'variant' => ''];
            $sa = DB::table('site_activities')->where($key)->value('id') ?? DB::table('site_activities')->insertGetId($key);
            DB::table('site_activities')->where('id', $sa)->whereNull('unit_type')->update(['unit_type' => 'team']);
            $units = [];

            foreach ($data['rows'] as $row) {
                $unit = ['site_activity_id' => $sa, 'shift' => $user->shift, 'name' => $row['unit']];
                $units[$row['unit']] ??= DB::table('units')->where($unit)->value('id') ?? DB::table('units')->insertGetId($unit);
                $report = ['unit_id' => $units[$row['unit']], 'date' => $row['date']];
                $values = ['actual' => $row['actual'], 'target' => $row['target'], 'input_by' => $user->id, 'updated_at' => now()];

                // Reason yang sudah diisi tidak ikut ditimpa
                if (DB::table('daily_reports')->where($report)->exists()) {
                    DB::table('daily_reports')->where($report)->update($values);
                } else {
                    DB::table('daily_reports')->insert($report + $values + ['created_at' => now()]);
                }
            }
        });

        return back();
    })->name('rekap.save');
});
EOF
grep -q "rekap.php" routes/web.php || echo "require __DIR__.'/rekap.php';" >> routes/web.php

cat > resources/js/lib/rekap.ts << 'EOF'
export type RekapRow = { date: string; unit: string; actual: number; target: number };
const months = ['jan', 'feb', 'mar', 'apr', 'mei', 'jun', 'jul', 'agu', 'sep', 'okt', 'nov', 'des'];

export async function readRekap(file: File): Promise<RekapRow[]> {
    const XLSX = await import('xlsx');
    const book = XLSX.read(await file.arrayBuffer());
    const grid = XLSX.utils.sheet_to_json<unknown[]>(book.Sheets[book.SheetNames[0]], { header: 1, raw: true });
    const head = grid.findIndex((r) => /^(date|tanggal)$/i.test(String(r[0] ?? '').trim()));
    if (head < 1) return [];

    // Nama tim ada satu baris di atas judul DATE
    const teams = Array.from(grid[head - 1], (v, col) => ({ name: String(v ?? '').trim(), col })).filter((t) => /^(team|tim|line)\s*\S+$/i.test(t.name));
    const date = (v: unknown) => {
        if (typeof v === 'number') return XLSX.SSF.format('yyyy-mm-dd', v);
        const m = String(v ?? '').trim().match(/^(\d{1,2})[\s-]+([a-z]{3})[a-z]*[\s-]+(\d{4})$/i);
        const month = m ? months.indexOf(m[2].toLowerCase()) + 1 : 0;
        return m && month ? `${m[3]}-${String(month).padStart(2, '0')}-${m[1].padStart(2, '0')}` : null;
    };
    const num = (v: unknown) => (typeof v === 'number' ? Math.round(v) : /^\d[\d.,]*$/.test(String(v ?? '')) ? Number(String(v).replace(/[.,]/g, '')) : null);

    return grid.slice(head + 1).flatMap((r) => {
        const d = date(r[0]);
        if (!d) return [];
        return teams.flatMap((t) => {
            const actual = num(r[t.col]);
            const target = num(r[t.col + 1]);
            return actual === null || target === null ? [] : [{ date: d, unit: t.name, actual, target }];
        });
    });
}

export async function blankRekap() {
    const XLSX = await import('xlsx');
    const sheet = XLSX.utils.aoa_to_sheet([
        ['', 'TEAM 1', '', 'TEAM 2', '', 'TEAM 3', ''],
        ['DATE', 'QTY', 'TARGET', 'QTY', 'TARGET', 'QTY', 'TARGET'],
        ['01 Des 2026'],
    ]);
    sheet['!cols'] = Array(7).fill({ wch: 14 });
    const book = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(book, sheet, 'Rekap');
    XLSX.writeFile(book, 'template-rekap.xlsx');
}
EOF

cat > resources/js/pages/rekap/index.tsx << 'EOF'
import { blankRekap, readRekap, RekapRow } from '@/lib/rekap';
import AppLayout from '@/layouts/app-layout';
import { Head, router, usePage } from '@inertiajs/react';
import { useState } from 'react';

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';

export default function Rekap({ activities }: { activities: { id: number; name: string }[] }) {
    const [activity, setActivity] = useState('');
    const [rows, setRows] = useState<RekapRow[]>([]);
    const [message, setMessage] = useState('');
    const errors = Object.values((usePage().props.errors ?? {}) as Record<string, string>);
    const save = () =>
        router.post(route('rekap.save'), { activity_id: activity, rows }, {
            preserveState: true,
            onSuccess: () => { setMessage(`${rows.length} data tersimpan.`); setRows([]); },
        });

    return (
        <AppLayout>
            <Head title="Impor Excel" />
            <div className="mx-auto w-full max-w-2xl space-y-3 p-4">
                <h1 className="text-xl font-semibold">Impor Excel</h1>
                <button type="button" className="rounded-md border px-4 py-2 text-sm font-medium" onClick={blankRekap}>Unduh template</button>
                <select className={box} value={activity} onChange={(e) => setActivity(e.target.value)}>
                    <option value="">Rekap ini untuk kegiatan apa?</option>
                    {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                </select>
                <input className={box} type="file" accept=".xlsx" onChange={async (e) => {
                    const file = e.target.files?.[0];
                    if (!file) return;
                    const found = await readRekap(file);
                    setRows(found);
                    setMessage(found.length ? '' : 'Tidak terbaca. Pastikan ada kolom DATE dan baris TEAM di atasnya.');
                    e.target.value = '';
                }} />
                {message && <p className="rounded-md bg-blue-100 p-3 text-sm text-blue-900">{message}</p>}
                {errors.length > 0 && <p className="text-sm text-red-600">{errors[0]}</p>}
                {rows.length > 0 && (
                    <>
                        <p className="text-sm">{rows.length} data terbaca: {[...new Set(rows.map((r) => r.unit))].join(', ')}. Cek dulu sebelum disimpan.</p>
                        <div className="max-h-96 overflow-auto rounded-xl border">
                            <table className="w-full text-left text-sm">
                                <thead><tr>{['Tanggal', 'Tim', 'Hasil', 'Target'].map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                                <tbody>
                                    {rows.map((r) => (
                                        <tr key={`${r.date}-${r.unit}`} className="border-t"><td className="p-2">{r.date}</td><td className="p-2">{r.unit}</td><td className="p-2">{r.actual}</td><td className="p-2">{r.target}</td></tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                        <button type="button" disabled={!activity} onClick={save} className="w-full rounded-md bg-blue-700 py-3 font-semibold text-white disabled:opacity-50">
                            {activity ? `Simpan ${rows.length} data` : 'Pilih kegiatan dulu'}
                        </button>
                    </>
                )}
            </div>
        </AppLayout>
    );
}
EOF
sed -i "s|url: '/import'|url: '/rekap'|" resources/js/components/nav-menu.tsx
php artisan route:clear
npm run build
echo "Selesai."
