import { useForm } from '@inertiajs/react';
import { FormEvent, useState } from 'react';

type Reason = { id: number; name: string; category: string };
type Row = { unit_id: number; name: string; actual: number | null; target: number | null; reason_category_id: number | null; comment: string | null; why?: string | null; what?: string | null; happened?: string | null };

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';

export default function Entry({ date, rows, reasons }: { date: string; rows: Row[]; reasons: Reason[] }) {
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
            {rows.map((r, i) => {
                const v = form.data.rows[i];
                const filled = v.actual !== '' && !!r.target;
                const pct = filled ? Math.round((Number(v.actual) / r.target!) * 100) : null;
                const short = filled && Number(v.actual) < r.target!;
                return (
                    <div key={r.unit_id} className="space-y-2 rounded-xl border p-4">
                        <div className="flex items-center justify-between">
                            <span className="font-semibold">{r.name}</span>
                            {pct !== null && <span className={`text-2xl font-bold ${pct >= 100 ? 'text-green-600' : pct >= 90 ? 'text-blue-600' : 'text-amber-600'}`}>{pct}%</span>}
                        </div>
                        <p className="text-muted-foreground text-sm">Target {r.target ?? 'belum diset'}</p>
                        <input className={box} type="number" inputMode="numeric" min="0" placeholder="Hasil aktual" value={v.actual} onChange={(e) => set(i, { actual: e.target.value })} />
                        {short && (
                            <div className="space-y-2">
                                <p className="rounded-md bg-amber-100 p-2 text-sm font-medium text-amber-900">Kenapa belum achieve? (kurang {r.target! - Number(v.actual)})</p>
                                <select className={box} value={picked[i]} onChange={(e) => { setPicked(picked.map((c, n) => (n === i ? e.target.value : c))); set(i, { reason_category_id: '' }); }}>
                                    <option value="">Pilih kategori</option>
                                    {categories.map((c) => <option key={c}>{c}</option>)}
                                </select>
                                <select className={box} disabled={!picked[i]} value={v.reason_category_id} onChange={(e) => set(i, { reason_category_id: e.target.value })}>
                                    <option value="">Pilih sub kategori</option>
                                    {reasons.filter((x) => x.category === picked[i]).map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                                </select>
                                <textarea className={box} rows={2} placeholder="Notes (opsional)" value={v.comment} onChange={(e) => set(i, { comment: e.target.value })} />
                                <details className="text-sm">
                                    <summary className="cursor-pointer">Why / What / Happen (opsional)</summary>
                                    {(['why', 'what', 'happened'] as const).map((key) => (
                                        <textarea key={key} className={`${box} mt-2`} rows={2} placeholder={key === 'happened' ? 'Happen' : key === 'why' ? 'Why' : 'What'} value={v[key]} onChange={(e) => set(i, { [key]: e.target.value })} />
                                    ))}
                                </details>
                            </div>
                        )}
                        {errors[`rows.${i}.reason_category_id`] && <p className="text-sm text-red-600">Pilih kategori dan sub kategori.</p>}
                    </div>
                );
            })}
            <button className="w-full rounded-md bg-blue-700 py-3 font-semibold text-white disabled:opacity-50" disabled={form.processing}>Simpan laporan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}
