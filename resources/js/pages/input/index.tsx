import AppLayout from '@/layouts/app-layout';
import { Head } from '@inertiajs/react';

type Unit = { id: number; name: string; activity: string; variant: string };

export default function Input({ site, shift, units }: { site: string; shift: number; units: Unit[] }) {
    return (
        <AppLayout>
            <Head title="Input harian" />
            <div className="p-4">
                <h1 className="text-xl font-semibold">
                    Input harian · {site} · Shift {shift}
                </h1>
                <ul className="mt-4 divide-y rounded-lg border">
                    {units.map((u) => (
                        <li key={u.id} className="p-3">
                            {u.activity} {u.variant} — {u.name}
                        </li>
                    ))}
                </ul>
            </div>
        </AppLayout>
    );
}
