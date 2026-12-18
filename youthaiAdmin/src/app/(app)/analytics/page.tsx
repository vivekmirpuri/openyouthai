
'use client';

import { useState, useEffect, useMemo } from 'react';
import { collection, getDocs, Timestamp, query, orderBy, where } from 'firebase/firestore';
import { db } from '@/lib/firebase';
import type { AnalyticsData } from '@/lib/types';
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
import { AreaChart, Bar, BarChart, Area, Pie, PieChart, Cell, Tooltip, Legend, ResponsiveContainer, XAxis, YAxis, CartesianGrid } from 'recharts';
import {
  ChartContainer,
  ChartTooltipContent,
} from '@/components/ui/chart';
import { Skeleton } from '@/components/ui/skeleton';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Button } from '@/components/ui/button';
import { Calendar as CalendarIcon, Users, Eye, BarChart2, Clock, ArrowUpDown } from 'lucide-react';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { Calendar } from '@/components/ui/calendar';
import { DateRange } from 'react-day-picker';
import { format, parse, isValid } from 'date-fns';
import { es } from 'date-fns/locale';
import { cn } from '@/lib/utils';
import {
  ColumnDef,
  flexRender,
  getCoreRowModel,
  useReactTable,
  getPaginationRowModel,
  getSortedRowModel,
  getFilteredRowModel,
  SortingState,
  ColumnFiltersState,
} from '@tanstack/react-table';

import { useRouter } from 'next/navigation';


const chartConfigDevice = {
  desktop: { label: "Desktop", color: "hsl(var(--chart-1))" },
  mobile: { label: "Mobile", color: "hsl(var(--chart-2))" },
  tablet: { label: "Tablet", color: "hsl(var(--chart-3))" },
};

const chartConfigDefault = {
  value: { label: 'Valor', color: 'hsl(var(--chart-1))' },
};


export default function AnalyticsPage() {
  const [analyticsData, setAnalyticsData] = useState<AnalyticsData[]>([]);
  const [filteredData, setFilteredData] = useState<AnalyticsData[]>([]);
  const [loading, setLoading] = useState(true);
  const [date, setDate] = useState<DateRange | undefined>(undefined);
  const [sorting, setSorting] = useState<SortingState>([{ id: 'event_date', desc: true }]);
  const [columnFilters, setColumnFilters] = useState<ColumnFiltersState>([]);
  const [weeklyUniqueUsers, setWeeklyUniqueUsers] = useState<number | null>(null);
  const router = useRouter();
  const { showAuthDialog } = useAuthDialog();


  useEffect(() => {
    const fetchData = async () => {
      setLoading(true);
      try {
        const analyticsCollection = collection(db, 'analyticsFirebase');
        const analyticsSnapshot = await getDocs(analyticsCollection);

        const dataList: AnalyticsData[] = [];
        const weeklySummaryDocs: { id: string, data: any }[] = [];

        analyticsSnapshot.forEach(doc => {
          const docId = doc.id;
          const docData = doc.data();
          if (docId.startsWith('summary_weekly_')) {
            weeklySummaryDocs.push({ id: docId, data: docData });
          } else if (docId !== 'summary_weekly' && typeof docData.event_date === 'string') {
            // The app's own events (logAnalyticsEvent) share this collection but have no event_date.
            dataList.push({ ...docData, id: docId } as AnalyticsData);
          }
        });

        // Check if data is empty - show login dialog
        if (dataList.length === 0) {
          showAuthDialog();
          setLoading(false);
          return;
        }

        // Sort by event_date desc (latest first)
        dataList.sort((a, b) => b.event_date.localeCompare(a.event_date));

        setAnalyticsData(dataList);
        setFilteredData(dataList);

        if (weeklySummaryDocs.length > 0) {
          weeklySummaryDocs.sort((a, b) => b.id.localeCompare(a.id));
          setWeeklyUniqueUsers(weeklySummaryDocs[0].data.unique_users_weekly);
        }

      } catch (error: any) {
        console.error("Error fetching analytics data: ", error);
        // If permission denied, show auth dialog
        if (error.code === 'permission-denied') {
          showAuthDialog();
        }
      } finally {
        setLoading(false);
      }
    };

    fetchData();
  }, [showAuthDialog]);

  useEffect(() => {

    if (!date) {
      setFilteredData(analyticsData);
      return;
    }

    const { from, to } = date;
    const filtered = analyticsData.filter(item => {
      const itemDate = parse(item.event_date, 'yyyyMMdd', new Date());
      if (!isValid(itemDate)) return false;

      const fromDate = from ? new Date(from) : null;
      if (fromDate) fromDate.setHours(0, 0, 0, 0);

      const toDate = to ? new Date(to) : null;
      if (toDate) toDate.setHours(23, 59, 59, 999);

      if (fromDate && toDate) return itemDate >= fromDate && itemDate <= toDate;
      if (fromDate) return itemDate >= fromDate;
      if (toDate) return itemDate <= toDate;
      return true;
    });
    setFilteredData(filtered);
  }, [date, analyticsData]);


  const kpis = useMemo(() => {
    const totalSessions = filteredData.reduce((sum, item) => sum + item.sessions, 0);
    const totalPageViews = filteredData.reduce((sum, item) => sum + item.page_views, 0);
    const totalDurationSeconds = filteredData.reduce((sum, item) => sum + (item.avg_session_duration_seconds * item.sessions), 0);
    const avgSessionDuration = totalSessions > 0 ? totalDurationSeconds / totalSessions : 0;

    return {
      totalSessions,
      totalPageViews,
      avgSessionDuration: Math.round(avgSessionDuration),
    };
  }, [filteredData]);

  const sessionsByDate = useMemo(() => {
    const dailyData = filteredData.reduce((acc, item) => {
      const date = format(parse(item.event_date, 'yyyyMMdd', new Date()), 'yyyy-MM-dd');
      acc[date] = (acc[date] || 0) + item.sessions;
      return acc;
    }, {} as Record<string, number>);

    return Object.entries(dailyData)
      .map(([date, sessions]) => ({ date, sessions }))
      .sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());
  }, [filteredData]);


  const sessionsByRegion = useMemo(() => {
    const regionData = filteredData.reduce((acc, item) => {
      if (item.region && item.region !== '(not set)') {
        acc[item.region] = (acc[item.region] || 0) + item.sessions;
      }
      return acc;
    }, {} as Record<string, number>);

    return Object.entries(regionData).map(([name, sessions]) => ({ name, sessions }));
  }, [filteredData]);

  const sessionsByDevice = useMemo(() => {
    const deviceData = filteredData.reduce((acc, item) => {
      acc[item.device_category] = (acc[item.device_category] || 0) + item.sessions;
      return acc;
    }, {} as Record<string, number>);

    return Object.entries(deviceData).map(([name, value]) => ({
      name,
      value,
      fill: (chartConfigDevice[name.toLowerCase() as keyof typeof chartConfigDevice] || { color: '#8884d8' }).color,
    }));
  }, [filteredData]);

  const usersByBrowser = useMemo(() => {
    const browserData = filteredData.reduce((acc, item) => {
      acc[item.browser] = (acc[item.browser] || 0) + item.unique_users;
      return acc;
    }, {} as Record<string, number>);

    return Object.entries(browserData).map(([name, users]) => ({ name, users }));
  }, [filteredData]);

  const columns: ColumnDef<AnalyticsData>[] = useMemo(
    () => [
      {
        accessorKey: 'event_date',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() => column.toggleSorting(column.getIsSorted() === "asc")}
            >
              Fecha
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          )
        },
        cell: ({ row }) => format(parse(row.original.event_date, 'yyyyMMdd', new Date()), 'dd/MM/yyyy'),
      },
      { accessorKey: 'country', header: 'País' },
      { accessorKey: 'region', header: 'Región' },
      { accessorKey: 'sessions', header: 'Sesiones' },
      { accessorKey: 'page_views', header: 'Vistas de Página' },
      { accessorKey: 'unique_users', header: 'Usuarios Únicos' },
      {
        accessorKey: 'avg_session_duration_seconds',
        header: 'Duración Media (s)',
        cell: ({ row }) => Math.round(row.original.avg_session_duration_seconds),
      },
    ],
    []
  );

  const table = useReactTable({
    data: filteredData,
    columns,
    state: { sorting, columnFilters },
    onSortingChange: setSorting,
    onColumnFiltersChange: setColumnFilters,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: getSortedRowModel(),
    getFilteredRowModel: getFilteredRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
  });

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
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Analíticas</h1>
        </div>
        <div className="flex items-center gap-4">
          <Popover>
            <PopoverTrigger asChild>
              <Button id="date" variant={"outline"} className={cn("w-[260px] justify-start text-left font-normal", !date && "text-muted-foreground")}>
                <CalendarIcon className="mr-2 h-4 w-4" />
                {date?.from ? (
                  date.to ? (
                    <>{format(date.from, "LLL dd, y", { locale: es })} - {format(date.to, "LLL dd, y", { locale: es })}</>
                  ) : (
                    format(date.from, "LLL dd, y", { locale: es })
                  )
                ) : (
                  <span>Selecciona un rango de fechas</span>
                )}
              </Button>
            </PopoverTrigger>
            <PopoverContent className="w-auto p-0" align="end">
              <Calendar initialFocus mode="range" defaultMonth={date?.from} selected={date} onSelect={setDate} numberOfMonths={2} locale={es} />
            </PopoverContent>
          </Popover>
          <UserNav />
        </div>
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">Total Sesiones</CardTitle>
              <BarChart2 className="h-4 w-4 text-muted-foreground" />
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-8 w-24" /> : <div className="text-2xl font-bold">{kpis.totalSessions.toLocaleString()}</div>}
            </CardContent>
          </Card>
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">Vistas de Página</CardTitle>
              <Eye className="h-4 w-4 text-muted-foreground" />
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-8 w-24" /> : <div className="text-2xl font-bold">{kpis.totalPageViews.toLocaleString()}</div>}
            </CardContent>
          </Card>
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">Acceso Usuarios Semanales</CardTitle>
              <Users className="h-4 w-4 text-muted-foreground" />
            </CardHeader>
            <CardContent>
              {loading || weeklyUniqueUsers === null ? <Skeleton className="h-8 w-24" /> : <div className="text-2xl font-bold">{weeklyUniqueUsers.toLocaleString()}</div>}
            </CardContent>
          </Card>
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">Duración Media Sesión</CardTitle>
              <Clock className="h-4 w-4 text-muted-foreground" />
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-8 w-24" /> : <div className="text-2xl font-bold">{kpis.avgSessionDuration}s</div>}
            </CardContent>
          </Card>
        </div>

        <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-7">
          <Card className="lg:col-span-4">
            <CardHeader>
              <CardTitle>Evolución de Sesiones</CardTitle>
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-[300px] w-full" /> : (
                <ChartContainer config={chartConfigDefault} className="min-h-[300px] w-full">
                  <ResponsiveContainer>
                    <AreaChart data={sessionsByDate} margin={{ top: 10, right: 30, left: 0, bottom: 0 }}>
                      <CartesianGrid strokeDasharray="3 3" />
                      <XAxis dataKey="date" tickFormatter={(tick) => format(new Date(tick), 'dd/MM')} />
                      <YAxis />
                      <Tooltip content={<ChartTooltipContent />} />
                      <Area type="monotone" dataKey="sessions" stroke="var(--color-value)" fill="var(--color-value)" fillOpacity={0.3} name="Sesiones" />
                    </AreaChart>
                  </ResponsiveContainer>
                </ChartContainer>
              )}
            </CardContent>
          </Card>

          <Card className="lg:col-span-3">
            <CardHeader>
              <CardTitle>Uso por Dispositivo</CardTitle>
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-[300px] w-full" /> : (
                <ChartContainer config={chartConfigDevice} className="min-h-[300px] w-full">
                  <ResponsiveContainer>
                    <PieChart>
                      <Tooltip content={<ChartTooltipContent hideLabel />} />
                      <Pie data={sessionsByDevice} dataKey="value" nameKey="name" cx="50%" cy="50%" outerRadius={100} labelLine={false} label>
                        {sessionsByDevice.map((entry) => (
                          <Cell key={`cell-${entry.name}`} fill={entry.fill} />
                        ))}
                      </Pie>
                      <Legend />
                    </PieChart>
                  </ResponsiveContainer>
                </ChartContainer>
              )}
            </CardContent>
          </Card>
        </div>

        <div className="grid gap-6 md:grid-cols-2">
          <Card>
            <CardHeader>
              <CardTitle>Sesiones por Región</CardTitle>
              <CardDescription>Top 10 regiones con más sesiones.</CardDescription>
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-[350px] w-full" /> : (
                <ChartContainer config={chartConfigDefault} className="min-h-[350px] w-full">
                  <ResponsiveContainer>
                    <BarChart data={sessionsByRegion.sort((a, b) => b.sessions - a.sessions).slice(0, 10)} layout="vertical" margin={{ left: 50 }}>
                      <CartesianGrid strokeDasharray="3 3" />
                      <XAxis type="number" />
                      <YAxis dataKey="name" type="category" width={120} tick={{ fontSize: 12 }} />
                      <Tooltip content={<ChartTooltipContent />} />
                      <Bar dataKey="sessions" fill="var(--color-value)" name="Sesiones" />
                    </BarChart>
                  </ResponsiveContainer>
                </ChartContainer>
              )}
            </CardContent>
          </Card>
          <Card>
            <CardHeader>
              <CardTitle>Navegadores más Usados</CardTitle>
              <CardDescription>Sesiones totales por navegador.</CardDescription>
            </CardHeader>
            <CardContent>
              {loading ? <Skeleton className="h-[350px] w-full" /> : (
                <ChartContainer config={{ users: { label: 'Usuarios', color: 'hsl(var(--chart-2))' } }} className="min-h-[350px] w-full">
                  <ResponsiveContainer>
                    <BarChart data={usersByBrowser.sort((a, b) => b.users - a.users).slice(0, 10)}>
                      <CartesianGrid strokeDasharray="3 3" />
                      <XAxis dataKey="name" />
                      <YAxis />
                      <Tooltip content={<ChartTooltipContent />} />
                      <Bar dataKey="users" fill="var(--color-users)" name="Usuarios" />
                    </BarChart>
                  </ResponsiveContainer>
                </ChartContainer>
              )}
            </CardContent>
          </Card>
        </div>

        <Card>
          <CardHeader>
            <CardTitle>Detalle de Sesiones</CardTitle>
          </CardHeader>
          <CardContent>
            <div className="rounded-md border">
              <Table>
                <TableHeader>
                  {table.getHeaderGroups().map((headerGroup) => (
                    <TableRow key={headerGroup.id}>
                      {headerGroup.headers.map((header) => (
                        <TableHead key={header.id}>
                          {header.isPlaceholder ? null : flexRender(header.column.columnDef.header, header.getContext())}
                        </TableHead>
                      ))}
                    </TableRow>
                  ))}
                </TableHeader>
                <TableBody>
                  {loading ? (
                    Array.from({ length: 5 }).map((_, index) => (
                      <TableRow key={index}>
                        <TableCell colSpan={columns.length}><Skeleton className="h-5 w-full" /></TableCell>
                      </TableRow>
                    ))
                  ) : table.getRowModel().rows?.length ? (
                    table.getRowModel().rows.map((row) => (
                      <TableRow key={row.id}>
                        {row.getVisibleCells().map((cell) => (
                          <TableCell key={cell.id}>
                            {flexRender(cell.column.columnDef.cell, cell.getContext())}
                          </TableCell>
                        ))}
                      </TableRow>
                    ))
                  ) : (
                    <TableRow>
                      <TableCell colSpan={columns.length} className="h-24 text-center">
                        No se encontraron resultados.
                      </TableCell>
                    </TableRow>
                  )}
                </TableBody>
              </Table>
            </div>
          </CardContent>
        </Card>

      </main>
    </div>
  );
}
