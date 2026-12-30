#!/bin/bash
# Jalankan dari folder project: bash tahapA.sh
set -e
P=resources/js/pages/input/index.tsx
[ -f app/Http/Controllers/InputController.php ] || { echo "Jalankan di folder project"; exit 1; }

cat > database/migrations/2026_12_30_000000_add_kendala.php << 'EOF'
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('daily_reports', function (Blueprint $t) {
            $t->text('why')->nullable();
            $t->text('what')->nullable();
            $t->text('happened')->nullable();
        });

        $rename = [
            'Man power: absensi' => 'Manpower: absensi / kurang orang',
            'Man power: anak magang/harian baru' => 'Manpower: anak magang / harian baru',
            'Breakdown' => 'Sistem & peralatan: breakdown',
            'Lain-lain' => 'Lainnya',
        ];
        foreach ($rename as $old => $new) {
            DB::table('reason_categories')->where('name', $old)->update(['name' => $new]);
        }
        foreach ([...array_values($rename), 'Proses & antrean', 'Material & stok'] as $name) {
            DB::table('reason_categories')->updateOrInsert(['name' => $name]);
        }
    }

    public function down(): void
    {
        Schema::table('daily_reports', fn (Blueprint $t) => $t->dropColumn(['why', 'what', 'happened']));
    }
};
EOF

cat > patch.php << 'EOF'
<?php
function patch(string $file, string $pattern, string $new): void
{
    $out = preg_replace_callback($pattern, fn () => $new, file_get_contents($file), 1, $n);
    if (! $n) {
        exit("CEK MANUAL: $pattern tidak ketemu di $file\n");
    }
    file_put_contents($file, $out);
}

$c = 'app/Http/Controllers/InputController.php';
if (! str_contains(file_get_contents($c), 'rows.*.why')) {
    patch($c, "/'r\.comment'\]\)/", "'r.comment', 'r.why', 'r.what', 'r.happened'])");
    patch($c, "/'rows\.\*\.comment' => 'nullable\|string\|max:500',/", <<<'PHP'
'rows.*.comment' => 'nullable|string|max:500',
            'rows.*.why' => 'nullable|string|max:500',
            'rows.*.what' => 'nullable|string|max:500',
            'rows.*.happened' => 'nullable|string|max:1000',
PHP);
    patch($c, '/if \(\$target && .*?\n                \}/s', <<<'PHP'
if ($target && $row['actual'] < $target) {
                    $missing = [];
                    foreach (['reason_category_id', 'why', 'what', 'happened'] as $field) {
                        if (empty($row[$field])) {
                            $missing["rows.$i.$field"] = 'Wajib diisi kalau di bawah target.';
                        }
                    }
                    if ($missing) {
                        throw ValidationException::withMessages($missing);
                    }
                }
PHP);
    patch($c, "/'comment' => \\\$row\['comment'\] \?\? null,/", <<<'PHP'
'comment' => $row['comment'] ?? null,
                    'why' => $row['why'] ?? null,
                    'what' => $row['what'] ?? null,
                    'happened' => $row['happened'] ?? null,
PHP);
}
$s = 'database/seeders/DatabaseSeeder.php';
file_put_contents($s, str_replace("['Man power: absensi', 'Man power: anak magang/harian baru', 'Breakdown', 'Lain-lain']", '[]', file_get_contents($s)));
EOF
php patch.php
rm patch.php

cat > resources/js/components/entry.tsx << 'EOF'
import { useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Row = { unit_id: number; name: string; actual: number | null; target: number | null; reason_category_id: number | null; comment: string | null; why?: string | null; what?: string | null; happened?: string | null };
type Props = { date: string; rows: Row[]; reasons: { id: number; name: string }[] };

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';
const texts = [
    ['why', 'Why: apa penyebabnya?'],
    ['what', 'What: kendalanya apa?'],
    ['happened', 'Happen: kronologinya gimana?'],
] as const;

export default function Entry({ date, rows, reasons }: Props) {
    const form = useForm({
        date,
        rows: rows.map((r) => ({
            unit_id: r.unit_id, actual: String(r.actual ?? ''), reason_category_id: String(r.reason_category_id ?? ''),
            why: r.why ?? '', what: r.what ?? '', happened: r.happened ?? '', comment: r.comment ?? '',
        })),
    });
    const set = (i: number, key: string, value: string) => form.setData('rows', form.data.rows.map((r, n) => (n === i ? { ...r, [key]: value } : r)));
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('input.store'), { preserveScroll: true });
    };
    const errors = form.errors as Record<string, string>;

    return (
        <form onSubmit={submit} className="space-y-3">
            {rows.map((r, i) => {
                const v = form.data.rows[i];
                const filled = v.actual !== '' && !!r.target;
                const pct = filled ? Math.round((Number(v.actual) / r.target!) * 100) : null;
                const short = filled && Number(v.actual) < r.target!;
                const failed = Object.keys(errors).some((k) => k.startsWith(`rows.${i}.`));
                return (
                    <div key={r.unit_id} className="space-y-2 rounded-xl border p-4">
                        <div className="flex items-center justify-between">
                            <span className="font-semibold">{r.name}</span>
                            {pct !== null && <span className={`text-2xl font-bold ${pct >= 100 ? 'text-green-600' : pct >= 90 ? 'text-blue-600' : 'text-amber-600'}`}>{pct}%</span>}
                        </div>
                        <p className="text-muted-foreground text-sm">Target {r.target ?? 'belum diset'}</p>
                        <input className={box} type="number" inputMode="numeric" min="0" placeholder="Hasil aktual" value={v.actual} onChange={(e) => set(i, 'actual', e.target.value)} />
                        {short && (
                            <div className="space-y-2">
                                <p className="rounded-md bg-amber-100 p-2 text-sm font-medium text-amber-900">Kurang {r.target! - Number(v.actual)}. Isi kendalanya ya.</p>
                                <select className={box} value={v.reason_category_id} onChange={(e) => set(i, 'reason_category_id', e.target.value)}>
                                    <option value="">Kategori kendala</option>
                                    {reasons.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                                </select>
                                {texts.map(([key, label]) => (
                                    <textarea key={key} className={box} rows={2} placeholder={label} value={v[key]} onChange={(e) => set(i, key, e.target.value)} />
                                ))}
                                <input className={box} placeholder="Catatan SPV (opsional)" value={v.comment} onChange={(e) => set(i, 'comment', e.target.value)} />
                            </div>
                        )}
                        {failed && <p className="text-sm text-red-600">Lengkapi kategori, Why, What, dan Happen.</p>}
                    </div>
                );
            })}
            <button className="w-full rounded-md bg-blue-700 py-3 font-semibold text-white disabled:opacity-50" disabled={form.processing}>Simpan laporan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}
EOF

sed -i "/^function Entry/,/^}/d" $P
grep -q "components/entry" $P || sed -i "1i import Entry from '@/components/entry';" $P

php artisan migrate
npm run build
echo "Selesai."
