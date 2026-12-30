#!/bin/bash
# Jalankan dari folder project: bash tahapB.sh
set -e
R=resources/js/pages/ringkasan/index.tsx
[ -f $R ] || { echo "Jalankan di folder project"; exit 1; }
mkdir -p resources/js/pages/detail

cat > app/Http/Controllers/DetailController.php << 'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class DetailController extends Controller
{
    private function context(Request $request, int $siteId): array
    {
        $user = $request->user();
        abort_if($user->role === 'kepala_site' && $user->site_id !== $siteId, 403);
        $f = $request->validate(['period' => 'nullable|in:harian,mingguan,bulanan', 'date' => 'nullable|date_format:Y-m-d']);
        $period = $f['period'] ?? 'mingguan';
        $date = Carbon::parse($f['date'] ?? now('Asia/Jakarta')->toDateString());
        [$from, $to] = match ($period) {
            'harian' => [$date->copy(), $date->copy()],
            'bulanan' => [$date->copy()->startOfMonth(), $date->copy()->endOfMonth()],
            default => [$date->copy()->startOfWeek(), $date->copy()->endOfWeek()],
        };
        $site = DB::table('sites')->find($siteId);
        abort_unless($site, 404);

        $reports = DB::table('daily_reports as r')
            ->join('units as u', 'u.id', '=', 'r.unit_id')
            ->join('site_activities as sa', 'sa.id', '=', 'u.site_activity_id')
            ->leftJoin('reason_categories as rc', 'rc.id', '=', 'r.reason_category_id')
            ->where('sa.site_id', $siteId)
            ->whereBetween('r.date', [$from->toDateString(), $to->toDateString()])
            ->whereNotNull('r.actual')->where('r.target', '>', 0)
            ->orderByDesc('r.date')
            ->get(['r.date', 'r.actual', 'r.target', 'r.why', 'r.what', 'r.happened', 'rc.name as reason',
                'u.id as unit_id', 'u.name as unit', 'u.shift', 'sa.id as sa', 'sa.activity_id', 'sa.variant']);

        return [$site, $reports, ['period' => $period, 'date' => $date->toDateString()]];
    }

    private function pct($rows): int
    {
        return (int) round($rows->groupBy('sa')->map(fn ($g) => $g->sum('actual') / $g->sum('target') * 100)->avg());
    }

    public function site(Request $request, int $site)
    {
        [$siteRow, $reports, $filters] = $this->context($request, $site);
        $names = DB::table('activities')->orderBy('sort')->pluck('name', 'id');

        return Inertia::render('detail/site', [
            'site' => $siteRow,
            'filters' => $filters,
            'activities' => $names->map(fn ($name, $id) => [
                'id' => $id,
                'name' => $name,
                'pct' => ($g = $reports->where('activity_id', $id))->isEmpty() ? null : $this->pct($g),
                'reports' => $g->count(),
            ])->values(),
        ]);
    }

    public function activity(Request $request, int $site, int $activity)
    {
        [$siteRow, $all, $filters] = $this->context($request, $site);
        $reports = $all->where('activity_id', $activity)->values();
        $last = $reports->first()?->date;

        $units = $reports->groupBy('unit_id')->map(function ($g) use ($last) {
            $members = DB::table('unit_members')->where('unit_id', $g[0]->unit_id)->pluck('id');
            $statuses = DB::table('member_statuses')->whereIn('unit_member_id', $members)->where('date', $last)->pluck('status');

            return [
                'name' => trim("{$g[0]->variant} {$g[0]->unit}")." · Shift {$g[0]->shift}",
                'target' => $g->sum('target'),
                'actual' => $g->sum('actual'),
                'present' => $statuses->isEmpty() ? null : $statuses->filter(fn ($s) => $s === 'hadir')->count(),
                'members' => $members->count(),
            ];
        })->sortBy('name')->values();

        return Inertia::render('detail/activity', [
            'site' => $siteRow,
            'filters' => $filters,
            'activity' => DB::table('activities')->where('id', $activity)->value('name'),
            'pct' => $reports->isEmpty() ? null : $this->pct($reports),
            'units' => $units,
            'last' => $last,
            'reasons' => $reports->whereNotNull('reason')->countBy('reason')->sortDesc(),
            'notes' => $reports->whereNotNull('why')->take(5)->values(),
        ]);
    }
}
EOF

cat > routes/detail.php << 'EOF'
<?php

use App\Http\Controllers\DetailController;
use Illuminate\Support\Facades\Route;

Route::middleware(['auth', 'role:admin,nasional,kepala_site'])->group(function () {
    Route::get('site/{site}', [DetailController::class, 'site'])->whereNumber('site')->name('site');
    Route::get('site/{site}/{activity}', [DetailController::class, 'activity'])->whereNumber(['site', 'activity'])->name('site.activity');
});
EOF
grep -q "detail.php" routes/web.php || echo "require __DIR__.'/detail.php';" >> routes/web.php

cat > resources/js/pages/detail/site.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link } from '@inertiajs/react';

type Props = {
    site: { id: number; code: string };
    filters: { period: string; date: string };
    activities: { id: number; name: string; pct: number | null; reports: number }[];
};

export default function Site({ site, filters, activities }: Props) {
    const filled = activities.filter((a) => a.pct !== null);
    const stats = [
        ['Rata-rata pencapaian', filled.length ? `${Math.round(filled.reduce((s, a) => s + a.pct!, 0) / filled.length)}%` : '–'],
        ['Aktivitas capai target', `${filled.filter((a) => a.pct! >= 100).length} / ${filled.length}`],
        ['Aktivitas prioritas (<90%)', filled.filter((a) => a.pct! < 90).length],
    ];

    return (
        <AppLayout>
            <Head title={`Ringkasan ${site.code}`} />
            <div className="space-y-4 p-4">
                <Link className="text-sm underline" href={route('ringkasan', filters)}>← Semua site</Link>
                <h1 className="text-2xl font-bold">Ringkasan {site.code}</h1>
                <p className="text-muted-foreground text-sm capitalize">{filters.period} · {filters.date}</p>
                <div className="grid gap-3 md:grid-cols-3">
                    {stats.map(([label, value]) => (
                        <div key={label} className="rounded-xl border p-4">
                            <p className="text-muted-foreground text-sm">{label}</p>
                            <p className="text-3xl font-bold">{value}</p>
                        </div>
                    ))}
                </div>
                <div className="divide-y rounded-xl border">
                    {activities.map((a) => (
                        <Link key={a.id} href={route('site.activity', { site: site.id, activity: a.id, ...filters })} className="hover:bg-muted flex items-center justify-between gap-2 p-3 text-sm">
                            <span className="font-medium">{a.name}</span>
                            <span className={a.pct === null ? 'text-muted-foreground' : a.pct >= 100 ? 'font-semibold text-green-600' : a.pct >= 90 ? 'font-semibold text-blue-600' : 'font-semibold text-amber-600'}>
                                {a.pct === null ? 'Belum ada data' : `${a.pct}% · ${a.reports} laporan`} →
                            </span>
                        </Link>
                    ))}
                </div>
            </div>
        </AppLayout>
    );
}
EOF

cat > resources/js/pages/detail/activity.tsx << 'EOF'
import AppLayout from '@/layouts/app-layout';
import { Head, Link } from '@inertiajs/react';

type Props = {
    site: { id: number; code: string };
    filters: { period: string; date: string };
    activity: string;
    pct: number | null;
    last: string | null;
    units: { name: string; target: number; actual: number; present: number | null; members: number }[];
    reasons: Record<string, number>;
    notes: { date: string; unit: string; shift: number; reason: string | null; why: string; what: string | null; happened: string | null }[];
};

const num = (n: number) => n.toLocaleString('id-ID');

export default function Activity({ site, filters, activity, pct, last, units, reasons, notes }: Props) {
    const total = (key: 'target' | 'actual') => units.reduce((s, u) => s + u[key], 0);

    return (
        <AppLayout>
            <Head title={`${activity} ${site.code}`} />
            <div className="space-y-4 p-4">
                <Link className="text-sm underline" href={route('site', { site: site.id, ...filters })}>← Ringkasan {site.code}</Link>
                <h1 className="text-2xl font-bold">{activity} · {site.code}</h1>
                <div className="grid gap-3 md:grid-cols-3">
                    {[['Pencapaian', pct === null ? '–' : `${pct}%`], ['Target', num(total('target'))], ['Aktual', num(total('actual'))]].map(([label, value]) => (
                        <div key={label} className="rounded-xl border p-4">
                            <p className="text-muted-foreground text-sm">{label}</p>
                            <p className="text-3xl font-bold">{value}</p>
                        </div>
                    ))}
                </div>

                <div className="divide-y rounded-xl border text-sm">
                    {units.length === 0 && <p className="p-3">Belum ada data di periode ini.</p>}
                    {units.map((u) => {
                        const p = Math.round((u.actual / u.target) * 100);
                        return (
                            <div key={u.name} className="space-y-1 p-3">
                                <div className="flex justify-between"><span className="font-medium">{u.name}</span><span className="font-semibold">{p}%</span></div>
                                <div className="bg-muted h-2 rounded"><div className={`h-2 rounded ${p >= 100 ? 'bg-green-500' : p >= 90 ? 'bg-blue-500' : 'bg-amber-500'}`} style={{ width: `${Math.min(p, 100)}%` }} /></div>
                                <p className="text-muted-foreground">{num(u.actual)} dari {num(u.target)}{u.present !== null && ` · hadir ${u.present}/${u.members} (${last})`}</p>
                            </div>
                        );
                    })}
                </div>

                {Object.keys(reasons).length > 0 && (
                    <section className="rounded-xl border p-4 text-sm">
                        <h2 className="mb-2 font-semibold">Kendala aktivitas</h2>
                        {Object.entries(reasons).map(([name, n]) => <div key={name} className="flex justify-between py-1"><span>{name}</span><span className="font-semibold">{n}</span></div>)}
                    </section>
                )}

                {notes.length > 0 && (
                    <section className="space-y-3 rounded-xl border p-4 text-sm">
                        <h2 className="font-semibold">Catatan terbaru dari SPV</h2>
                        {notes.map((n, i) => (
                            <div key={i}>
                                <p className="text-muted-foreground">{n.date} · {n.unit} · Shift {n.shift} · {n.reason}</p>
                                <p><b>Why</b> {n.why}</p>
                                <p><b>What</b> {n.what}</p>
                                <p><b>Happen</b> {n.happened}</p>
                            </div>
                        ))}
                    </section>
                )}
            </div>
        </AppLayout>
    );
}
EOF

sed -i "s|<th className=\"text-left\">{s.code}</th>|<th className=\"text-left\"><Link className=\"text-blue-600 underline\" href={route('site', { site: s.id, period: filters.period, date: filters.date })}>{s.code}</Link></th>|" $R

php artisan route:clear
npm run build
echo "Selesai."
