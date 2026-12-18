
'use client';

import { useState, useEffect, useMemo } from 'react';
import { collection, getDocs, query, Timestamp } from 'firebase/firestore';
import { db } from '@/lib/firebase';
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
import { Pie, PieChart, Cell, Tooltip, Legend, ResponsiveContainer } from 'recharts';
import {
  ChartContainer,
  ChartTooltipContent,
} from '@/components/ui/chart';
import { Skeleton } from '@/components/ui/skeleton';
import type { Chat, ReviewListItem, User } from '@/lib/types';
import { ThumbsUp, ThumbsDown, MessageCircle, MoreHorizontal, Search, ArrowUpDown, Calendar as CalendarIcon, X, ChevronsLeft, ChevronLeft, ChevronRight, ChevronsRight } from 'lucide-react';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Badge } from '@/components/ui/badge';
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuTrigger } from '@/components/ui/dropdown-menu';
import { Button } from '@/components/ui/button';
import { useRouter } from 'next/navigation';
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
  FilterFn,
  Row,
} from '@tanstack/react-table';
import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { Calendar } from '@/components/ui/calendar';
import { DateRange } from 'react-day-picker';
import { format } from 'date-fns';
import { es } from 'date-fns/locale';
import { cn } from '@/lib/utils';

const chartConfig = {
  value: {
    label: 'Reseñas',
  },
  Positivas: {
    label: 'Positivas',
    color: 'hsl(var(--chart-2))',
  },
  Negativas: {
    label: 'Negativas',
    color: 'hsl(var(--destructive))',
  },
};

const dateRangeFilterFn: FilterFn<any> = (row, columnId, value: { from?: Date, to?: Date }, addMeta) => {
  const dateValue = row.getValue(columnId);
  let date = 0;
  if (dateValue instanceof Date) {
    date = dateValue.getTime();
  } else if (dateValue && typeof dateValue === 'object' && 'toDate' in dateValue) {
    date = (dateValue as { toDate: () => Date }).toDate().getTime();
  } else if (typeof dateValue === 'number') {
    date = dateValue;
  }

  const { from, to } = value;

  if (from && !to) {
    return date >= from.getTime();
  } else if (!from && to) {
    return date <= to.setHours(23, 59, 59, 999);
  } else if (from && to) {
    const toDate = new Date(to);
    toDate.setHours(23, 59, 59, 999);
    return date >= from.getTime() && date <= toDate.getTime();
  }
  return true;
}


const ExpandableCell = ({ text }: { text: string }) => {
  const [isExpanded, setIsExpanded] = useState(false);

  const needsExpansion = text.split('\n').length > 3 || text.length > 150;

  return (
    <div className="max-w-[300px]">
      <p className={cn("whitespace-pre-wrap", !isExpanded ? "line-clamp-3" : "")}>
        {text}
      </p>
      {needsExpansion && (
        <button
          onClick={() => setIsExpanded(!isExpanded)}
          className="text-blue-600 hover:underline text-sm mt-1"
        >
          {isExpanded ? 'Ver menos' : 'Ver más'}
        </button>
      )}
    </div>
  );
};


export default function ReviewsPage() {
  const [reviewData, setReviewData] = useState<{ name: string; value: number; fill: string }[]>([]);
  const [reviewsList, setReviewsList] = useState<ReviewListItem[]>([]);
  const [totalReviews, setTotalReviews] = useState(0);
  const [positiveReviews, setPositiveReviews] = useState(0);
  const [negativeReviews, setNegativeReviews] = useState(0);
  const [loading, setLoading] = useState(true);
  const router = useRouter();
  const { showAuthDialog } = useAuthDialog();

  const [sorting, setSorting] = useState<SortingState>([]);
  const [columnFilters, setColumnFilters] = useState<ColumnFiltersState>([]);
  const [date, setDate] = useState<DateRange | undefined>(undefined);

  useEffect(() => {
    const fetchReviews = async () => {
      setLoading(true);
      try {
        const chatsCollection = collection(db, 'chats');
        const usersCollection = collection(db, 'users');

        const [chatsSnapshot, usersSnapshot] = await Promise.all([
          getDocs(chatsCollection),
          getDocs(usersCollection),
        ]);

        // Check if data is empty - show login dialog
        if (chatsSnapshot.docs.length === 0 && usersSnapshot.docs.length === 0) {
          showAuthDialog();
          setLoading(false);
          return;
        }

        const userRoles = new Map<string, User['role']>();
        usersSnapshot.forEach(doc => {
          const userData = doc.data() as User;
          userRoles.set(doc.id, userData.role);
        });

        let positive = 0;
        let negative = 0;
        const listItems: ReviewListItem[] = [];

        chatsSnapshot.docs.forEach(doc => {
          const chatData = doc.data() as Chat;
          const chatId = doc.id;

          if (chatData.messages && chatData.messages.length > 0) {
            const messages = [...chatData.messages].sort((a, b) => (a.date?.toDate()?.getTime() || 0) - (b.date?.toDate()?.getTime() || 0));

            messages.forEach((message, index) => {
              if (message.quality) {
                const reseña = message.quality === 'like' ? 'Positiva' : 'Negativa';

                if (reseña === 'Positiva') positive++;
                else negative++;

                if (index > 0) {
                  listItems.push({
                    chatId: chatId,
                    pregunta: messages[index - 1].content || 'N/A',
                    respuesta: message.content || 'N/A',
                    reseña: reseña,
                    date: message.date,
                    role: userRoles.get(chatData.userId) || 'N/A',
                  });
                }
              }
            });
          }
        });

        const total = positive + negative;
        setTotalReviews(total);
        setPositiveReviews(positive);
        setNegativeReviews(total - positive);

        listItems.sort((a, b) => b.date.toDate().getTime() - a.date.toDate().getTime());
        setReviewsList(listItems);

        const dataForChart = [
          { name: 'Positivas', value: positive, fill: chartConfig.Positivas.color },
          { name: 'Negativas', value: negative, fill: chartConfig.Negativas.color },
        ];

        setReviewData(dataForChart);

      } catch (error: any) {
        console.error('Error fetching reviews:', error);
        // If permission denied, show auth dialog
        if (error.code === 'permission-denied') {
          showAuthDialog();
        }
      } finally {
        setLoading(false);
      }
    };

    fetchReviews();
  }, [showAuthDialog]);

  const formatDate = (date: any) => {
    if (!date) return 'N/A';
    if (date.toDate) {
      return new Intl.DateTimeFormat('es-ES', {
        dateStyle: 'medium',
        timeStyle: 'short',
      }).format(date.toDate());
    }
    if (date instanceof Date) {
      return new Intl.DateTimeFormat('es-ES', { dateStyle: 'medium', timeStyle: 'short' }).format(date);
    }
    return 'N/A';
  };

  const columns: ColumnDef<ReviewListItem>[] = useMemo(
    () => [
      {
        accessorKey: 'pregunta',
        header: ({ column }) => (
          <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === 'asc')}>
            Pregunta
            <ArrowUpDown className="ml-2 h-4 w-4" />
          </Button>
        ),
        cell: ({ row }) => <ExpandableCell text={row.original.pregunta} />,
      },
      {
        accessorKey: 'respuesta',
        header: ({ column }) => (
          <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === 'asc')}>
            Respuesta
            <ArrowUpDown className="ml-2 h-4 w-4" />
          </Button>
        ),
        cell: ({ row }) => <ExpandableCell text={row.original.respuesta} />,
      },
      {
        accessorKey: 'reseña',
        header: ({ column }) => (
          <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === 'asc')}>
            Reseña
            <ArrowUpDown className="ml-2 h-4 w-4" />
          </Button>
        ),
        cell: ({ row }) => (
          <Badge variant={row.original.reseña === 'Positiva' ? 'secondary' : 'destructive'}>
            {row.original.reseña}
          </Badge>
        ),
      },
      {
        accessorKey: 'role',
        header: ({ column }) => (
          <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === 'asc')}>
            Rol
            <ArrowUpDown className="ml-2 h-4 w-4" />
          </Button>
        ),
        cell: ({ row }) => <Badge variant="outline">{row.original.role}</Badge>,
      },
      {
        accessorKey: 'date',
        header: ({ column }) => (
          <Button variant="ghost" onClick={() => column.toggleSorting(column.getIsSorted() === 'asc')}>
            Fecha
            <ArrowUpDown className="ml-2 h-4 w-4" />
          </Button>
        ),
        cell: ({ row }) => formatDate(row.original.date),
        filterFn: dateRangeFilterFn,
        accessorFn: (row) => row.date.toDate(),
      },
      {
        id: 'actions',
        header: () => <div className="text-right">Acciones</div>,
        cell: ({ row }) => (
          <div className="text-right">
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button aria-haspopup="true" size="icon" variant="ghost">
                  <MoreHorizontal className="h-4 w-4" />
                  <span className="sr-only">Alternar menú</span>
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align="end">
                <DropdownMenuLabel>Acciones</DropdownMenuLabel>
                <DropdownMenuItem onClick={() => router.push(`/reviews/${row.original.chatId}`)}>
                  Ver chat
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          </div>
        ),
      },
    ], [router]);


  const table = useReactTable({
    data: reviewsList,
    columns,
    state: {
      sorting,
      columnFilters,
    },
    onSortingChange: setSorting,
    onColumnFiltersChange: setColumnFilters,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: getSortedRowModel(),
    getFilteredRowModel: getFilteredRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
  });

  useEffect(() => {
    const createDateFilter = date ? { from: date.from, to: date.to } : undefined;
    table.getColumn('date')?.setFilterValue(createDateFilter);
  }, [date, table]);

  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">
            Reseñas de Usuarios
          </h1>
        </div>
        <UserNav />
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">
                Total Reseñas
              </CardTitle>
              <MessageCircle className="h-4 w-4 text-muted-foreground" />
            </CardHeader>
            <CardContent>
              {loading ? (
                <Skeleton className="h-8 w-24" />
              ) : (
                <div className="text-2xl font-bold">{totalReviews}</div>
              )}
            </CardContent>
          </Card>
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">
                Reseñas Positivas
              </CardTitle>
              <ThumbsUp className="h-4 w-4 text-green-500" />
            </CardHeader>
            <CardContent>
              {loading ? (
                <Skeleton className="h-8 w-24" />
              ) : (
                <div className="text-2xl font-bold">{positiveReviews}</div>
              )}
            </CardContent>
          </Card>
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
              <CardTitle className="text-sm font-medium">
                Reseñas Negativas
              </CardTitle>
              <ThumbsDown className="h-4 w-4 text-red-500" />
            </CardHeader>
            <CardContent>
              {loading ? (
                <Skeleton className="h-8 w-24" />
              ) : (
                <div className="text-2xl font-bold">{negativeReviews}</div>
              )}
            </CardContent>
          </Card>
        </div>
        <div className="grid gap-6">
          <Card>
            <CardHeader>
              <CardTitle>Distribución de Reseñas</CardTitle>
              <CardDescription>Porcentaje de reseñas positivas y negativas.</CardDescription>
            </CardHeader>
            <CardContent>
              {loading ? (
                <Skeleton className="h-[350px] w-full" />
              ) : (
                <ChartContainer config={chartConfig} className="min-h-[350px] w-full">
                  <ResponsiveContainer>
                    <PieChart>
                      <Tooltip
                        cursor={false}
                        content={<ChartTooltipContent hideLabel />}
                      />
                      <Legend />
                      <Pie
                        data={reviewData}
                        dataKey="value"
                        nameKey="name"
                        cx="50%"
                        cy="50%"
                        outerRadius={120}
                        labelLine={false}
                        label={({ cx, cy, midAngle, innerRadius, outerRadius, percent }) => {
                          const radius = innerRadius + (outerRadius - innerRadius) * 0.5;
                          const x = cx + radius * Math.cos(-midAngle * (Math.PI / 180));
                          const y = cy + radius * Math.sin(-midAngle * (Math.PI / 180));
                          return (
                            <text
                              x={x}
                              y={y}
                              fill="white"
                              textAnchor={x > cx ? 'start' : 'end'}
                              dominantBaseline="central"
                            >
                              {`${(percent * 100).toFixed(0)}%`}
                            </text>
                          );
                        }}
                      >
                        {reviewData.map((entry) => (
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
      </main>
    </div>
  );
}
