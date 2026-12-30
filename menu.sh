#!/bin/bash
# Jalankan dari folder project: bash menu.sh
set -e
P=resources/js/pages/import/index.tsx
S=resources/js/components/app-sidebar.tsx
[ -f $P ] || { echo "Jalankan setelah tahapC.sh, di folder project"; exit 1; }

npm install https://cdn.sheetjs.com/xlsx-0.20.3/xlsx-0.20.3.tgz

cat > resources/js/lib/excel.ts << 'EOF'
// Server tetap pakai CSV; di sini diubah dari/ke .xlsx
export async function downloadTemplate(url: string, name: string) {
    const XLSX = await import('xlsx');
    const response = await fetch(url);
    if (!response.ok) return window.alert('Template gagal diunduh.');
    const csv = (await response.text()).replace(/^\uFEFF/, '');
    const book = XLSX.read(csv, { type: 'string', FS: ';', raw: true });
    book.Sheets[book.SheetNames[0]]['!cols'] = [8, 12, 26, 18, 10, 10, 34, 30, 30, 30, 24].map((wch) => ({ wch }));
    XLSX.writeFile(book, name);
}

export async function excelToCsv(file: File) {
    const XLSX = await import('xlsx');
    const book = XLSX.read(await file.arrayBuffer(), { cellNF: true });
    const sheet = book.Sheets[book.SheetNames[0]];
    for (const key of Object.keys(sheet)) {
        const cell = sheet[key];
        if (key.startsWith('!') || cell.t !== 'n') continue;
        // Tanggal dan angka dikirim polos, tanpa format Excel
        const isDate = cell.z && XLSX.SSF.is_date(String(cell.z));
        cell.w = isDate ? XLSX.SSF.format('yyyy-mm-dd', cell.v) : String(cell.v);
    }
    return XLSX.utils.sheet_to_csv(sheet, { FS: ';' });
}
EOF

sed -i "s|<a className=\"\(.*\)\" href={route('import.template', { date })}>Unduh template</a>|<button type=\"button\" className=\"\1\" onClick={() => downloadTemplate(route('import.template', { date }), \`laporan-\${date}.xlsx\`)}>Unduh template</button>|" $P
sed -i 's/accept=".csv"/accept=".xlsx"/; s/const text = await file.text();/const text = await excelToCsv(file);/; s/Isi di Excel, simpan tetap sebagai CSV./Isi kolom aktual di Excel, lalu simpan./' $P
grep -q "lib/excel" $P || sed -i "1i import { downloadTemplate, excelToCsv } from '@/lib/excel';" $P

cat > resources/js/components/nav-menu.tsx << 'EOF'
import { SidebarGroup, SidebarMenu, SidebarMenuButton, SidebarMenuItem } from '@/components/ui/sidebar';
import { Link, usePage } from '@inertiajs/react';
import { ClipboardList, FileSpreadsheet, LayoutGrid, Settings2, UserCheck, Users } from 'lucide-react';

const ringkasan = { title: 'Ringkasan', url: '/ringkasan', icon: LayoutGrid };
const menus = {
    spv: [
        { title: 'Input harian', url: '/input', icon: ClipboardList },
        { title: 'Impor Excel', url: '/import', icon: FileSpreadsheet },
        { title: 'Kehadiran', url: '/status', icon: UserCheck },
        { title: 'Atur unit', url: '/setup', icon: Settings2 },
    ],
    admin: [ringkasan, { title: 'User & target', url: '/admin', icon: Users }],
    nasional: [ringkasan],
    kepala_site: [ringkasan],
};

export default function NavMenu() {
    const page = usePage();
    const role = (page.props as unknown as { auth: { user: { role: keyof typeof menus } } }).auth.user.role;
    const path = page.url.split('?')[0];

    return (
        <SidebarGroup>
            <SidebarMenu>
                {(menus[role] ?? []).map((item) => (
                    <SidebarMenuItem key={item.url}>
                        <SidebarMenuButton asChild size="lg" isActive={path === item.url || (item.url === '/ringkasan' && path.startsWith('/site/'))}>
                            <Link href={item.url}>
                                <item.icon />
                                <span>{item.title}</span>
                            </Link>
                        </SidebarMenuButton>
                    </SidebarMenuItem>
                ))}
            </SidebarMenu>
        </SidebarGroup>
    );
}
EOF

if grep -q "<NavMain " $S; then
    sed -i "s|<NavMain [^>]*/>|<NavMenu />|; 1i import NavMenu from '@/components/nav-menu';" $S
    # link kecil di halaman input sudah pindah ke sidebar
    sed -i "/<Link className=\"block text-sm underline\"/d" resources/js/pages/input/index.tsx
elif ! grep -q "<NavMenu" $S; then
    echo "CEK MANUAL: menu sidebar tidak ketemu"
fi

npm run build
echo "Selesai."
