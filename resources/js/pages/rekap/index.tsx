import { blankRekap, readRekap, RekapRow } from '@/lib/rekap';
import AppLayout from '@/layouts/app-layout';
import { Head, router, usePage } from '@inertiajs/react';
import { useState } from 'react';

const box = 'w-full rounded-md border bg-background px-3 py-2 text-base';

export default function Rekap({ activities }: { activities: { id: number; name: string }[] }) {
    const [activity, setActivity] = useState('');
    const [rows, setRows] = useState<RekapRow[]>([]);
    const [message, setMessage] = useState('');
    const errors = Object.values((usePage().props.errors ?? {}) as Record<string, string>);
    const save = () =>
        router.post(route('rekap.save'), { activity_id: activity, rows }, {
            preserveState: true,
            onSuccess: () => { setMessage(`${rows.length} data tersimpan.`); setRows([]); },
        });

    return (
        <AppLayout>
            <Head title="Impor Excel" />
            <div className="mx-auto w-full max-w-2xl space-y-3 p-4">
                <h1 className="text-xl font-semibold">Impor Excel</h1>
                <button type="button" className="rounded-md border px-4 py-2 text-sm font-medium" onClick={blankRekap}>Unduh template</button>
                <select className={box} value={activity} onChange={(e) => setActivity(e.target.value)}>
                    <option value="">Rekap ini untuk kegiatan apa?</option>
                    {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                </select>
                <input className={box} type="file" accept=".xlsx" onChange={async (e) => {
                    const file = e.target.files?.[0];
                    if (!file) return;
                    const found = await readRekap(file);
                    setRows(found);
                    setMessage(found.length ? '' : 'Tidak terbaca. Pastikan ada kolom DATE dan baris TEAM di atasnya.');
                    e.target.value = '';
                }} />
                {message && <p className="rounded-md bg-blue-100 p-3 text-sm text-blue-900">{message}</p>}
                {errors.length > 0 && <p className="text-sm text-red-600">{errors[0]}</p>}
                {rows.length > 0 && (
                    <>
                        <p className="text-sm">{rows.length} data terbaca: {[...new Set(rows.map((r) => r.unit))].join(', ')}. Cek dulu sebelum disimpan.</p>
                        <div className="max-h-96 overflow-auto rounded-xl border">
                            <table className="w-full text-left text-sm">
                                <thead><tr>{['Tanggal', 'Tim', 'Hasil', 'Target'].map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                                <tbody>
                                    {rows.map((r) => (
                                        <tr key={`${r.date}-${r.unit}`} className="border-t"><td className="p-2">{r.date}</td><td className="p-2">{r.unit}</td><td className="p-2">{r.actual}</td><td className="p-2">{r.target}</td></tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                        <button type="button" disabled={!activity} onClick={save} className="w-full rounded-md bg-blue-700 py-3 font-semibold text-white disabled:opacity-50">
                            {activity ? `Simpan ${rows.length} data` : 'Pilih kegiatan dulu'}
                        </button>
                    </>
                )}
            </div>
        </AppLayout>
    );
}
