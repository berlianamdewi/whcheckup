<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Inertia\Inertia;

class AdminController extends Controller
{
    public function index()
    {
        return Inertia::render('admin/index', [
            'sites' => DB::table('sites')->orderBy('code')->get(),
            'activities' => DB::table('activities')->where('active', true)->orderBy('sort')->get(),
            'users' => DB::table('users')->orderBy('name')->get(['id', 'name', 'email', 'role', 'site_id', 'shift']),
            'targets' => DB::table('targets as t')
                ->join('site_activities as sa', 'sa.id', '=', 't.site_activity_id')
                ->join('sites as s', 's.id', '=', 'sa.site_id')
                ->join('activities as a', 'a.id', '=', 'sa.activity_id')
                ->orderBy('s.code')->orderBy('a.sort')->orderByDesc('t.effective_from')
                ->get(['t.id', 's.code', 'a.name', 'sa.variant', 't.weekday', 't.saturday', 't.effective_from']),
        ]);
    }

    public function saveUser(Request $request, ?int $id = null)
    {
        $data = $request->validate([
            'name' => 'required|string|max:100',
            'email' => ['required', 'email', Rule::unique('users')->ignore($id)],
            'password' => [$id ? 'nullable' : 'required', 'string', 'min:8'],
            'role' => 'required|in:admin,spv,kepala_site,nasional',
            'site_id' => 'nullable|required_if:role,spv,kepala_site|exists:sites,id',
            'shift' => 'nullable|required_if:role,spv|integer|between:1,3',
        ]);

        abort_if($id === $request->user()->id && $data['role'] !== 'admin', 422, 'Tidak bisa mengubah role sendiri');

        if (! in_array($data['role'], ['spv', 'kepala_site'])) {
            $data['site_id'] = null;
        }
        if ($data['role'] !== 'spv') {
            $data['shift'] = null;
        }
        if (empty($data['password'])) {
            unset($data['password']);
        } else {
            $data['password'] = Hash::make($data['password']);
        }
        $data['updated_at'] = now();

        if ($id) {
            DB::table('users')->where('id', $id)->update($data);
        } else {
            DB::table('users')->insert($data + ['email_verified_at' => now(), 'created_at' => now()]);
        }

        return back();
    }

    public function saveTarget(Request $request)
    {
        $data = $request->validate([
            'site_id' => 'required|exists:sites,id',
            'activity_id' => 'required|exists:activities,id',
            'variant' => 'nullable|in:Gulung,Peti,HPL,ACP',
            'weekday' => 'required|integer|min:1',
            'saturday' => 'required|integer|min:0',
            'effective_from' => 'required|date',
        ]);

        $key = ['site_id' => $data['site_id'], 'activity_id' => $data['activity_id'], 'variant' => $data['variant'] ?? ''];
        $siteActivity = DB::table('site_activities')->where($key)->value('id')
            ?? DB::table('site_activities')->insertGetId($key);

        DB::table('targets')->updateOrInsert(
            ['site_activity_id' => $siteActivity, 'shift' => null, 'effective_from' => $data['effective_from']],
            ['weekday' => $data['weekday'], 'saturday' => $data['saturday']],
        );

        return back();
    }
}
