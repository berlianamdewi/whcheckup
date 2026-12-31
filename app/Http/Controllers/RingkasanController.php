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
            'activities' => DB::table('activities')->where('active', true)->orderBy('sort')->get(['id', 'name']),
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
