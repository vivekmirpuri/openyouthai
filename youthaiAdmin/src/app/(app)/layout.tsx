'use client';

import { SidebarProvider, Sidebar, SidebarInset } from '@/components/ui/sidebar';
import SidebarNav from '@/components/sidebar-nav';
import AuthCheck from '@/components/auth-check';

export default function AppLayout({ children }: { children: React.ReactNode }) {
  return (
    <SidebarProvider>
      <div className="flex min-h-screen">
        <Sidebar>
          <SidebarNav />
        </Sidebar>
        <SidebarInset>
          <AuthCheck>
            {children}
          </AuthCheck>
        </SidebarInset>
      </div>
    </SidebarProvider>
  );
}
