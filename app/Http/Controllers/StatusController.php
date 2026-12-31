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
            ->where('u.active', true)->whereIn('sa.activity_id', DB::table('activity_user')->where('user_id', $request->user()->id)->pluck('activity_id'))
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
