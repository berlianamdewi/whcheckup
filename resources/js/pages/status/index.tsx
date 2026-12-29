import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Person = { name: string; status: string | null };
const box = 'rounded-md border bg-background px-3 py-2 text-base';
const options = { hadir: 'Hadir', sakit: 'Sakit', cuti: 'Cuti', izin: 'Izin', tugas_lain: 'Tugas lain' };

function Entry({ date, people }: { date: string; people: Person[] }) {
    const form = useForm({ date, people: people.map((p) => ({ name: p.name, status: p.status ?? 'hadir' })) });
    const submit = (e: FormEvent) => {
        e.preventDefault();
        form.post(route('status.store'), { preserveScroll: true });
    };

    return (
        <form onSubmit={submit} className="space-y-2">
            {form.data.people.map((p, i) => (
                <label key={p.name} className="flex items-center justify-between gap-2 rounded-lg border p-3">
                    <span>{p.name}</span>
                    <select className={box} value={p.status} onChange={(e) => form.setData('people', form.data.people.map((x, n) => (n === i ? { ...x, status: e.target.value } : x)))}>
                        {Object.entries(options).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
                    </select>
                </label>
            ))}
            <button className="w-full rounded-md bg-primary py-3 text-primary-foreground" disabled={form.processing}>Simpan</button>
            {form.recentlySuccessful && <p className="text-sm text-green-600">Tersimpan.</p>}
        </form>
    );
}

export default function Status({ date, people }: { date: string; people: Person[] }) {
    return (
        <AppLayout>
            <Head title="Kehadiran" />
            <div className="mx-auto w-full max-w-xl space-y-4 p-4">
                <h1 className="text-xl font-semibold">Kehadiran</h1>
                <Link className="text-sm underline" href={route('input', { date })}>← Input harian</Link>
                <input className={`${box} w-full`} type="date" value={date} onChange={(e) => e.target.value && router.get(route('status'), { date: e.target.value })} />
                {people.length === 0 ? <p className="text-sm">Belum ada anggota. Tambah dulu di Atur unit.</p> : <Entry key={date} date={date} people={people} />}
            </div>
        </AppLayout>
    );
}
