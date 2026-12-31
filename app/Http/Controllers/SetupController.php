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
            'activities' => DB::table('activities')->where('active', true)->whereIn('id', DB::table('activity_user')->where('user_id', $user->id)->pluck('activity_id'))->orderBy('sort')->get(['id', 'name']),
            'units' => DB::table('units')
                ->join('site_activities as sa', 'sa.id', '=', 'units.site_activity_id')
                ->join('activities as a', 'a.id', '=', 'sa.activity_id')
                ->where('sa.site_id', $user->site_id)->where('units.shift', $user->shift)->where('units.active', true)->whereIn('sa.activity_id', DB::table('activity_user')->where('user_id', $request->user()->id)->pluck('activity_id'))
                ->orderBy('a.sort')->orderBy('units.name')
                ->get(['units.id', 'units.name', 'a.name as activity', 'sa.variant', 'sa.unit_type', 'sa.uom']),
        ]);
    }

    public function store(Request $request)
    {
        $user = $request->user();
        $data = $request->validate([
            'activity_id' => ['required', \Illuminate\Validation\Rule::exists('activity_user', 'activity_id')->where('user_id', $user->id)],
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
            ->where('units.shift', $request->user()->shift)();
        abort_unless($unit, 403);
        DB::table('units')->where('id', $id)->update(['active' => false]);

        return back();
    }
}
