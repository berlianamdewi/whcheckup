import { downloadTemplate, excelToCsv } from '@/lib/excel';
import AppLayout from '@/layouts/app-layout';
import { Head, Link, router, useForm } from '@inertiajs/react';
import { useState } from 'react';

type Row = { line: number; date: string | null; unit: string; target: number | null; actual: string; error: string };
const box = 'w-full rounded-md border bg-background px-3 py-2 text-sm';

export default function Import({ reasons, preview, saved }: { reasons: string[]; preview: Row[]; saved: number | null }) {
    const [date, setDate] = useState(new Date().toLocaleDateString('en-CA'));
    const [csv, setCsv] = useState('');
    const { processing } = useForm({});
    const send = (text: string, confirm: boolean) => router.post(route('import.run'), { csv: text, confirm }, { preserveState: true, preserveScroll: true });
    const valid = preview.length > 0 && preview.every((r) => !r.error);

    return (
        <AppLayout>
            <Head title="Impor Excel" />
            <div className="mx-auto w-full max-w-3xl space-y-4 p-4">
                <Link className="text-sm underline" href={route('input')}>← Input manual</Link>
                <h1 className="text-xl font-semibold">Impor Excel</h1>

                <section className="space-y-2 rounded-xl border p-4">
                    <h2 className="font-semibold">1. Unduh template</h2>
                    <input className={box} type="date" value={date} onChange={(e) => setDate(e.target.value)} />
                    <button type="button" className="inline-block rounded-md border px-4 py-2 text-sm font-medium" onClick={() => downloadTemplate(route('import.template', { date }), `laporan-${date}.xlsx`)}>Unduh template</button>
                    <p className="text-muted-foreground text-sm">Isi kolom aktual di Excel, lalu simpan. Kolom kategori diisi sub kategori, persis seperti pilihan di form ({reasons.length} pilihan).</p>
                </section>

                <section className="space-y-2 rounded-xl border p-4">
                    <h2 className="font-semibold">2. Unggah dan periksa</h2>
                    <input className={box} type="file" accept=".xlsx" onChange={async (e) => {
                        const file = e.target.files?.[0];
                        if (!file) return;
                        const text = await excelToCsv(file);
                        setCsv(text);
                        send(text, false);
                        e.target.value = '';
                    }} />
                </section>

                {saved !== null && <p className="rounded-md bg-green-100 p-3 text-sm text-green-800">{saved ? `${saved} laporan berhasil diimpor.` : 'Tidak ada baris yang kolom aktualnya terisi.'}</p>}

                {preview.length > 0 && (
                    <section className="space-y-3 rounded-xl border p-4">
                        <div className="overflow-x-auto">
                            <table className="w-full text-left text-sm">
                                <thead><tr>{['Baris', 'Tanggal', 'Unit', 'Target', 'Aktual', 'Status'].map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                                <tbody>
                                    {preview.map((r) => (
                                        <tr key={r.line} className="border-t">
                                            <td className="p-2">{r.line}</td><td className="p-2">{r.date ?? '-'}</td><td className="p-2">{r.unit}</td>
                                            <td className="p-2">{r.target ?? '-'}</td><td className="p-2">{r.actual}</td>
                                            <td className={`p-2 ${r.error ? 'text-red-600' : 'text-green-600'}`}>{r.error || 'Valid'}</td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                        <button className="rounded-md bg-blue-700 px-4 py-2 text-sm font-semibold text-white disabled:opacity-50" disabled={!valid || processing} onClick={() => send(csv, true)}>Impor {preview.length} laporan</button>
                        {!valid && <p className="text-sm text-red-600">Perbaiki baris yang merah di file, lalu unggah ulang.</p>}
                    </section>
                )}
            </div>
        </AppLayout>
    );
}
