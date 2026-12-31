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
            ->get(['r.date', 'r.actual', 'r.target', 'r.why', 'r.what', 'r.happened', 'r.comment', 'rc.name as reason',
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
        $names = DB::table('activities')->where('active', true)->orderBy('sort')->pluck('name', 'id');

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
            'activity' => DB::table('activities')->where('active', true)->where('id', $activity)->value('name'),
            'pct' => $reports->isEmpty() ? null : $this->pct($reports),
            'units' => $units,
            'last' => $last,
            'reasons' => $reports->whereNotNull('reason')->countBy('reason')->sortDesc(),
            'notes' => $reports->whereNotNull('reason')->take(5)->values(),
        ]);
    }
}
