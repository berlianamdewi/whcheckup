#!/bin/bash
# Jalankan dari folder project: bash tabel.sh
set -e
[ -f resources/js/components/entry.tsx ] || { echo "Jalankan di folder project"; exit 1; }

cat > resources/js/components/entry.tsx << 'EOF'
import { useForm } from '@inertiajs/react';
import { FormEvent, Fragment, useState } from 'react';

type Reason = { id: number; name: string; category: string };
type Row = { unit_id: number; name: string; actual: number | null; target: number | null; reason_category_id: number | null; comment: string | null; why?: string | null; what?: string | null; happened?: string | null };

const box = 'w-full rounded-md border bg-background px-2 py-1.5 text-sm';
const num = (n: number) => n.toLocaleString('id-ID');

export default function Entry({ date, rows: input, reasons }: { date: string; rows: Row[]; reasons: Reason[] }) {
    const [rows] = useState(() => [...input].sort((a, b) => a.name.localeCompare(b.name, 'id', { numeric: true })));
    const form = useForm({
        date,
        rows: rows.map((r) => ({
            unit_id: r.unit_id, actual: String(r.actual ?? ''), reason_category_id: String(r.reason_category_id ?? ''),
            why: r.why ?? '', what: r.what ?? '', happened: r.happened ?? '', comment: r.comment ?? '',
        })),
    });
    const [picked, setPicked] = useState(rows.map((r) => reasons.find((x) => x.id === r.reason_category_id)?.category ?? ''));
    const set = (i: number, change: object) => form.setData('rows', form.data.rows.map((r, n) => (n === i ? { ...r, ...change } : r)));
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('input.store'), { preserveScroll: true });
    };
    const errors = form.errors as Record<string, string>;
    const categories = [...new Set(reasons.map((r) => r.category))];

    return (
        <form onSubmit={submit} className="space-y-3">
            <div className="overflow-x-auto rounded-xl border">
                <table className="w-full text-sm">
                    <thead className="bg-muted">
                        <tr>
                            <th className="p-2 text-left">Tim / unit</th>
                            <th className="p-2 text-right">Target</th>
                            <th className="w-36 p-2 text-left">Hasil</th>
                            <th className="p-2 text-right">%</th>
                        </tr>
                    </thead>
                    <tbody>
                        {rows.map((r, i) => {
                            const v = form.data.rows[i];
                            const filled = v.actual !== '' && !!r.target;
                            const pct = filled ? Math.round((Number(v.actual) / r.target!) * 100) : null;
                            const short = filled && Number(v.actual) < r.target!;
                            return (
                                <Fragment key={r.unit_id}>
                                    <tr className="border-t">
                                        <td className="p-2 font-medium">{r.name}</td>
                                        <td className="p-2 text-right">{r.target === null ? '–' : num(r.target)}</td>
                                        <td className="p-2"><input className={box} type="number" inputMode="numeric" min="0" aria-label={`Hasil ${r.name}`} value={v.actual} onChange={(e) => set(i, { actual: e.target.value })} /></td>
                                        <td className={`p-2 text-right font-bold ${pct === null ? '' : pct >= 100 ? 'text-green-600' : pct >= 90 ? 'text-blue-600' : 'text-amber-600'}`}>{pct === null ? '–' : `${pct}%`}</td>
                                    </tr>
                                    {short && (
                                        <tr className="bg-amber-50 dark:bg-amber-950/30">
                                            <td colSpan={4} className="space-y-2 p-2">
                                                <div className="grid gap-2 md:grid-cols-3">
                                                    <select className={box} value={picked[i]} onChange={(e) => { setPicked(picked.map((c, n) => (n === i ? e.target.value : c))); set(i, { reason_category_id: '' }); }}>
                                                        <option value="">Kategori (kurang {num(r.target! - Number(v.actual))})</option>
                                                        {categories.map((c) => <option key={c}>{c}</option>)}
                                                    </select>
                                                    <select className={box} disabled={!picked[i]} value={v.reason_category_id} onChange={(e) => set(i, { reason_category_id: e.target.value })}>
                                                        <option value="">Sub kategori</option>
                                                        {reasons.filter((x) => x.category === picked[i]).map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                                                    </select>
                                                    <input className={box} placeholder="Notes (opsional)" value={v.comment} onChange={(e) => set(i, { comment: e.target.value })} />
                                                </div>
                                                <details>
                                                    <summary className="cursor-pointer text-xs">Why / What / Happen (opsional)</summary>
                                                    <div className="mt-2 grid gap-2 md:grid-cols-3">
                                                        {([['why', 'Why'], ['what', 'What'], ['happened', 'Happen']] as const).map(([key, label]) => (
                                                            <input key={key} className={box} placeholder={label} value={v[key]} onChange={(e) => set(i, { [key]: e.target.value })} />
                                                        ))}
                                                    </div>
                                                </details>
                                                {errors[`rows.${i}.reason_category_id`] && <p className="text-red-600">Pilih kategori dan sub kategori.</p>}
                                            </td>
                                        </tr>
                                    )}
                                </Fragment>
                            );
                        })}
                    </tbody>
                </table>
            </div>
            <button className="w-full rounded-md bg-blue-700 py-3 font-semibold text-white disabled:opacity-50" disabled={form.processing}>Simpan laporan</button>
            {Object.keys(errors).length > 0 && <p className="text-sm text-red-600">Belum tersimpan, cek baris yang kuning.</p>}
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}
EOF
sed -i 's/max-w-xl/max-w-4xl/' resources/js/pages/input/index.tsx

cat > resources/js/components/tables.tsx << 'EOF'
type User = { id: number; name: string; email: string; role: string; site_id: number | null; shift: number | null };
type Target = { id: number; code: string; name: string; variant: string; weekday: number; saturday: number; effective_from: string };

function Table({ head, rows }: { head: string[]; rows: { key: number; cells: React.ReactNode[] }[] }) {
    return (
        <div className="overflow-x-auto rounded-xl border">
            <table className="w-full text-left text-sm">
                <thead className="bg-muted"><tr>{head.map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                <tbody>
                    {rows.map((r) => <tr key={r.key} className="border-t">{r.cells.map((c, i) => <td key={i} className="p-2">{c}</td>)}</tr>)}
                </tbody>
            </table>
        </div>
    );
}

export function UserTable({ users, sites, onEdit }: { users: User[]; sites: { id: number; code: string }[]; onEdit: (u: User) => void }) {
    return (
        <Table head={['Nama', 'Email', 'Role', 'Site', 'Shift', '']} rows={users.map((u) => ({
            key: u.id,
            cells: [u.name, u.email, u.role, sites.find((s) => s.id === u.site_id)?.code ?? '–', u.shift ?? '–',
                <button type="button" className="text-blue-600 underline" onClick={() => onEdit(u)}>Edit</button>],
        }))} />
    );
}

export function TargetTable({ targets }: { targets: Target[] }) {
    return (
        <Table head={['Site', 'Kegiatan', 'Senin–Jumat', 'Sabtu', 'Mulai']} rows={targets.map((t) => ({
            key: t.id,
            cells: [t.code, `${t.name} ${t.variant}`, t.weekday, t.saturday, t.effective_from],
        }))} />
    );
}
EOF

cat > patch.php << 'EOF'
<?php
$f = 'resources/js/pages/admin/index.tsx';
$s = file_get_contents($f);
if (str_contains($s, 'UserTable')) {
    exit(0);
}
$s = preg_replace('/<ul [^>]*>\s*\{users\.map.*?<\/ul>/s', "<UserTable users={users} sites={sites} onEdit={(u) => { user.setData({ id: u.id, name: u.name, email: u.email, password: '', role: u.role, site_id: String(u.site_id ?? ''), shift: String(u.shift ?? 1) }); window.scrollTo(0, 0); }} />", $s, 1, $a);
$s = preg_replace('/<ul [^>]*>\s*\{targets\.map.*?<\/ul>/s', '<TargetTable targets={targets} />', $s, 1, $b);
if (! $a || ! $b) {
    exit("CEK MANUAL: daftar di halaman admin tidak ketemu\n");
}
file_put_contents($f, "import { TargetTable, UserTable } from '@/components/tables';\n".$s);
EOF
php patch.php
rm patch.php
npm run build
echo "Selesai."
