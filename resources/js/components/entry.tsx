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
