
'use client';

import { useState, useEffect } from 'react';
import { collection, getDocs, Timestamp } from 'firebase/firestore';
import { db } from '@/lib/firebase';
import { User, SecondaryInfo } from '@/lib/types';
import { useAuthDialog } from '@/components/auth-check';
import {
  Card,
  CardContent,
  CardHeader,
  CardTitle,
  CardDescription,
} from '@/components/ui/card';
import UserNav from '@/components/user-nav';
import { SidebarTrigger } from '@/components/ui/sidebar';
import { Users2, Globe, AlertTriangle } from 'lucide-react';
import {
  Bar,
  BarChart,
  ResponsiveContainer,
  XAxis,
  YAxis,
  Tooltip,
  Pie,
  PieChart,
  Cell,
  Line,
  LineChart,
  CartesianGrid,
  Legend
} from 'recharts';
import {
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
} from '@/components/ui/chart';
import { Skeleton } from '@/components/ui/skeleton';
import { es } from 'date-fns/locale';
import { format, parse } from 'date-fns';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';

import { useRouter } from 'next/navigation';
import { Button } from '@/components/ui/button';


const chartConfigRole = {
  value: {
    label: 'Usuarios',
  },
  Admin: {
    label: 'Admin',
    color: 'hsl(var(--chart-1))',
  },
  Orientador: {
    label: 'Orientador',
    color: 'hsl(var(--chart-2))',
  },
  Joven: {
    label: 'Joven',
    color: 'hsl(var(--chart-3))',
  },
  Gerente: {
    label: 'Gerente',
    color: 'hsl(var(--chart-4))',
  },
  Usuario: {
    label: 'Usuario',
    color: 'hsl(var(--chart-5))',
  },
};

const chartConfigRedirect = {
  value: {
    label: 'Redirecciones',
  },
  Sí: {
    label: 'Sí',
    color: 'hsl(var(--chart-2))',
  },
  No: {
    label: 'No',
    color: 'hsl(var(--chart-5))',
  },
};

const chartConfigStatus = {
  value: {
    label: 'Estado',
  },
  'Actualizando...': {
    label: 'Actualizando...',
    color: 'hsl(var(--chart-5))',
  },
  'Actualizada': {
    label: 'Actualizada',
    color: 'hsl(var(--chart-2))',
  },
};


const chartConfigDefault = {
  count: {
    label: 'Registros',
    color: 'hsl(var(--chart-1))',
  },
};

const chartConfigEvolution = {
  count: {
    label: "Registros",
    color: "hsl(var(--chart-1))",
  },
};


export default function DashboardPage() {
  const [totalUsers, setTotalUsers] = useState(0);
  const [totalSecondaryInfo, setTotalSecondaryInfo] = useState(0);

  // User States
  const [usersByRole, setUsersByRole] = useState<{ name: string; value: number; fill: string }[]>([]);
  const [usersByLocation, setUsersByLocation] = useState<{ name: string; count: number }[]>([]);
  const [usersByCreation, setUsersByCreation] = useState<{ name: string; count: number }[]>([]);

  // Secondary Info States
  const [infoByScope, setInfoByScope] = useState<{ name: string; count: number }[]>([]);
  const [infoByRegion, setInfoByRegion] = useState<{ name: string; count: number }[]>([]);
  const [infoByProvince, setInfoByProvince] = useState<{ name: string; count: number }[]>([]);
  const [infoByMunicipality, setInfoByMunicipality] = useState<{ name: string; count: number }[]>([]);
  const [infoByRedirect, setInfoByRedirect] = useState<{ name: string; value: number; fill: string }[]>([]);
  const [infoByStatus, setInfoByStatus] = useState<{ name: string; value: number; fill: string }[]>([]);
  const [infoByProfile, setInfoByProfile] = useState<{ name: string; count: number }[]>([]);
  const [infoByMetadata, setInfoByMetadata] = useState<{ name: string; count: number }[]>([]);
  const [infoByCreation, setInfoByCreation] = useState<{ name: string; count: number }[]>([]);
  const [infoByUpdate, setInfoByUpdate] = useState<{ name: string; count: number }[]>([]);

  const [loading, setLoading] = useState(true);
  const router = useRouter();
  const { showAuthDialog } = useAuthDialog();


  const processCumulativeData = (data: (User | SecondaryInfo)[], dateField: 'createDate' | 'createdate' | 'lastScraping') => {
    const counts = data.reduce((acc, item) => {
      const dateValue = (item as any)[dateField];
      if (!dateValue) return acc;

      let date: Date;
      if (dateValue instanceof Timestamp) {
        date = dateValue.toDate();
      } else if (dateValue instanceof Date) {
        date = dateValue;
      } else if (typeof dateValue === 'object' && 'toDate' in dateValue) {
        date = (dateValue as any).toDate();
      } else if (typeof dateValue === 'string' || typeof dateValue === 'number') {
        date = new Date(dateValue);
      } else {
        return acc;
      }

      const monthYear = format(date, 'MMM yyyy', { locale: es });
      acc[monthYear] = (acc[monthYear] || 0) + 1;
      return acc;
    }, {} as Record<string, number>);

    const sortedData = Object.entries(counts)
      .map(([name, count]) => ({
        name,
        count,
        date: parse(name, 'MMM yyyy', new Date(), { locale: es })
      }))
      .sort((a, b) => a.date.getTime() - b.date.getTime());

    let cumulativeCount = 0;
    return sortedData.map(d => {
      cumulativeCount += d.count;
      return { name: d.name, count: cumulativeCount };
    });
  }

  useEffect(() => {
    const fetchData = async () => {
      setLoading(true);
      try {
        // Fetch Users Data
        const usersSnapshot = await getDocs(collection(db, 'users'));
        const usersList = usersSnapshot.docs.map(
          (doc) => ({ ...doc.data(), id: doc.id } as User)
        );

        // Fetch Secondary Info Data
        const infoSnapshot = await getDocs(collection(db, 'clients'));
        const infoList = infoSnapshot.docs.map(
          (doc) => ({ ...doc.data(), id: doc.id } as SecondaryInfo)
        );

        // Check if data is empty - show login dialog
        if (usersList.length === 0 && infoList.length === 0) {
          showAuthDialog();
          setLoading(false);
          return;
        }

        setTotalUsers(usersList.length);
        setTotalSecondaryInfo(infoList.length);

        const roleCounts = usersList.reduce((acc, user) => {
          const role = user.role || 'Sin rol';
          acc[role] = (acc[role] || 0) + 1;
          return acc;
        }, {} as Record<string, number>);
        const roleData = Object.entries(roleCounts).map(([name, value]) => ({
          name,
          value,
          fill: ((chartConfigRole[name as keyof typeof chartConfigRole] as any)?.color || '#8884d8'),
        }));
        setUsersByRole(roleData);

        const countByFieldUser = (field: keyof User, default_value: string) => usersList.reduce((acc, item) => {
          const value = item[field] as string || default_value;
          acc[value] = (acc[value] || 0) + 1;
          return acc;
        }, {} as Record<string, number>);

        const formatForBarChart = (data: Record<string, number>) => Object.entries(data).map(([name, count]) => ({ name, count }));

        setUsersByLocation(formatForBarChart(countByFieldUser('place', 'N/A')));
        setUsersByCreation(processCumulativeData(usersList, 'createDate'));

        const countByFieldInfo = (field: keyof SecondaryInfo, default_value: string) => infoList.reduce((acc, item) => {
          const value = item[field] as string || default_value;
          acc[value] = (acc[value] || 0) + 1;
          return acc;
        }, {} as Record<string, number>);

        setInfoByScope(formatForBarChart(countByFieldInfo('metadataGeographicScope', 'N/A')));
        setInfoByRegion(formatForBarChart(countByFieldInfo('metadataRegion', 'N/A')));
        setInfoByProvince(formatForBarChart(countByFieldInfo('metadataProvince', 'N/A')));
        setInfoByMunicipality(formatForBarChart(countByFieldInfo('metadataMunicipality', 'N/A')));
        setInfoByProfile(formatForBarChart(countByFieldInfo('metadataUserProfile', 'N/A')));
        setInfoByMetadata(formatForBarChart(countByFieldInfo('metadataUse', 'N/A')));

        const redirectCounts = infoList.reduce((acc, item) => {
          const key = item.redirect ? 'Sí' : 'No';
          acc[key] = (acc[key] || 0) + 1;
          return acc;
        }, {} as Record<string, number>);

        const redirectData = Object.entries(redirectCounts).map(([name, value]) => ({
          name,
          value,
          fill: ((chartConfigRedirect[name as keyof typeof chartConfigRedirect] as any)?.color || '#8884d8'),
        }));
        setInfoByRedirect(redirectData);

        const statusCounts = infoList.reduce((acc, item) => {
          const key = item.scrapping ? 'Actualizando...' : 'Actualizada';
          acc[key] = (acc[key] || 0) + 1;
          return acc;
        }, {} as Record<string, number>);

        const statusData = Object.entries(statusCounts).map(([name, value]) => ({
          name,
          value,
          fill: ((chartConfigStatus[name as keyof typeof chartConfigStatus] as any)?.color || '#8884d8'),
        }));
        setInfoByStatus(statusData);

        setInfoByCreation(processCumulativeData(infoList, 'createdate'));
        setInfoByUpdate(processCumulativeData(infoList, 'lastScraping'));

      } catch (error: any) {
        console.error('Error fetching dashboard data:', error);
        // If permission denied or any error with empty data, show auth dialog
        if (error.code === 'permission-denied') {
          showAuthDialog();
        }
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, [showAuthDialog]);

  const renderBarChart = (title: string, description: string, data: { name: string; count: number }[], dataKey: string = "count") => (
    <Card>
      <CardHeader>
        <CardTitle>{title}</CardTitle>
        <CardDescription>{description}</CardDescription>
      </CardHeader>
      <CardContent>
        {loading ? (
          <Skeleton className="h-[250px] w-full" />
        ) : (
          <ChartContainer config={chartConfigDefault} className="min-h-[250px] w-full">
            <ResponsiveContainer>
              <BarChart data={data} margin={{ top: 20, right: 20, bottom: 5, left: 0 }} layout="vertical">
                <YAxis dataKey="name" type="category" tickLine={false} axisLine={false} tickMargin={8} width={150} />
                <XAxis type="number" />
                <Tooltip cursor={false} content={<ChartTooltipContent indicator="line" />} />
                <Bar dataKey={dataKey} fill={`var(--color-${dataKey})`} radius={4} />
              </BarChart>
            </ResponsiveContainer>
          </ChartContainer>
        )}
      </CardContent>
    </Card>
  );

  const renderLineChart = (title: string, description: string, data: { name: string; count: number }[]) => (
    <Card>
      <CardHeader>
        <CardTitle>{title}</CardTitle>
        <CardDescription>{description}</CardDescription>
      </CardHeader>
      <CardContent>
        {loading ? (
          <Skeleton className="h-[300px] w-full" />
        ) : (
          <ChartContainer config={chartConfigEvolution} className="min-h-[300px] w-full">
            <ResponsiveContainer>
              <LineChart
                data={data}
                margin={{ top: 5, right: 20, left: -10, bottom: 5 }}
              >
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="name" />
                <YAxis allowDecimals={false} />
                <Tooltip content={<ChartTooltipContent />} />
                <Legend />
                <Line type="monotone" dataKey="count" stroke="var(--color-count)" strokeWidth={2} name="Registros acumulados" />
              </LineChart>
            </ResponsiveContainer>
          </ChartContainer>
        )}
      </CardContent>
    </Card>
  );

  if (loading) {
    return (
      <div className="flex flex-col">
        <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
          <Skeleton className="h-6 w-24" />
          <div className="ml-auto">
            <Skeleton className="h-8 w-8 rounded-full" />
          </div>
        </header>
        <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
          <Skeleton className="h-24 w-full" />
          <div className="grid gap-6 md:grid-cols-2">
            <Skeleton className="h-[300px] w-full" />
            <Skeleton className="h-[300px] w-full" />
          </div>
        </main>
      </div>
    )
  }



  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">
            Panel
          </h1>
        </div>
        <UserNav />
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <Tabs defaultValue="secondary-info">
          <TabsList className="grid w-full grid-cols-2">
            <TabsTrigger value="users">Usuarios</TabsTrigger>
            <TabsTrigger value="secondary-info">Información Secundaria</TabsTrigger>
          </TabsList>
          <TabsContent value="users" className="space-y-6 mt-6">
            <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
              <Card>
                <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                  <CardTitle className="text-sm font-medium">
                    Usuarios totales
                  </CardTitle>
                  <Users2 className="h-4 w-4 text-muted-foreground" />
                </CardHeader>
                <CardContent>
                  {loading ? (
                    <Skeleton className="h-8 w-24" />
                  ) : (
                    <div className="text-2xl font-bold">{totalUsers}</div>
                  )}
                </CardContent>
              </Card>
            </div>
            <div className="grid gap-6 md:grid-cols-2">
              <Card>
                <CardHeader>
                  <CardTitle>Usuarios por Rol</CardTitle>
                  <CardDescription>Distribución de los roles de usuario en el sistema.</CardDescription>
                </CardHeader>
                <CardContent>
                  {loading ? (
                    <Skeleton className="h-[250px] w-full" />
                  ) : (
                    <ChartContainer config={chartConfigRole} className="min-h-[250px] w-full">
                      <ResponsiveContainer>
                        <PieChart>
                          <Tooltip
                            cursor={false}
                            content={<ChartTooltipContent hideLabel />}
                          />
                          <Legend />
                          <Pie
                            data={usersByRole}
                            dataKey="value"
                            nameKey="name"
                            cx="50%"
                            cy="50%"
                            outerRadius={80}
                            labelLine={false}
                          >
                            {usersByRole.map((entry) => (
                              <Cell key={`cell-${entry.name}`} fill={entry.fill} />
                            ))}
                          </Pie>
                        </PieChart>
                      </ResponsiveContainer>
                    </ChartContainer>
                  )}
                </CardContent>
              </Card>
              {renderBarChart("Usuarios por Ubicación", "Número de usuarios en cada ubicación.", usersByLocation)}
            </div>
            <div className="grid gap-6">
              {renderLineChart("Evolución de Usuarios Registrados", "Crecimiento acumulado de usuarios registrados.", usersByCreation)}
            </div>
          </TabsContent>
          <TabsContent value="secondary-info" className="space-y-6 mt-6">
            <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
              <Card>
                <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
                  <CardTitle className="text-sm font-medium">
                    Total Información Secundaria
                  </CardTitle>
                  <Globe className="h-4 w-4 text-muted-foreground" />
                </CardHeader>
                <CardContent>
                  {loading ? (
                    <Skeleton className="h-8 w-24" />
                  ) : (
                    <div className="text-2xl font-bold">{totalSecondaryInfo}</div>
                  )}
                </CardContent>
              </Card>
            </div>
            <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-3">
              <Card>
                <CardHeader>
                  <CardTitle>Estado</CardTitle>
                  <CardDescription>Distribución de información secundaria por estado.</CardDescription>
                </CardHeader>
                <CardContent>
                  {loading ? (
                    <Skeleton className="h-[250px] w-full" />
                  ) : (
                    <ChartContainer config={chartConfigStatus} className="min-h-[250px] w-full">
                      <ResponsiveContainer>
                        <PieChart>
                          <Tooltip
                            cursor={false}
                            content={<ChartTooltipContent hideLabel />}
                          />
                          <Legend />
                          <Pie
                            data={infoByStatus}
                            dataKey="value"
                            nameKey="name"
                            cx="50%"
                            cy="50%"
                            outerRadius={80}
                            labelLine={false}
                          >
                            {infoByStatus.map((entry) => (
                              <Cell key={`cell-${entry.name}`} fill={entry.fill} />
                            ))}
                          </Pie>
                        </PieChart>
                      </ResponsiveContainer>
                    </ChartContainer>
                  )}
                </CardContent>
              </Card>
              <Card>
                <CardHeader>
                  <CardTitle>Redirecciones</CardTitle>
                  <CardDescription>Distribución de información secundaria con y sin redirección.</CardDescription>
                </CardHeader>
                <CardContent>
                  {loading ? (
                    <Skeleton className="h-[250px] w-full" />
                  ) : (
                    <ChartContainer config={chartConfigRedirect} className="min-h-[250px] w-full">
                      <ResponsiveContainer>
                        <PieChart>
                          <Tooltip
                            cursor={false}
                            content={<ChartTooltipContent hideLabel />}
                          />
                          <Legend />
                          <Pie
                            data={infoByRedirect}
                            dataKey="value"
                            nameKey="name"
                            cx="50%"
                            cy="50%"
                            outerRadius={80}
                            labelLine={false}
                          >
                            {infoByRedirect.map((entry) => (
                              <Cell key={`cell-${entry.name}`} fill={entry.fill} />
                            ))}
                          </Pie>
                        </PieChart>
                      </ResponsiveContainer>
                    </ChartContainer>
                  )}
                </CardContent>
              </Card>
            </div>
            <div className="grid gap-6 md:grid-cols-2">
              {renderBarChart("Por Ámbito Geográfico", "Distribución de registros por ámbito.", infoByScope)}
              {renderBarChart("Por Comunidad Autónoma", "Distribución de registros por comunidad.", infoByRegion)}
            </div>
            <div className="grid gap-6 md:grid-cols-2">
              {renderBarChart("Por Provincia", "Top provincias con más registros.", infoByProvince.sort((a, b) => b.count - a.count).slice(0, 10))}
              {renderBarChart("Por Municipio", "Top municipios con más registros.", infoByMunicipality.sort((a, b) => b.count - a.count).slice(0, 10))}
            </div>
            <div className="grid gap-6 md:grid-cols-2">
              {renderBarChart("Por Perfil de Usuario", "Distribución de registros por perfil.", infoByProfile)}
              {renderBarChart("Por Metadato de Uso", "Distribución de registros por metadato.", infoByMetadata)}
            </div>

            <div className="grid gap-6">
              {renderLineChart("Evolución de Registros Creados", "Crecimiento acumulado de información secundaria creada.", infoByCreation)}
            </div>
            <div className="grid gap-6">
              {renderLineChart("Evolución de Registros Actualizados", "Crecimiento acumulado de información secundaria actualizada (scraping).", infoByUpdate)}
            </div>
          </TabsContent>
        </Tabs>
      </main>
    </div>
  );

}