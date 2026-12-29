import AppLayout from '@/layouts/app-layout';
import { Head } from '@inertiajs/react';

export default function Admin() {
    return (
        <AppLayout>
            <Head title="Admin" />
            <div className="p-4">
                <h1 className="text-xl font-semibold">Halaman Admin</h1>
            </div>
        </AppLayout>
    );
}
