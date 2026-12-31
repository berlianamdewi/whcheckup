type User = { id: number; name: string; email: string; role: string; site_id: number | null; shift: number | null };
type Target = { id: number; code: string; name: string; variant: string; weekday: number; saturday: number; effective_from: string };

function Table({ head, rows }: { head: string[]; rows: { key: number; cells: React.ReactNode[] }[] }) {
    return (
        <div className="overflow-x-auto rounded-xl border">
            <table className="w-full text-left text-sm">
                <thead className="bg-muted"><tr>{head.map((h) => <th key={h} className="p-2">{h}</th>)}</tr></thead>
                <tbody>
                    {rows.map((r) => <tr key={r.key} className="border-t">{r.cells.map((c, i) => <td key={i} className="p-2">{c}</td>)}</tr>)}
                </tbody>
            </table>
        </div>
    );
}

export function UserTable({ users, sites, onEdit }: { users: User[]; sites: { id: number; code: string }[]; onEdit: (u: User) => void }) {
    return (
        <Table head={['Nama', 'Email', 'Role', 'Site', 'Shift', '']} rows={users.map((u) => ({
            key: u.id,
            cells: [u.name, u.email, u.role, sites.find((s) => s.id === u.site_id)?.code ?? '–', u.shift ?? '–',
                <button type="button" className="text-blue-600 underline" onClick={() => onEdit(u)}>Edit</button>],
        }))} />
    );
}

export function TargetTable({ targets }: { targets: Target[] }) {
    return (
        <Table head={['Site', 'Kegiatan', 'Senin–Jumat', 'Sabtu', 'Mulai']} rows={targets.map((t) => ({
            key: t.id,
            cells: [t.code, `${t.name} ${t.variant}`, t.weekday, t.saturday, t.effective_from],
        }))} />
    );
}
