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
    protected function units(Request $request)
    {
        return DB::table('units')
            ->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
            ->where('sa.site_id', $request->user()->site_id)
            ->where('units.shift', $request->user()->shift)
            ->where('units.active', true)->whereIn('sa.activity_id', DB::table('activity_user')->where('user_id', $request->user()->id)->pluck('activity_id'));
    }

    protected function target(int $siteActivity, Request $request, string $date): ?int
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
                ->get(['units.id as unit_id', 'units.name', 'r.actual', 'r.target', 'r.reason_category_id', 'r.comment', 'r.why', 'r.what', 'r.happened'])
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
            'reasons' => DB::table('reason_categories')->where('active', true)->orderBy('id')->get(['id', 'name', 'category']),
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
            'rows.*.why' => 'nullable|string|max:500',
            'rows.*.what' => 'nullable|string|max:500',
            'rows.*.happened' => 'nullable|string|max:1000',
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

                if ($target && $row['actual'] < $target) {
                    $missing = [];
                    foreach (['reason_category_id'] as $field) {
                        if (empty($row[$field])) {
                            $missing["rows.$i.$field"] = 'Wajib diisi kalau di bawah target.';
                        }
                    }
                    if ($missing) {
                        throw ValidationException::withMessages($missing);
                    }
                }

                DB::table('daily_reports')->updateOrInsert($key, [
                    'actual' => $row['actual'],
                    'target' => $target,
                    'reason_category_id' => $reason,
                    'comment' => $row['comment'] ?? null,
                    'why' => $row['why'] ?? null,
                    'what' => $row['what'] ?? null,
                    'happened' => $row['happened'] ?? null,
                    'input_by' => $request->user()->id,
                    'updated_at' => now(),
                ] + ($old ? [] : ['created_at' => now()]));
            }
        });

        return back();
    }
}
