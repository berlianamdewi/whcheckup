<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;

class ImportController extends InputController
{
    private const HEAD = ['unit_id', 'tanggal', 'aktivitas', 'unit', 'target', 'aktual', 'kategori', 'why', 'what', 'happen', 'catatan'];

    private function page(array $extra = [])
    {
        return Inertia::render('import/index', $extra + [
            'reasons' => DB::table('reason_categories')->where('active', true)->pluck('name'),
            'preview' => [],
            'saved' => null,
        ]);
    }

    public function show()
    {
        return $this->page();
    }

    // Template sudah berisi unit milik SPV, jadi nama nggak perlu diketik
    public function template(Request $request)
    {
        $date = $request->validate(['date' => 'required|date_format:Y-m-d'])['date'];
        $units = $this->units($request)->join('activities as a', 'a.id', '=', 'sa.activity_id')
            ->orderBy('a.sort')->orderBy('units.name')
            ->get(['units.id', 'units.name', 'a.name as activity', 'sa.variant', 'sa.id as sa_id']);

        return response()->streamDownload(function () use ($units, $request, $date) {
            $out = fopen('php://output', 'w');
            fwrite($out, "\xEF\xBB\xBF");
            fputcsv($out, self::HEAD, ';', '"', '');
            foreach ($units as $u) {
                $target = $this->target($u->sa_id, $request, $date);
                fputcsv($out, [$u->id, $date, trim("$u->activity $u->variant"), $u->name, $target, '', '', '', '', '', ''], ';', '"', '');
            }
        }, "laporan-$date.csv");
    }

    public function run(Request $request)
    {
        $data = $request->validate(['csv' => 'required|string|max:500000', 'confirm' => 'boolean']);
        $handle = fopen('php://temp', 'r+');
        fwrite($handle, preg_replace('/^\xEF\xBB\xBF/', '', $data['csv']));
        rewind($handle);
        $first = (string) fgets($handle);
        $delimiter = str_contains($first, ';') ? ';' : (str_contains($first, "\t") ? "\t" : ',');

        $reasons = DB::table('reason_categories')->where('active', true)->pluck('id', 'name')
            ->mapWithKeys(fn ($id, $name) => [mb_strtolower($name) => $id]);
        $rows = [];
        $seen = [];
        $line = 1;

        while (($cells = fgetcsv($handle, null, $delimiter, '"', '')) !== false) {
            $line++;
            $r = array_combine(self::HEAD, array_map(fn ($v) => trim((string) $v), array_slice(array_pad($cells, 11, ''), 0, 11)));
            if ($r['aktual'] === '') {
                continue; // belum diisi
            }
            $errors = [];
            $unit = $this->units($request)->where('units.id', (int) $r['unit_id'])->first(['sa.id as sa_id', 'units.name']);
            if (! $unit) {
                $errors[] = 'unit tidak dikenal';
            }

            // Excel sering mengubah format tanggal
            $date = null;
            foreach (['Y-m-d', 'd/m/Y', 'd-m-Y'] as $format) {
                if (Carbon::hasFormat($r['tanggal'], $format)) {
                    $date = Carbon::createFromFormat($format, $r['tanggal'])->toDateString();
                    break;
                }
            }
            if (! $date || $date > now('Asia/Jakarta')->toDateString()) {
                $errors[] = 'tanggal salah';
            }

            $raw = preg_match('/^\d{1,3}([.,]\d{3})+$/', $r['aktual']) ? str_replace(['.', ','], '', $r['aktual']) : $r['aktual'];
            $actual = ctype_digit($raw) && strlen($raw) <= 8 ? (int) $raw : null;
            if ($actual === null) {
                $errors[] = 'aktual harus angka';
            }

            $key = "{$r['unit_id']}|$date";
            if (isset($seen[$key])) {
                $errors[] = 'baris dobel';
            }
            $seen[$key] = true;

            $old = $unit && $date ? DB::table('daily_reports')->where('unit_id', $r['unit_id'])->where('date', $date)->first() : null;
            $target = $old->target ?? ($unit && $date ? $this->target($unit->sa_id, $request, $date) : null);
            $reason = $reasons[mb_strtolower($r['kategori'])] ?? null;
            if ($r['kategori'] !== '' && ! $reason) {
                $errors[] = 'kategori tidak ada di daftar';
            }
            if ($target && $actual !== null && $actual < $target && (! $reason || $r['why'] === '' || $r['what'] === '' || $r['happen'] === '')) {
                $errors[] = 'di bawah target: isi kategori, why, what, happen';
            }

            $rows[] = [
                'line' => $line, 'date' => $date, 'unit' => $unit->name ?? $r['unit'], 'target' => $target, 'actual' => $r['aktual'],
                'error' => implode(', ', $errors),
                'save' => $errors ? null : [
                    'key' => ['unit_id' => (int) $r['unit_id'], 'date' => $date],
                    'values' => ['actual' => $actual, 'target' => $target, 'reason_category_id' => $reason,
                        'why' => $r['why'] ?: null, 'what' => $r['what'] ?: null, 'happened' => $r['happen'] ?: null,
                        'comment' => $r['catatan'] ?: null],
                    'exists' => (bool) $old,
                ],
            ];
        }

        $valid = $rows && collect($rows)->every(fn ($r) => $r['error'] === '');
        if ($request->boolean('confirm') && $valid) {
            DB::transaction(function () use ($rows, $request) {
                foreach ($rows as ['save' => $s]) {
                    DB::table('daily_reports')->updateOrInsert($s['key'], $s['values']
                        + ['input_by' => $request->user()->id, 'updated_at' => now()]
                        + ($s['exists'] ? [] : ['created_at' => now()]));
                }
            });

            return $this->page(['saved' => count($rows)]);
        }

        return $this->page([
            'preview' => array_map(fn ($r) => collect($r)->except('save'), $rows),
            'saved' => $rows ? null : 0,
        ]);
    }
}
