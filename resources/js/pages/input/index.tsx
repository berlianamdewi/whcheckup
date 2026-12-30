import Entry from '@/components/entry';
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


export default function Input({ site, shift, date, selected, activities, rows, reasons }: Props) {
    return (
        <AppLayout>
            <Head title="Input harian" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Input harian · {site} · Shift {shift}</h1>
                <Link className="block text-sm underline" href={route('import')}>Impor Excel</Link>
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
