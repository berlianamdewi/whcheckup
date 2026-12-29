#!/bin/bash
# Jalankan dari folder project: bash langkah5b.sh
set -e
[ -f artisan ] || { echo "Jalankan di folder project"; exit 1; }
mkdir -p resources/js/pages/setup

cat > app/Http/Controllers/SetupController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class SetupController extends Controller
{
    public function index(Request $request)
    {
        $user = $request->user();

        return Inertia::render('setup/index', [
            'activities' => DB::table('activities')->orderBy('sort')->get(['id', 'name']),
            'units' => DB::table('units')
                ->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
                ->join('activities as a', 'a.id', '=', 'sa.activity_id')
                ->where('sa.site_id', $user->site_id)->where('units.shift', $user->shift)->where('units.active', true)
                ->orderBy('a.sort')->orderBy('units.name')
                ->get(['units.id', 'units.name', 'a.name as activity', 'sa.variant', 'sa.unit_type', 'sa.uom']),
        ]);
    }

    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'activity_id' => 'required|exists:activities,id',
            'variant' => 'nullable|in:Gulung,Peti,HPL,ACP',
            'unit_type' => 'required|in:person,team,line,shift',
            'uom' => 'required|string|max:20',
            'names' => 'required|string|max:3000',
        ]);

        DB::transaction(function () use ($data, $user) {
            $key = ['site_id' => $user->site_id, 'activity_id' => $data['activity_id'], 'variant' => $data['variant'] ?? ''];
            $sa = DB::table('site_activities')->where($key)->first();
            $id = $sa->id ?? DB::table('site_activities')->insertGetId($key);

            // Level dan satuan hanya diisi sekali, dipakai bersama semua shift
            DB::table('site_activities')->where('id', $id)->whereNull('unit_type')->update(['unit_type' => $data['unit_type']]);
            DB::table('site_activities')->where('id', $id)->whereNull('uom')->update(['uom' => $data['uom']]);

            // Satu baris satu unit. Tim: "Team 1: Budi, Andi"
            foreach (preg_split('/\R/', $data['names']) as $line) {
                [$name, $members] = array_pad(explode(':', $line, 2), 2, null);
                $name = trim($name);
                if ($name === '') {
                    continue;
                }
                $unit = ['site_activity_id' => $id, 'shift' => $user->shift, 'name' => $name];
                $old = DB::table('units')->where($unit)->first();
                if ($old) {
                    DB::table('units')->where('id', $old->id)->update(['active' => true]);
                    continue;
                }
                $unitId = DB::table('units')->insertGetId($unit);
                foreach (array_filter(array_map('trim', explode(',', $members ?? $name))) as $member) {
                    DB::table('unit_members')->insert(['unit_id' => $unitId, 'name' => $member]);
                }
            }
        });

        return back();
    }

    // Dinonaktifkan, bukan dihapus, supaya riwayat tetap ada
    public function deactivate(Request $request, int $id)
    {
        $unit = DB::table('units')->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
            ->where('units.id', $id)->where('sa.site_id', $request->user()->site_id)
            ->where('units.shift', $request->user()->shift)->exists();
        abort_unless($unit, 403);
        DB::table('units')->where('id', $id)->update(['active' => false]);

        return back();
    }
}
EOF

cat > routes/setup.php << 'EOF'
<?php

use App\Http\Controllers\SetupController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:spv'])->group(function () {
    Route::get('setup', [SetupController::class, 'index'])->name('setup');
    Route::post('setup', [SetupController::class, 'store'])->name('setup.store');
    Route::delete('setup/{id}', [SetupController::class, 'deactivate'])->name('setup.deactivate');
});
EOF
grep -q "setup.php" routes/web.php || echo "require __DIR__.'/setup.php';" >> routes/web.php

cat > resources/js/pages/setup/index.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Unit = { id: number; name: string; activity: string; variant: string; unit_type: string | null; uom: string | null };
const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';
const levels: Record<string, string> = { person: 'Orang', team: 'Tim', line: 'Line', shift: 'Satu shift' };

export default function Setup({ activities, units }: { activities: { id: number; name: string }[]; units: Unit[] }) {
    const form = useForm({ activity_id: '', variant: '', unit_type: 'person', uom: '', names: '' });
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('setup.store'), { preserveScroll: true, onSuccess: () => form.reset('names') });
    };

    return (
        <AppLayout>
            <Head title="Atur unit" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Atur unit</h1>
                <Link className="text-sm underline" href={route('input')}>← Input harian</Link>
                <form onSubmit={submit} className="space-y-2">
                    <select className={box} value={form.data.activity_id} onChange={(e) => form.setData('activity_id', e.target.value)}>
                        <option value="">Pilih aktivitas</option>
                        {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                    </select>
                    <select className={box} value={form.data.variant} onChange={(e) => form.setData('variant', e.target.value)}>
                        <option value="">Tanpa varian</option>
                        {['Gulung', 'Peti', 'HPL', 'ACP'].map((v) => <option key={v}>{v}</option>)}
                    </select>
                    <select className={box} value={form.data.unit_type} onChange={(e) => form.setData('unit_type', e.target.value)}>
                        {Object.entries(levels).map(([value, label]) => <option key={value} value={value}>Input per: {label}</option>)}
                    </select>
                    <input className={box} placeholder="Satuan (lembar, pcs, dll.)" value={form.data.uom} onChange={(e) => form.setData('uom', e.target.value)} />
                    <textarea className={box} rows={4} placeholder={'Satu baris satu unit\nContoh tim: Team 1: Budi, Andi'} value={form.data.names} onChange={(e) => form.setData('names', e.target.value)} />
                    <p className="text-sm text-red-600">{Object.values(form.errors).join(' ')}</p>
                    <button className="w-full rounded-md bg-primary py-3 text-primary-foreground" disabled={form.processing}>Tambah</button>
                </form>
                <ul className="divide-y rounded-lg border text-sm">
                    {units.map((u) => (
                        <li key={u.id} className="flex justify-between gap-2 p-3">
                            <span>{u.activity} {u.variant} · {u.name} <span className="text-muted-foreground">({levels[u.unit_type ?? ''] ?? '-'}, {u.uom ?? '-'})</span></span>
                            <button className="underline" onClick={() => window.confirm(`Nonaktifkan ${u.name}?`) && router.delete(route('setup.deactivate', u.id), { preserveScroll: true })}>Nonaktifkan</button>
                        </li>
                    ))}
                </ul>
            </div>
        </AppLayout>
    );
}
EOF

# link dari halaman input
grep -q "route('setup')" resources/js/pages/input/index.tsx || sed -i "/Input harian · {site}/a\                <Link className=\"block text-sm underline\" href={route('setup')}>Atur unit</Link>" resources/js/pages/input/index.tsx

# varian target admin jadi dropdown
sed -i "s|^\(\s*\)<input className={box} placeholder=\"Varian.*$|\1<select className={box} value={target.data.variant} onChange={(e) => target.setData('variant', e.target.value)}><option value=\"\">Tanpa varian</option>{['Gulung', 'Peti', 'HPL', 'ACP'].map((v) => <option key={v}>{v}</option>)}</select>|" resources/js/pages/admin/index.tsx
sed -i "s/'variant' => 'nullable|string|max:30'/'variant' => 'nullable|in:Gulung,Peti,HPL,ACP'/" app/Http/Controllers/AdminController.php

php artisan route:clear
npm run build
echo "Selesai."
