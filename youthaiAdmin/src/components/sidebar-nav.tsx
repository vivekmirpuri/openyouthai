
'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import {
  SidebarHeader,
  SidebarContent,
  SidebarMenu,
  SidebarMenuItem,
  SidebarMenuButton,
  SidebarFooter,
  SidebarMenuSkeleton,
} from '@/components/ui/sidebar';
import {
  LayoutDashboard,
  Users2,
  Globe,
  LogOut,
  Settings,
  User,
  Star,
  AreaChart,
  CircleHelp,
  School,
} from 'lucide-react';
import { auth } from '@/lib/firebase';
import { useAuthState } from 'react-firebase-hooks/auth';
import { useState, useEffect } from 'react';

const links = [
  { href: '/dashboard', label: 'Panel', icon: LayoutDashboard },
  { href: '/analytics', label: 'Analíticas', icon: AreaChart },
  { href: '/users', label: 'Usuarios', icon: Users2 },
  { href: '/clients', label: 'Información Secundaria', icon: Globe },
  { href: '/centros', label: 'Centros y municipios', icon: School },
  { href: '/reviews', label: 'Reseñas', icon: Star },
];

const YouthAILogo = () => (
  <img src="/logo.png" alt="YoüthAI Logo" style={{ width: '150px', height: 'auto' }} data-ai-hint="logo" />
);


export default function SidebarNav() {
  const pathname = usePathname();
  const [user, loading] = useAuthState(auth);
  const [isClient, setIsClient] = useState(false);
  const router = useRouter();

  useEffect(() => {
    setIsClient(true);
  }, []);

  const handleLogout = () => {
    router.push('/login');
    auth.signOut();
  };

  return (
    <>
      <SidebarHeader>
        <div className="flex items-center gap-2 p-2">
          <YouthAILogo />
        </div>
      </SidebarHeader>
      <SidebarContent>
        <SidebarMenu>
          {links.map((link) => (
            <SidebarMenuItem key={link.href}>
              <SidebarMenuButton
                asChild
                isActive={pathname.startsWith(link.href)}
                tooltip={{ children: link.label, side: 'right' }}
              >
                <Link href={link.href}>
                  <link.icon className="h-4 w-4" />
                  <span>{link.label}</span>
                </Link>
              </SidebarMenuButton>
            </SidebarMenuItem>
          ))}
        </SidebarMenu>
      </SidebarContent>
      <SidebarFooter>
        <SidebarMenu>
          {isClient && (
            <>
              <SidebarMenuItem>
                <SidebarMenuButton asChild tooltip={{ children: 'Ayuda', side: 'right' }} isActive={pathname === '/help'}>
                  <Link href="/help">
                    <CircleHelp className="h-4 w-4" />
                    <span>Ayuda</span>
                  </Link>
                </SidebarMenuButton>
              </SidebarMenuItem>
              <SidebarMenuItem>
                <SidebarMenuButton asChild tooltip={{ children: 'Perfil', side: 'right' }} isActive={pathname === '/profile'}>
                  <Link href="/profile">
                    <User className="h-4 w-4" />
                    <span>Perfil</span>
                  </Link>
                </SidebarMenuButton>
              </SidebarMenuItem>
              <SidebarMenuItem>
                <SidebarMenuButton asChild tooltip={{ children: 'Configuración', side: 'right' }} isActive={pathname === '/settings'}>
                  <Link href="/settings">
                    <Settings className="h-4 w-4" />
                    <span>Configuración</span>
                  </Link>
                </SidebarMenuButton>
              </SidebarMenuItem>
              <SidebarMenuItem>
                {loading ? (
                  <SidebarMenuSkeleton showIcon />
                ) : user ? (
                  <SidebarMenuButton onClick={handleLogout} tooltip={{ children: 'Cerrar sesión', side: 'right' }}>
                    <LogOut className="h-4 w-4" />
                    <span>Cerrar sesión</span>
                  </SidebarMenuButton>
                ) : (
                  <SidebarMenuButton asChild tooltip={{ children: 'Iniciar sesión', side: 'right' }}>
                    <Link href="/login">
                      <LogOut className="h-4 w-4" />
                      <span>Iniciar sesión</span>
                    </Link>
                  </SidebarMenuButton>
                )}
              </SidebarMenuItem>
            </>
          )}
        </SidebarMenu>
      </SidebarFooter>
    </>
  );
}
