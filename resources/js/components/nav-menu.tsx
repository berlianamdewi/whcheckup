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
    admin: [ringkasan, { title: 'Tugas SPV', url: '/tugas', icon: UserCheck }, { title: 'User & target', url: '/admin', icon: Users }],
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
