#!/bin/bash
# Jalankan dari folder project: bash langkah6.sh
set -e
[ -f artisan ] || { echo "Jalankan di folder project"; exit 1; }
mkdir -p resources/js/pages/ringkasan

cat > app/Http/Controllers/RingkasanController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class RingkasanController extends Controller
{
    public function __invoke(Request $request)
    {
        $f = $request->validate([
            'period' => 'nullable|in:harian,mingguan,bulanan',
            'date' => 'nullable|date_format:Y-m-d',
            'activity' => 'nullable|integer',
            'shift' => 'nullable|integer|between:1,3',
        ]);
        $period = $f['period'] ?? 'mingguan';
        $date = Carbon::parse($f['date'] ?? now('Asia/Jakarta')->toDateString());
        [$from, $to] = match ($period) {
            'harian' => [$date->copy(), $date->copy()],
            'bulanan' => [$date->copy()->startOfMonth(), $date->copy()->endOfMonth()],
            default => [$date->copy()->startOfWeek(), $date->copy()->endOfWeek()],
        };
        // Harian: grafiknya tetap 7 hari biar kelihatan tren
        $trendFrom = $period === 'harian' ? $date->copy()->subDays(6) : $from;
        $user = $request->user();
        $siteId = $user->role === 'kepala_site' ? $user->site_id : null;

        $base = fn ($start) => DB::table('daily_reports as r')
            ->join('units as u', 'u.id', '=', 'r.unit_id')
            ->join('site_activities as sa', 'sa.id', '=', 'u.site_activity_id')
            ->whereBetween('r.date', [$start->toDateString(), $to->toDateString()])
            ->whereNotNull('r.actual')->where('r.target', '>', 0)
            ->when($siteId, fn ($q) => $q->where('sa.site_id', $siteId))
            ->when($f['activity'] ?? null, fn ($q, $v) => $q->where('sa.activity_id', $v))
            ->when($f['shift'] ?? null, fn ($q, $v) => $q->where('u.shift', $v));

        $pct = fn ($rows) => $rows->groupBy('sa')
            ->map(fn ($g) => $g->sum('actual') / $g->sum('target') * 100)->avg();

        $rows = $base($trendFrom)
            ->groupBy('r.date', 'sa.id', 'sa.site_id', 'sa.activity_id')
            ->selectRaw('r.date, sa.id as sa, sa.site_id, sa.activity_id, sum(r.actual) as actual, sum(r.target) as target')
            ->get();
        $inPeriod = $rows->where('date', '>=', $from->toDateString());

        return Inertia::render('ringkasan/index', [
            'filters' => [
                'period' => $period, 'date' => $date->toDateString(),
                'activity' => $f['activity'] ?? '', 'shift' => $f['shift'] ?? '',
            ],
            'isAdmin' => $user->role === 'admin',
            'sites' => DB::table('sites')->when($siteId, fn ($q) => $q->where('id', $siteId))->orderBy('id')->get(),
            'activities' => DB::table('activities')->orderBy('sort')->get(['id', 'name']),
            'cells' => $inPeriod->groupBy(fn ($r) => "{$r->site_id}-{$r->activity_id}")->map(fn ($g) => round($pct($g))),
            'trend' => $rows->groupBy('date')->sortKeys()->map(fn ($g, $d) => ['date' => $d, 'value' => round($pct($g))])->values(),
            'reasons' => $base($from)
                ->join('reason_categories as rc', 'rc.id', '=', 'r.reason_category_id')
                ->whereColumn('r.actual', '<', 'r.target')
                ->groupBy('rc.name')->selectRaw('rc.name, count(*) as total')
                ->orderByDesc('total')->limit(3)->get(),
        ]);
    }
}
EOF

cat > routes/ringkasan.php << 'EOF'
<?php

use App\Http\Controllers\RingkasanController;
use Illuminate\Support\Facades\Route;

Route::get('ringkasan', RingkasanController::class)
    ->middleware(['auth', 'role:admin,nasional,kepala_site'])->name('ringkasan');
EOF
grep -q "ringkasan.php" routes/web.php || echo "require __DIR__.'/ringkasan.php';" >> routes/web.php
sed -i "s/'admin' => redirect()->route('admin'),/'admin' => redirect()->route('ringkasan'),/; s/default => Inertia::render('dashboard'),/default => redirect()->route('ringkasan'),/" routes/web.php

cat > resources/js/pages/ringkasan/index.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router } from '@inertiajs/react';

type Props = {
    filters: { period: string; date: string; activity: number | string; shift: number | string };
    isAdmin: boolean;
    sites: { id: number; code: string }[];
    activities: { id: number; name: string }[];
    cells: Record<string, number>;
    trend: { date: string; value: number }[];
    reasons: { name: string; total: number }[];
};

const box = 'rounded-lg border bg-background px-3 py-2 text-sm';
const card = 'rounded-xl border p-4';
const color = (v?: number) =>
    v === undefined ? 'bg-muted text-muted-foreground'
    : v >= 100 ? 'bg-green-100 text-green-800 dark:bg-green-950 dark:text-green-300'
    : v >= 90 ? 'bg-blue-100 text-blue-800 dark:bg-blue-950 dark:text-blue-300'
    : 'bg-amber-100 text-amber-900 dark:bg-amber-950 dark:text-amber-300';
const day = (d: string) => new Date(`${d}T00:00:00`).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' });

function Trend({ data }: { data: Props['trend'] }) {
    if (!data.length) return <p className="text-muted-foreground text-sm">Belum ada data di periode ini.</p>;
    const low = Math.floor(Math.min(90, ...data.map((d) => d.value)) / 10) * 10;
    const high = Math.ceil(Math.max(100, ...data.map((d) => d.value)) / 10) * 10;
    const x = (i: number) => (data.length === 1 ? 500 : 60 + (i * 900) / (data.length - 1));
    const y = (v: number) => 20 + ((high - v) / (high - low || 1)) * 170;
    const every = Math.ceil(data.length / 8);

    return (
        <svg viewBox="0 0 1000 230" className="w-full">
            {[low, 100].map((v) => (
                <g key={v}>
                    <line x1="50" x2="980" y1={y(v)} y2={y(v)} className="stroke-border" strokeDasharray={v === 100 ? '6 6' : undefined} />
                    <text x="0" y={y(v) + 4} className="fill-muted-foreground text-sm">{v}%</text>
                </g>
            ))}
            <polyline fill="none" className="stroke-blue-600" strokeWidth="3" points={data.map((d, i) => `${x(i)},${y(d.value)}`).join(' ')} />
            {data.map((d, i) => (
                <g key={d.date}>
                    <circle cx={x(i)} cy={y(d.value)} r="5" className="fill-blue-600">
                        <title>{`${day(d.date)}: ${d.value}%`}</title>
                    </circle>
                    {i % every === 0 && <text x={x(i)} y="220" textAnchor="middle" className="fill-muted-foreground text-sm">{day(d.date)}</text>}
                </g>
            ))}
        </svg>
    );
}

export default function Ringkasan({ filters, isAdmin, sites, activities, cells, trend, reasons }: Props) {
    const go = (change: object) => router.get(route('ringkasan'), { ...filters, ...change }, { preserveScroll: true });

    return (
        <AppLayout>
            <Head title="Ringkasan" />
            <div className="space-y-4 p-4">
                <div className="flex items-center justify-between">
                    <h1 className="text-2xl font-bold">Ringkasan</h1>
                    {isAdmin && <Link className="text-sm underline" href={route('admin')}>Kelola user & target</Link>}
                </div>
                <div className="flex flex-wrap justify-between gap-2">
                    <div className="bg-muted flex rounded-lg p-1">
                        {['harian', 'mingguan', 'bulanan'].map((p) => (
                            <button key={p} onClick={() => go({ period: p })} className={`rounded-md px-3 py-1.5 text-sm capitalize ${filters.period === p ? 'bg-background font-semibold text-blue-600 shadow-sm' : ''}`}>{p}</button>
                        ))}
                    </div>
                    <div className="flex flex-wrap gap-2">
                        <input className={box} type="date" value={filters.date} onChange={(e) => e.target.value && go({ date: e.target.value })} />
                        <select className={box} value={filters.activity} onChange={(e) => go({ activity: e.target.value })}>
                            <option value="">Semua aktivitas</option>
                            {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                        </select>
                        <select className={box} value={filters.shift} onChange={(e) => go({ shift: e.target.value })}>
                            <option value="">Semua shift</option>
                            {[1, 2, 3].map((n) => <option key={n} value={n}>Shift {n}</option>)}
                        </select>
                    </div>
                </div>

                <section className={card}>
                    <h2 className="mb-2 font-semibold">Tren pencapaian</h2>
                    <Trend data={trend} />
                </section>

                <section className={card}>
                    <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                        <h2 className="font-semibold">Peta kinerja aktivitas</h2>
                        <div className="flex gap-2 text-xs font-medium">
                            <span className={`rounded px-2 py-1 ${color(100)}`}>≥ 100% Tercapai</span>
                            <span className={`rounded px-2 py-1 ${color(90)}`}>90–99% Belum</span>
                            <span className={`rounded px-2 py-1 ${color(0)}`}>&lt; 90% Prioritas</span>
                        </div>
                    </div>
                    <div className="overflow-x-auto">
                        <table className="w-full min-w-[760px] border-separate border-spacing-1 text-center text-sm">
                            <thead>
                                <tr className="text-muted-foreground text-xs">
                                    <th className="text-left">Site</th>
                                    {activities.map((a) => <th key={a.id} className="font-medium">{a.name}</th>)}
                                </tr>
                            </thead>
                            <tbody>
                                {sites.map((s) => (
                                    <tr key={s.id}>
                                        <th className="text-left">{s.code}</th>
                                        {activities.map((a) => {
                                            const v = cells[`${s.id}-${a.id}`];
                                            return <td key={a.id} className={`rounded-md py-1.5 font-semibold ${color(v)}`}>{v === undefined ? '–' : `${v}%`}</td>;
                                        })}
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                </section>

                {reasons.length > 0 && (
                    <section className={card}>
                        <h2 className="mb-2 font-semibold">Penyebab terbanyak di bawah target</h2>
                        {reasons.map((r) => (
                            <div key={r.name} className="flex justify-between py-1 text-sm"><span>{r.name}</span><span className="font-semibold">{r.total}×</span></div>
                        ))}
                    </section>
                )}
            </div>
        </AppLayout>
    );
}
EOF

# Data karangan buat lihat tampilan (opsional)
cat > database/seeders/DemoSeeder.php << 'EOF'
<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class DemoSeeder extends Seeder
{
    public function run(): void
    {
        abort_unless(app()->environment('local'), 403);
        $admin = DB::table('users')->where('role', 'admin')->value('id');
        foreach (DB::table('sites')->pluck('id') as $site) {
            foreach (DB::table('activities')->pluck('id') as $activity) {
                $sa = DB::table('site_activities')->insertGetId(['site_id' => $site, 'activity_id' => $activity, 'variant' => 'DEMO', 'unit_type' => 'shift']);
                $unit = DB::table('units')->insertGetId(['site_activity_id' => $sa, 'shift' => 1, 'name' => 'Demo']);
                $base = random_int(85, 103);
                for ($i = 0; $i < 14; $i++) {
                    DB::table('daily_reports')->insert([
                        'unit_id' => $unit, 'date' => now('Asia/Jakarta')->subDays($i)->toDateString(),
                        'target' => 100, 'actual' => $base + random_int(-4, 4), 'input_by' => $admin,
                    ]);
                }
            }
        }
    }
}
EOF
php artisan route:clear
npm run build
echo "Selesai."
