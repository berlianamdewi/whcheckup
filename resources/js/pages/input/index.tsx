import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Row = { unit_id: number; name: string; actual: number | null; target: number | null; reason_category_id: number | null; comment: string | null };
type Props = {
    site: string; shift: number; date: string; selected: number | null; rows: Row[];
    activities: { id: number; name: string; variant: string; total: number; filled: number }[];
    reasons: { id: number; name: string }[];
};

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';

function Entry({ date, rows, reasons }: Pick<Props, 'date' | 'rows' | 'reasons'>) {
    const form = useForm({
        date,
        rows: rows.map((r) => ({ unit_id: r.unit_id, actual: String(r.actual ?? ''), reason_category_id: String(r.reason_category_id ?? ''), comment: r.comment ?? '' })),
    });
    const set = (i: number, key: 'actual' | 'reason_category_id' | 'comment', value: string) =>
        form.setData('rows', form.data.rows.map((r, n) => (n === i ? { ...r, [key]: value } : r)));
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('input.store'), { preserveScroll: true });
    };
    const errors = form.errors as Record<string, string>;

    return (
        <form onSubmit={submit} className="space-y-3">
            {rows.map((r, i) => {
                const value = form.data.rows[i];
                const differs = !!r.target && value.actual !== '' && Number(value.actual) !== r.target;
                return (
                    <div key={r.unit_id} className="space-y-2 rounded-lg border p-3">
                        <div className="flex justify-between text-sm">
                            <span className="font-medium">{r.name}</span>
                            <span className="text-muted-foreground">Target {r.target ?? 'belum diset'}</span>
                        </div>
                        <input className={box} type="number" inputMode="numeric" min="0" placeholder="Aktual" value={value.actual} onChange={(e) => set(i, 'actual', e.target.value)} />
                        {differs && (
                            <>
                                <select className={box} value={value.reason_category_id} onChange={(e) => set(i, 'reason_category_id', e.target.value)}>
                                    <option value="">Pilih reason</option>
                                    {reasons.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                                </select>
                                <input className={box} placeholder="Komentar (opsional)" value={value.comment} onChange={(e) => set(i, 'comment', e.target.value)} />
                            </>
                        )}
                        <p className="text-sm text-red-600">{errors[`rows.${i}.reason_category_id`] ?? errors[`rows.${i}.actual`]}</p>
                    </div>
                );
            })}
            <button className="w-full rounded-md bg-primary py-3 text-primary-foreground disabled:opacity-50" disabled={form.processing}>Simpan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}

export default function Input({ site, shift, date, selected, activities, rows, reasons }: Props) {
    return (
        <AppLayout>
            <Head title="Input harian" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Input harian · {site} · Shift {shift}</h1>
                <Link className="block text-sm underline" href={route('status', { date })}>Kehadiran</Link>
                <Link className="block text-sm underline" href={route('setup')}>Atur unit</Link>
                <input className={box} type="date" value={date} onChange={(e) => e.target.value && router.get(route('input'), { date: e.target.value })} />
                {selected ? (
                    <>
                        <Link className="text-sm underline" href={route('input', { date })}>← Semua aktivitas</Link>
                        <Entry key={`${selected}-${date}`} date={date} rows={rows} reasons={reasons} />
                    </>
                ) : (
                    <div className="divide-y rounded-lg border">
                        {activities.length === 0 && <p className="p-3 text-sm">Belum ada unit untuk site dan shift ini.</p>}
                        {activities.map((a) => (
                            <Link key={a.id} className="flex justify-between p-3" href={route('input', { date, sa: a.id })}>
                                <span>{a.name} {a.variant}</span>
                                <span className="text-sm text-muted-foreground">{a.filled}/{a.total} terisi</span>
                            </Link>
                        ))}
                    </div>
                )}
            </div>
        </AppLayout>
    );
}
