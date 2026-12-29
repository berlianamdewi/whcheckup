#!/bin/bash
# Jalankan dari folder project: bash langkah5c.sh
set -e
[ -f artisan ] || { echo "Jalankan di folder project"; exit 1; }
mkdir -p resources/js/pages/status

cat > app/Http/Controllers/StatusController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class StatusController extends Controller
{
    // Anggota unit aktif milik site dan shift SPV
    private function members(Request $request)
    {
        return DB::table('unit_members as m')
            ->join('units as u', 'u.id', '=', 'm.unit_id')
            ->join('site_activities as sa', 'sa.id', '=', 'u.site_activity_id')
            ->where('sa.site_id', $request->user()->site_id)
            ->where('u.shift', $request->user()->shift)
            ->where('u.active', true)
            ->whereIn('sa.unit_type', ['person', 'team']);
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
        $people = $this->members($request)
            ->leftJoin('member_statuses as s', fn ($j) => $j->on('s.unit_member_id', '=', 'm.id')->where('s.date', $date))
            ->groupBy('m.name')->orderBy('m.name')
            ->selectRaw('m.name, max(s.status) as status')
            ->get();

        return Inertia::render('status/index', ['date' => $date, 'people' => $people]);
    }

    public function store(Request $request)
    {
        $date = $this->date($request);
        $data = $request->validate([
            'people' => 'required|array',
            'people.*.name' => 'required|string',
            'people.*.status' => 'nullable|in:hadir,sakit,cuti,izin,tugas_lain',
        ]);

        DB::transaction(function () use ($data, $request, $date) {
            foreach ($data['people'] as $person) {
                if (empty($person['status'])) {
                    continue;
                }
                foreach ($this->members($request)->where('m.name', $person['name'])->pluck('m.id') as $id) {
                    DB::table('member_statuses')->updateOrInsert(
                        ['unit_member_id' => $id, 'date' => $date],
                        ['status' => $person['status']],
                    );
                }
            }
        });

        return back();
    }
}
EOF

cat > routes/status.php << 'EOF'
<?php

use App\Http\Controllers\StatusController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('status', [StatusController::class, 'index'])->name('status');
    Route::post('status', [StatusController::class, 'store'])->name('status.store');
});
EOF
grep -q "status.php" routes/web.php || echo "require __DIR__.'/status.php';" >> routes/web.php

cat > resources/js/pages/status/index.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Person = { name: string; status: string | null };
const box = 'rounded-md border bg-background px-3 py-2 text-base';
const options = { hadir: 'Hadir', sakit: 'Sakit', cuti: 'Cuti', izin: 'Izin', tugas_lain: 'Tugas lain' };

function Entry({ date, people }: { date: string; people: Person[] }) {
    const form = useForm({ date, people: people.map((p) => ({ name: p.name, status: p.status ?? 'hadir' })) });
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('status.store'), { preserveScroll: true });
    };

    return (
        <form onSubmit={submit} className="space-y-2">
            {form.data.people.map((p, i) => (
                <label key={p.name} className="flex items-center justify-between gap-2 rounded-lg border p-3">
                    <span>{p.name}</span>
                    <select className={box} value={p.status} onChange={(e) => form.setData('people', form.data.people.map((x, n) => (n === i ? { ...x, status: e.target.value } : x)))}>
                        {Object.entries(options).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
                    </select>
                </label>
            ))}
            <button className="w-full rounded-md bg-primary py-3 text-primary-foreground" disabled={form.processing}>Simpan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}

export default function Status({ date, people }: { date: string; people: Person[] }) {
    return (
        <AppLayout>
            <Head title="Kehadiran" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Kehadiran</h1>
                <Link className="text-sm underline" href={route('input', { date })}>← Input harian</Link>
                <input className={`${box} w-full`} type="date" value={date} onChange={(e) => e.target.value && router.get(route('status'), { date: e.target.value })} />
                {people.length === 0 ? <p className="text-sm">Belum ada anggota. Tambah dulu di Atur unit.</p> : <Entry key={date} date={date} people={people} />}
            </div>
        </AppLayout>
    );
}
EOF

grep -q "route('status'" resources/js/pages/input/index.tsx || sed -i "/Input harian · {site}/a\                <Link className=\"block text-sm underline\" href={route('status', { date })}>Kehadiran</Link>" resources/js/pages/input/index.tsx

php artisan route:clear
npm run build
echo "Selesai."
