import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Unit = { id: number; name: string; activity: string; variant: string; unit_type: string | null; uom: string | null };
const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';
const levels: Record<string, string> = { person: 'Orang', team: 'Tim', line: 'Line', shift: 'Satu shift' };

export default function Setup({ activities, units }: { activities: { id: number; name: string }[]; units: Unit[] }) {
    const form = useForm({ activity_id: '', variant: '', unit_type: 'person', uom: '', names: '' });
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('setup.store'), { preserveScroll: true, onSuccess: () => form.reset('names') });
    };

    return (
        <AppLayout>
            <Head title="Atur unit" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Atur unit</h1>
                <Link className="text-sm underline" href={route('input')}>← Input harian</Link>
                <form onSubmit={submit} className="space-y-2">
                    <select className={box} value={form.data.activity_id} onChange={(e) => form.setData('activity_id', e.target.value)}>
                        <option value="">Pilih aktivitas</option>
                        {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                    </select>
                    <select className={box} value={form.data.variant} onChange={(e) => form.setData('variant', e.target.value)}>
                        <option value="">Tanpa varian</option>
                        {['Gulung', 'Peti', 'HPL', 'ACP'].map((v) => <option key={v}>{v}</option>)}
                    </select>
                    <select className={box} value={form.data.unit_type} onChange={(e) => form.setData('unit_type', e.target.value)}>
                        {Object.entries(levels).map(([value, label]) => <option key={value} value={value}>Input per: {label}</option>)}
                    </select>
                    <input className={box} placeholder="Satuan (lembar, pcs, dll.)" value={form.data.uom} onChange={(e) => form.setData('uom', e.target.value)} />
                    <textarea className={box} rows={4} placeholder={'Satu baris satu unit\nContoh tim: Team 1: Budi, Andi'} value={form.data.names} onChange={(e) => form.setData('names', e.target.value)} />
                    <p className="text-sm text-red-600">{Object.values(form.errors).join(' ')}</p>
                    <button className="w-full rounded-md bg-primary py-3 text-primary-foreground" disabled={form.processing}>Tambah</button>
                </form>
                <ul className="divide-y rounded-lg border text-sm">
                    {units.map((u) => (
                        <li key={u.id} className="flex justify-between gap-2 p-3">
                            <span>{u.activity} {u.variant} · {u.name} <span className="text-muted-foreground">({levels[u.unit_type ?? ''] ?? '-'}, {u.uom ?? '-'})</span></span>
                            <button className="underline" onClick={() => window.confirm(`Nonaktifkan ${u.name}?`) && router.delete(route('setup.deactivate', u.id), { preserveScroll: true })}>Nonaktifkan</button>
                        </li>
                    ))}
                </ul>
            </div>
        </AppLayout>
    );
}
