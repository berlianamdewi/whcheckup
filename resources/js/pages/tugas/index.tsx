import AppLayout from '@/layouts/app-layout';
import { Head, router } from '@inertiajs/react';

type Props = { spvs: { id: number; name: string; shift: number }[]; activities: { id: number; name: string }[]; assigned: Record<number, number[]> };

export default function Tugas({ spvs, activities, assigned }: Props) {
    const toggle = (user: number, activity: number) => {
        const now = assigned[user] ?? [];
        const next = now.includes(activity) ? now.filter((a) => a !== activity) : [...now, activity];
        router.post(route('tugas.save', user), { activities: next }, { preserveScroll: true });
    };

    return (
        <AppLayout>
            <Head title="Tugas SPV" />
            <div className="space-y-3 p-4">
                <h1 className="text-xl font-semibold">Tugas SPV</h1>
                <p className="text-muted-foreground text-sm">Centang kegiatan sesuai jobdesk. Langsung tersimpan.</p>
                {spvs.map((s) => (
                    <div key={s.id} className="rounded-xl border p-4">
                        <p className="mb-2 font-semibold">{s.name} · Shift {s.shift}</p>
                        <div className="grid gap-2 md:grid-cols-3">
                            {activities.map((a) => (
                                <label key={a.id} className="flex items-center gap-2 text-sm">
                                    <input type="checkbox" checked={(assigned[s.id] ?? []).includes(a.id)} onChange={() => toggle(s.id, a.id)} />
                                    {a.name}
                                </label>
                            ))}
                        </div>
                    </div>
                ))}
            </div>
        </AppLayout>
    );
}
