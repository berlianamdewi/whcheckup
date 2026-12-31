import AppLayout from '@/layouts/app-layout';
import { Head, Link } from '@inertiajs/react';

type Props = {
    site: { id: number; code: string };
    filters: { period: string; date: string };
    activity: string;
    pct: number | null;
    last: string | null;
    units: { name: string; target: number; actual: number; present: number | null; members: number }[];
    reasons: Record<string, number>;
    notes: { date: string; unit: string; shift: number; reason: string | null; why: string; what: string | null; happened: string | null }[];
};

const num = (n: number) => n.toLocaleString('id-ID');

export default function Activity({ site, filters, activity, pct, last, units, reasons, notes }: Props) {
    const total = (key: 'target' | 'actual') => units.reduce((s, u) => s + u[key], 0);

    return (
        <AppLayout>
            <Head title={`${activity} ${site.code}`} />
            <div className="space-y-4 p-4">
                <Link className="text-sm underline" href={route('site', { site: site.id, ...filters })}>← Ringkasan {site.code}</Link>
                <h1 className="text-2xl font-bold">{activity} · {site.code}</h1>
                <div className="grid gap-3 md:grid-cols-3">
                    {[['Pencapaian', pct === null ? '–' : `${pct}%`], ['Target', num(total('target'))], ['Aktual', num(total('actual'))]].map(([label, value]) => (
                        <div key={label} className="rounded-xl border p-4">
                            <p className="text-muted-foreground text-sm">{label}</p>
                            <p className="text-3xl font-bold">{value}</p>
                        </div>
                    ))}
                </div>

                <div className="divide-y rounded-xl border text-sm">
                    {units.length === 0 && <p className="p-3">Belum ada data di periode ini.</p>}
                    {units.map((u) => {
                        const p = Math.round((u.actual / u.target) * 100);
                        return (
                            <div key={u.name} className="space-y-1 p-3">
                                <div className="flex justify-between"><span className="font-medium">{u.name}</span><span className="font-semibold">{p}%</span></div>
                                <div className="bg-muted h-2 rounded"><div className={`h-2 rounded ${p >= 100 ? 'bg-green-500' : p >= 90 ? 'bg-blue-500' : 'bg-amber-500'}`} style={{ width: `${Math.min(p, 100)}%` }} /></div>
                                <p className="text-muted-foreground">{num(u.actual)} dari {num(u.target)}{u.present !== null && ` · hadir ${u.present}/${u.members} (${last})`}</p>
                            </div>
                        );
                    })}
                </div>

                {Object.keys(reasons).length > 0 && (
                    <section className="rounded-xl border p-4 text-sm">
                        <h2 className="mb-2 font-semibold">Kendala aktivitas</h2>
                        {Object.entries(reasons).map(([name, n]) => <div key={name} className="flex justify-between py-1"><span>{name}</span><span className="font-semibold">{n}</span></div>)}
                    </section>
                )}

                {notes.length > 0 && (
                    <section className="space-y-3 rounded-xl border p-4 text-sm">
                        <h2 className="font-semibold">Catatan terbaru dari SPV</h2>
                        {notes.map((n, i) => (
                            <div key={i}>
                                <p className="text-muted-foreground">{n.date} · {n.unit} · Shift {n.shift} · {n.reason}</p>
                                {n.comment && <p>{n.comment}</p>}{n.why && <p><b>Why</b> {n.why}</p>}
                                {n.what && <p><b>What</b> {n.what}</p>}
                                {n.happened && <p><b>Happen</b> {n.happened}</p>}
                            </div>
                        ))}
                    </section>
                )}
            </div>
        </AppLayout>
    );
}
