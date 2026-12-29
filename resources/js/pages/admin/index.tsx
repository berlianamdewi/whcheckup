import AppLayout from '@/layouts/app-layout';
import { Head, useForm } from '@inertiajs/react';
import { FormEvent } from 'react';

type Site = { id: number; code: string };
type User = { id: number; name: string; email: string; role: string; site_id: number | null; shift: number | null };
type Target = { id: number; code: string; name: string; variant: string; weekday: number; saturday: number; effective_from: string };
type Props = { sites: Site[]; activities: { id: number; name: string }[]; users: User[]; targets: Target[] };

const box = 'w-full rounded-md border bg-background px-3 py-2 text-sm';
const btn = 'rounded-md bg-primary px-4 py-2 text-sm text-primary-foreground disabled:opacity-50';
const emptyUser = { id: 0, name: '', email: '', password: '', role: 'spv', site_id: '', shift: '1' };

export default function Admin({ sites, activities, users, targets }: Props) {
    const user = useForm(emptyUser);
    const target = useForm({ site_id: '', activity_id: '', variant: '', weekday: '', saturday: '', effective_from: '' });

    const saveUser = (e: FormEvent) => {
        e.preventDefault();
        const options = { preserveScroll: true, onSuccess: () => user.setData(emptyUser) };
        if (user.data.id) user.put(route('admin.users.update', user.data.id), options);
        else user.post(route('admin.users.store'), options);
    };
    const saveTarget = (e: FormEvent) => {
        e.preventDefault();
        target.post(route('admin.targets.store'), { preserveScroll: true });
    };
    const errors = (list: object) => <p className="text-sm text-red-600">{Object.values(list).join(' ')}</p>;
    const siteOptions = (
        <>
            <option value="">Pilih site</option>
            {sites.map((s) => <option key={s.id} value={s.id}>{s.code}</option>)}
        </>
    );

    return (
        <AppLayout>
            <Head title="Admin" />
            <div className="space-y-8 p-4">
                <section className="space-y-3">
                    <h2 className="text-lg font-semibold">User</h2>
                    <form onSubmit={saveUser} className="grid gap-2 md:grid-cols-3">
                        <input className={box} placeholder="Nama" value={user.data.name} onChange={(e) => user.setData('name', e.target.value)} />
                        <input className={box} placeholder="Email" value={user.data.email} onChange={(e) => user.setData('email', e.target.value)} />
                        <input className={box} type="password" autoComplete="new-password" placeholder={user.data.id ? 'Password baru (opsional)' : 'Password (min. 8)'} value={user.data.password} onChange={(e) => user.setData('password', e.target.value)} />
                        <select className={box} value={user.data.role} onChange={(e) => user.setData('role', e.target.value)}>
                            {['spv', 'kepala_site', 'nasional', 'admin'].map((r) => <option key={r}>{r}</option>)}
                        </select>
                        <select className={box} value={user.data.site_id} onChange={(e) => user.setData('site_id', e.target.value)}>{siteOptions}</select>
                        <select className={box} value={user.data.shift} onChange={(e) => user.setData('shift', e.target.value)}>
                            {[1, 2, 3].map((n) => <option key={n} value={n}>Shift {n}</option>)}
                        </select>
                        <div className="flex gap-3 md:col-span-3">
                            <button className={btn} disabled={user.processing}>{user.data.id ? 'Simpan perubahan' : 'Tambah user'}</button>
                            {user.data.id > 0 && <button type="button" className="text-sm" onClick={() => user.setData(emptyUser)}>Batal</button>}
                        </div>
                    </form>
                    {errors(user.errors)}
                    <ul className="divide-y rounded-lg border text-sm">
                        {users.map((u) => (
                            <li key={u.id} className="flex justify-between gap-2 p-3">
                                <span>{u.name} · {u.role} {sites.find((s) => s.id === u.site_id)?.code} {u.shift ? `· Shift ${u.shift}` : ''}</span>
                                <button className="underline" onClick={() => user.setData({ id: u.id, name: u.name, email: u.email, password: '', role: u.role, site_id: String(u.site_id ?? ''), shift: String(u.shift ?? 1) })}>Edit</button>
                            </li>
                        ))}
                    </ul>
                </section>

                <section className="space-y-3">
                    <h2 className="text-lg font-semibold">Target</h2>
                    <form onSubmit={saveTarget} className="grid gap-2 md:grid-cols-3">
                        <select className={box} value={target.data.site_id} onChange={(e) => target.setData('site_id', e.target.value)}>{siteOptions}</select>
                        <select className={box} value={target.data.activity_id} onChange={(e) => target.setData('activity_id', e.target.value)}>
                            <option value="">Pilih aktivitas</option>
                            {activities.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
                        </select>
                        <select className={box} value={target.data.variant} onChange={(e) => target.setData('variant', e.target.value)}><option value="">Tanpa varian</option>{['Gulung', 'Peti', 'HPL', 'ACP'].map((v) => <option key={v}>{v}</option>)}</select>
                        <input className={box} type="number" placeholder="Target Senin–Jumat" value={target.data.weekday} onChange={(e) => target.setData('weekday', e.target.value)} />
                        <input className={box} type="number" placeholder="Target Sabtu" value={target.data.saturday} onChange={(e) => target.setData('saturday', e.target.value)} />
                        <input className={box} type="date" value={target.data.effective_from} onChange={(e) => target.setData('effective_from', e.target.value)} />
                        <div className="md:col-span-3"><button className={btn} disabled={target.processing}>Simpan target</button></div>
                    </form>
                    {errors(target.errors)}
                    <ul className="divide-y rounded-lg border text-sm">
                        {targets.map((t) => (
                            <li key={t.id} className="p-3">{t.code} · {t.name} {t.variant} · {t.weekday} / Sabtu {t.saturday} · mulai {t.effective_from}</li>
                        ))}
                    </ul>
                </section>
            </div>
        </AppLayout>
    );
}
