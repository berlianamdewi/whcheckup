import AppLayout from '@/layouts/app-layout';
import { Head, Link } from '@inertiajs/react';

type Props = {
    site: { id: number; code: string };
    filters: { period: string; date: string };
    activities: { id: number; name: string; pct: number | null; reports: number }[];
};

export default function Site({ site, filters, activities }: Props) {
    const filled = activities.filter((a) => a.pct !== null);
    const stats = [
        ['Rata-rata pencapaian', filled.length ? `${Math.round(filled.reduce((s, a) => s + a.pct!, 0) / filled.length)}%` : '–'],
        ['Aktivitas capai target', `${filled.filter((a) => a.pct! >= 100).length} / ${filled.length}`],
        ['Aktivitas prioritas (<90%)', filled.filter((a) => a.pct! < 90).length],
    ];

    return (
        <AppLayout>
            <Head title={`Ringkasan ${site.code}`} />
            <div className="space-y-4 p-4">
                <Link className="text-sm underline" href={route('ringkasan', filters)}>← Semua site</Link>
                <h1 className="text-2xl font-bold">Ringkasan {site.code}</h1>
                <p className="text-muted-foreground text-sm capitalize">{filters.period} · {filters.date}</p>
                <div className="grid gap-3 md:grid-cols-3">
                    {stats.map(([label, value]) => (
                        <div key={label} className="rounded-xl border p-4">
                            <p className="text-muted-foreground text-sm">{label}</p>
                            <p className="text-3xl font-bold">{value}</p>
                        </div>
                    ))}
                </div>
                <div className="divide-y rounded-xl border">
                    {activities.map((a) => (
                        <Link key={a.id} href={route('site.activity', { site: site.id, activity: a.id, ...filters })} className="hover:bg-muted flex items-center justify-between gap-2 p-3 text-sm">
                            <span className="font-medium">{a.name}</span>
                            <span className={a.pct === null ? 'text-muted-foreground' : a.pct >= 100 ? 'font-semibold text-green-600' : a.pct >= 90 ? 'font-semibold text-blue-600' : 'font-semibold text-amber-600'}>
                                {a.pct === null ? 'Belum ada data' : `${a.pct}% · ${a.reports} laporan`} →
                            </span>
                        </Link>
                    ))}
                </div>
            </div>
        </AppLayout>
    );
}
