
'use client';

import { useEffect, useState, useMemo } from 'react';
import {
  MoreHorizontal,
  PlusCircle,
  Search,
  ArrowUpDown,
  ChevronLeft,
  ChevronRight,
  ChevronsLeft,
  ChevronsRight,
  Calendar as CalendarIcon,
  X,
  FileDown,
  Eye,
  EyeOff
} from 'lucide-react';
import type { User } from '@/lib/types';
import { useAuthDialog } from '@/components/auth-check';
import { Button } from '@/components/ui/button';
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuTrigger,
  DropdownMenuSeparator,
} from '@/components/ui/dropdown-menu';
import { Input } from '@/components/ui/input';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { collection, getDocs, doc, updateDoc, deleteDoc, setDoc, Timestamp } from 'firebase/firestore';
import { app, db } from '@/lib/firebase';
import { getApps, initializeApp } from 'firebase/app';
import { createUserWithEmailAndPassword, getAuth, signOut } from 'firebase/auth';
import { Skeleton } from '@/components/ui/skeleton';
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
} from '@tanstack/react-table';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { useRouter } from 'next/navigation';
import { Badge } from '@/components/ui/badge';
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
  AlertDialogTrigger,
} from '@/components/ui/alert-dialog';
import { useToast } from '@/hooks/use-toast';
import { Row } from '@tanstack/react-table';
import { DateRange } from 'react-day-picker';
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from '@/components/ui/popover';
import { Calendar } from '@/components/ui/calendar';
import { format } from 'date-fns';
import { es } from 'date-fns/locale';
import { cn } from '@/lib/utils';
import jsPDF from 'jspdf';
import { autoTable } from 'jspdf-autotable';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger, DialogFooter, DialogClose } from '@/components/ui/dialog';
import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import * as z from 'zod';
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage } from '@/components/ui/form';
import { Checkbox } from '@/components/ui/checkbox';
import { DatePicker } from '@/components/ui/date-picker';
import { COMUNIDADES } from '@/lib/territorio';


const statusFilterFn: FilterFn<any> = (row: Row<User>, columnId: string, value: any, addMeta: (meta: any) => void) => {
  const status = row.original.status;
  if (!value || value === 'all') {
    return true;
  }
  // Solo los jóvenes tienen estado
  if (row.original.role !== 'Joven') return false;
  if (value === 'Activo') {
    return status !== 'Suspended';
  }
  if (value === 'Suspended') {
    return status === 'Suspended';
  }
  return true;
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

const addUserSchema = z.object({
  name: z.string().min(1, { message: "El nombre es obligatorio." }),
  surnames: z.string().min(1, { message: "Los apellidos son obligatorios." }),
  email: z.string().email({ message: "Por favor, introduce un email válido." }),
  password: z.string().min(6, { message: "La contraseña debe tener al menos 6 caracteres." }),
  role: z.enum(['Admin', 'Orientador', 'Joven'], { required_error: "Debes seleccionar un rol." }),
  birthdate: z.date({ required_error: "La fecha de nacimiento es obligatoria." }).refine(
    (date) => {
      const today = new Date();
      const sixteenYearsAgo = new Date(today.getFullYear() - 16, today.getMonth(), today.getDate());
      return date <= sixteenYearsAgo;
    },
    { message: "El usuario debe tener al menos 16 años." }
  ),
  location: z.enum(COMUNIDADES, { required_error: "Debes seleccionar una ubicación." }),
  useLocation: z.boolean().default(false),
  privacyPolicy: z.boolean().refine((val) => val === true, {
    message: "Debes aceptar la política de privacidad.",
  }),
});

export default function UsersPage() {
  const [users, setUsers] = useState<User[]>([]);
  const [loading, setLoading] = useState(true);
  const [sorting, setSorting] = useState<SortingState>([]);
  const [columnFilters, setColumnFilters] = useState<ColumnFiltersState>([]);
  const [date, setDate] = useState<DateRange | undefined>(undefined);
  const router = useRouter();
  const { toast } = useToast();
  const { showAuthDialog } = useAuthDialog();
  const [openAddUser, setOpenAddUser] = useState(false);
  const [showPassword, setShowPassword] = useState(false);

  const form = useForm<z.infer<typeof addUserSchema>>({
    resolver: zodResolver(addUserSchema),
    defaultValues: {
      name: "",
      surnames: "",
      email: "",
      password: "",
      useLocation: false,
      privacyPolicy: false,
    }
  });

  const fetchUsers = async () => {
    setLoading(true);
    try {
      const usersCollection = collection(db, 'users');
      const usersSnapshot = await getDocs(usersCollection);
      const usersList = usersSnapshot.docs.map(
        (doc) => ({ id: doc.id, ...doc.data() } as User)
      ).filter(user => !user.removed);

      // Check if data is empty - show login dialog
      if (usersList.length === 0) {
        showAuthDialog();
        setLoading(false);
        return;
      }

      setUsers(usersList);
    } catch (error: any) {
      console.error('Error fetching users: ', error);
      // If permission denied, show auth dialog
      if (error.code === 'permission-denied') {
        showAuthDialog();
        setLoading(false);
        return;
      }

      toast({
        variant: 'destructive',
        title: 'Error',
        description: 'No se pudieron cargar los usuarios.',
      });
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchUsers();
  }, [showAuthDialog]);

  const columns: ColumnDef<User>[] = useMemo(
    () => [
      {
        accessorKey: 'name',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Nombre
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => {
          const user = row.original;
          const fullName = `${user.name} ${user.surnames || ''}`;
          return (
            <div className="flex items-center gap-2">
              <Avatar className="h-8 w-8">
                <AvatarImage src={user.avatar} alt={user.name} data-ai-hint="user avatar" />
                <AvatarFallback>
                  {getInitials(user.name, user.surnames)}
                </AvatarFallback>
              </Avatar>
              <div>
                <div className="font-medium">{fullName}</div>
                <div className="text-sm text-muted-foreground">
                  {user.email}
                </div>
              </div>
            </div>
          );
        },
        accessorFn: (row) => `${row.name} ${row.surnames || ''}`,
      },
      {
        accessorKey: 'email',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Correo electrónico
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => row.original.email,
        enableHiding: true,
      },
      {
        accessorKey: 'surnames',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Apellidos
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => row.original.surnames || '',
        enableHiding: true,
      },
      {
        accessorKey: 'role',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Rol
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
      },
      {
        accessorKey: 'status',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Estado
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        filterFn: statusFilterFn,
        cell: ({ row }) => {
          const user = row.original;
          // Solo los jóvenes llevan estado en el panel.
          if (user.role !== 'Joven') return <span aria-label="Sin estado">—</span>;
          const isSuspended = user.status === 'Suspended';
          return (
            <Badge variant={isSuspended ? 'destructive' : 'secondary'}>
              {isSuspended ? 'Inhabilitado' : 'Activo'}
            </Badge>
          )
        }
      },
      {
        accessorKey: 'place',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Ubicación
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => row.original.place || 'N/A',
      },
      {
        accessorKey: 'createDate',
        header: ({ column }) => {
          return (
            <div className="text-right">
              <Button
                variant="ghost"
                onClick={() =>
                  column.toggleSorting(column.getIsSorted() === 'asc')
                }
              >
                Creado el
                <ArrowUpDown className="ml-2 h-4 w-4" />
              </Button>
            </div>
          );
        },
        cell: ({ row }) => {
          const date = row.original.createDate;
          if (!date) return <div className="text-right">N/A</div>;

          let formattedDate = 'N/A';
          if (date && typeof date === 'object' && 'toDate' in date) {
            formattedDate = format((date as Timestamp).toDate(), 'dd/MM/yyyy');
          } else if (date instanceof Date) {
            formattedDate = format(date, 'dd/MM/yyyy');
          }

          return <div className="text-right">{formattedDate}</div>
        },
        accessorFn: (row) => {
          const dateStr = row.createDate;
          if (!dateStr) return 0;

          if (dateStr && typeof dateStr === 'object' && 'toDate' in dateStr) {
            return (dateStr as { toDate: () => Date }).toDate().getTime();
          }
          if (dateStr instanceof Date) {
            return dateStr.getTime();
          }
          return 0;
        },
        filterFn: dateRangeFilterFn
      },
      {
        id: 'actions',
        cell: ({ row }) => {
          const user = row.original;
          const isSuspended = user.status === 'Suspended';

          return (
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
                  <DropdownMenuItem onClick={() => router.push(`/users/${row.original.id}`)}>Ver detalle</DropdownMenuItem>

                  {isSuspended ? (
                    <AlertDialog>
                      <AlertDialogTrigger asChild>
                        <DropdownMenuItem onSelect={(e) => e.preventDefault()}>Habilitar</DropdownMenuItem>
                      </AlertDialogTrigger>
                      <AlertDialogContent>
                        <AlertDialogHeader>
                          <AlertDialogTitle>¿Estás seguro de que quieres habilitar a este usuario?</AlertDialogTitle>
                          <AlertDialogDescription>
                            Esta acción cambiará el estado del usuario a "Activo".
                          </AlertDialogDescription>
                        </AlertDialogHeader>
                        <AlertDialogFooter>
                          <AlertDialogCancel>Cancelar</AlertDialogCancel>
                          <AlertDialogAction onClick={() => handleEnableUser(user.id)}>Habilitar</AlertDialogAction>
                        </AlertDialogFooter>
                      </AlertDialogContent>
                    </AlertDialog>
                  ) : (
                    <AlertDialog>
                      <AlertDialogTrigger asChild>
                        <DropdownMenuItem onSelect={(e) => e.preventDefault()}>Suspender</DropdownMenuItem>
                      </AlertDialogTrigger>
                      <AlertDialogContent>
                        <AlertDialogHeader>
                          <AlertDialogTitle>¿Estás seguro de que quieres suspender a este usuario?</AlertDialogTitle>
                          <AlertDialogDescription>
                            Esta acción cambiará el estado del usuario a "Suspendido".
                          </AlertDialogDescription>
                        </AlertDialogHeader>
                        <AlertDialogFooter>
                          <AlertDialogCancel>Cancelar</AlertDialogCancel>
                          <AlertDialogAction onClick={() => handleSuspendUser(user.id)}>Suspender</AlertDialogAction>
                        </AlertDialogFooter>
                      </AlertDialogContent>
                    </AlertDialog>
                  )}

                  <DropdownMenuSeparator />
                  <AlertDialog>
                    <AlertDialogTrigger asChild>
                      <DropdownMenuItem className="text-destructive" onSelect={(e) => e.preventDefault()}>Eliminar</DropdownMenuItem>
                    </AlertDialogTrigger>
                    <AlertDialogContent>
                      <AlertDialogHeader>
                        <AlertDialogTitle>¿Estás absolutamente seguro?</AlertDialogTitle>
                        <AlertDialogDescription>
                          Esta acción no se puede deshacer. Esto eliminará permanentemente al usuario.
                        </AlertDialogDescription>
                      </AlertDialogHeader>
                      <AlertDialogFooter>
                        <AlertDialogCancel>Cancelar</AlertDialogCancel>
                        <AlertDialogAction onClick={() => handleDeleteUser(user.id)} className="bg-destructive hover:bg-destructive/90">Eliminar</AlertDialogAction>
                      </AlertDialogFooter>
                    </AlertDialogContent>
                  </AlertDialog>
                </DropdownMenuContent>
              </DropdownMenu>
            </div>
          )
        },
      },
    ],
    [router]
  );

  const table = useReactTable({
    data: users,
    columns,
    getCoreRowModel: getCoreRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
    onSortingChange: setSorting,
    getSortedRowModel: getSortedRowModel(),
    onColumnFiltersChange: setColumnFilters,
    getFilteredRowModel: getFilteredRowModel(),
    initialState: {
      columnVisibility: {
        surnames: false,
        email: false
      }
    },
    state: {
      sorting,
      columnFilters,
    },
  });

  useEffect(() => {
    const createDateFilter = date ? { from: date.from, to: date.to } : undefined;
    table.getColumn('createDate')?.setFilterValue(createDateFilter);
  }, [date, table]);


  const handleSuspendUser = async (userId: string) => {
    try {
      const userDocRef = doc(db, 'users', userId);
      await updateDoc(userDocRef, {
        status: 'Suspended',
      });

      setUsers(prevUsers => prevUsers.map(u => u.id === userId ? { ...u, status: 'Suspended' } : u));

      toast({
        title: 'Usuario suspendido',
        description: 'El estado del usuario se ha cambiado a "Suspendido" en la base de datos.',
      });
    } catch (error) {
      console.error('Error suspending user: ', error);
      toast({
        variant: 'destructive',
        title: 'Error',
        description: 'No se pudo actualizar el estado del usuario en Firestore.',
      });
    }
  };

  const handleEnableUser = async (userId: string) => {
    try {
      const userDocRef = doc(db, 'users', userId);
      await updateDoc(userDocRef, {
        status: 'Activo',
      });

      setUsers(prevUsers => prevUsers.map(u => u.id === userId ? { ...u, status: 'Activo' } : u));

      toast({
        title: 'Usuario habilitado',
        description: 'El estado del usuario se ha cambiado a "Activo" en la base de datos.',
      });
    } catch (error) {
      console.error('Error enabling user: ', error);
      toast({
        variant: 'destructive',
        title: 'Error',
        description: 'No se pudo actualizar el estado del usuario en Firestore.',
      });
    }
  };

  const handleDeleteUser = async (userId: string) => {
    try {
      const userDocRef = doc(db, 'users', userId);
      await updateDoc(userDocRef, {
        removed: true,
        removedAt: Timestamp.now(),
      });
      setUsers(prevUsers => prevUsers.filter(u => u.id !== userId));
      toast({
        title: 'Usuario eliminado',
        description: 'El usuario ha sido marcado como eliminado.',
      });
    } catch (error) {
      console.error('Error deleting user: ', error);
      toast({
        variant: 'destructive',
        title: 'Error',
        description: 'No se pudo eliminar el usuario.',
      });
    }
  };

  const getInitials = (name?: string, surnames?: string) => {
    if (!name) return 'U';
    const nameParts = name.split(' ');
    if (surnames) {
      return `${nameParts[0][0]}${surnames.split(' ')[0][0]}`.toUpperCase();
    }
    if (nameParts.length > 1 && nameParts[1]) {
      return `${nameParts[0][0]}${nameParts[1][0]}`.toUpperCase();
    }
    return name.substring(0, 2).toUpperCase();
  };

  const getStatusText = (user: User) => {
    if (user.role !== 'Joven') return '';
    if (user.status === 'Suspended') {
      return 'Inhabilitado';
    }
    return 'Activo';
  };

  const formatDate = (date: any) => {
    if (!date) return 'N/A';
    if (date.toDate) { // Firestore Timestamp
      return new Intl.DateTimeFormat('es-ES', { day: '2-digit', month: '2-digit', year: 'numeric' }).format(date.toDate());
    }
    if (date instanceof Date) { // JavaScript Date
      return new Intl.DateTimeFormat('es-ES', { day: '2-digit', month: '2-digit', year: 'numeric' }).format(date);
    }
    return 'N/A';
  }

  const handleExportCSV = () => {
    const data = table.getFilteredRowModel().rows.map(row => row.original);
    const headers = ['Nombre', 'Apellidos', 'Email', 'Rol', 'Estado', 'Ubicación', 'Creado el'];
    const csvContent = [
      headers.join(','),
      ...data.map(user => [
        `"${user.name || ''}"`,
        `"${user.surnames || ''}"`,
        `"${user.email || ''}"`,
        `"${user.role || ''}"`,
        `"${getStatusText(user)}"`,
        `"${user.place || ''}"`,
        `"${formatDate(user.createDate)}"`
      ].join(','))
    ].join('\n');

    const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
    const link = document.createElement('a');
    const url = URL.createObjectURL(blob);
    link.setAttribute('href', url);
    link.setAttribute('download', 'usuarios.csv');
    link.style.visibility = 'hidden';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  const handleExportPDF = () => {
    const doc = new jsPDF();
    const tableData = table.getFilteredRowModel().rows.map(row => {
      const user = row.original;
      return [
        user.name,
        user.surnames || '',
        user.email,
        user.role,
        getStatusText(user),
        user.place || '',
        formatDate(user.createDate)
      ];
    });

    autoTable(doc, {
      head: [['Nombre', 'Apellidos', 'Email', 'Rol', 'Estado', 'Ubicación', 'Creado el']],
      body: tableData,
    });

    doc.save('usuarios.pdf');
  };

  const handleCreateUser = async (values: z.infer<typeof addUserSchema>) => {
    try {
      // 1. Create user in Firebase Authentication, en una app aparte: en `auth` la
      // cuenta nueva sustituiría la sesión del admin y las reglas no dejarían escribir el doc.
      const altaAuth = getAuth(getApps().find((a) => a.name === 'alta') ?? initializeApp(app.options, 'alta'));
      const userCredential = await createUserWithEmailAndPassword(altaAuth, values.email, values.password);
      const user = userCredential.user;
      await signOut(altaAuth);

      // 2. Use the UID as the document ID in Firestore
      const newUser: Omit<User, 'id'> = {
        name: values.name,
        surnames: values.surnames,
        email: values.email,
        role: values.role as User['role'],
        status: 'Activo',
        createDate: Timestamp.now(),
        birthdate: values.birthdate,
        place: values.location,
        checkPlace: values.useLocation,
        avatar: `https://placehold.co/400x400.png`,
      };

      // 3. Save user data to Firestore in users/{uid}
      await setDoc(doc(db, 'users', user.uid), newUser);

      toast({
        title: "Usuario creado",
        description: "El nuevo usuario ha sido añadido correctamente.",
      });

      setOpenAddUser(false);
      form.reset();
      fetchUsers(); // Refresh the user list
    } catch (error: any) {
      console.error("Error creating user:", error);
      toast({
        variant: "destructive",
        title: "Error al crear el usuario",
        description: error.code === 'auth/email-already-in-use'
          ? 'El correo electrónico ya está en uso.'
          : error.message || "Ha ocurrido un error inesperado.",
      });
    }
  };


  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">
            Usuarios
          </h1>
        </div>
        <UserNav />
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <Card>
          <CardHeader>
            <CardTitle>Gestión de usuarios</CardTitle>
            <CardDescription>
              Una lista de todos los usuarios en el sistema.
            </CardDescription>
            <div className="flex flex-wrap items-center gap-4 pt-4">
              <div className="relative flex-grow">
                <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
                <Input
                  placeholder="Filtrar por nombre o apellidos..."
                  value={(table.getColumn('name')?.getFilterValue() as string) ?? ''}
                  onChange={(event) =>
                    table.getColumn('name')?.setFilterValue(event.target.value)
                  }
                  className="pl-8"
                />
              </div>
              <div className="relative flex-grow">
                <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
                <Input
                  placeholder="Filtrar por email..."
                  value={(table.getColumn('email')?.getFilterValue() as string) ?? ''}
                  onChange={(event) =>
                    table.getColumn('email')?.setFilterValue(event.target.value)
                  }
                  className="pl-8"
                />
              </div>
              <div className="relative flex-grow">
                <Select
                  value={(table.getColumn('role')?.getFilterValue() as string) ?? 'all'}
                  onValueChange={(value) =>
                    table.getColumn('role')?.setFilterValue(value === 'all' ? '' : value)
                  }
                >
                  <SelectTrigger>
                    <SelectValue placeholder="Filtrar por rol..." />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">Todos los roles</SelectItem>
                    <SelectItem value="Admin">Admin</SelectItem>
                    <SelectItem value="Orientador">Orientador</SelectItem>
                    <SelectItem value="Joven">Joven</SelectItem>
                  </SelectContent>
                </Select>
              </div>
              <div className="relative flex-grow">
                <Select
                  value={(table.getColumn('status')?.getFilterValue() as string) ?? 'all'}
                  onValueChange={(value) =>
                    table.getColumn('status')?.setFilterValue(value)
                  }
                >
                  <SelectTrigger>
                    <SelectValue placeholder="Filtrar por estado..." />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">Todos los estados</SelectItem>
                    <SelectItem value="Activo">Activo</SelectItem>
                    <SelectItem value="Suspended">Inhabilitado</SelectItem>
                  </SelectContent>
                </Select>
              </div>
              <div className="relative flex-grow">
                <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
                <Input
                  placeholder="Filtrar por ubicación..."
                  value={(table.getColumn('place')?.getFilterValue() as string) ?? ''}
                  onChange={(event) =>
                    table.getColumn('place')?.setFilterValue(event.target.value)
                  }
                  className="pl-8"
                />
              </div>
              <div className="relative flex-grow flex items-center">
                <Popover>
                  <PopoverTrigger asChild>
                    <Button
                      id="date"
                      variant={"outline"}
                      className={cn(
                        "w-full justify-start text-left font-normal",
                        !date && "text-muted-foreground"
                      )}
                    >
                      <CalendarIcon className="mr-2 h-4 w-4" />
                      {date?.from ? (
                        date.to ? (
                          <>
                            {format(date.from, "LLL dd, y", { locale: es })} -{" "}
                            {format(date.to, "LLL dd, y", { locale: es })}
                          </>
                        ) : (
                          format(date.from, "LLL dd, y", { locale: es })
                        )
                      ) : (
                        <span>Seleccionar rango</span>
                      )}
                    </Button>
                  </PopoverTrigger>
                  <PopoverContent className="w-auto p-0" align="start">
                    <Calendar
                      initialFocus
                      mode="range"
                      defaultMonth={date?.from}
                      selected={date}
                      onSelect={setDate}
                      numberOfMonths={2}
                      locale={es}
                    />
                  </PopoverContent>
                </Popover>
                {date && (
                  <Button
                    variant="ghost"
                    size="icon"
                    onClick={() => setDate(undefined)}
                    className="ml-2 h-8 w-8"
                  >
                    <X className="h-4 w-4" />
                  </Button>
                )}
              </div>
              <div className="ml-auto flex items-center gap-2">
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <Button variant="outline" className="h-8 gap-1">
                      <FileDown className="h-3.5 w-3.5" />
                      <span className="sr-only sm:not-sr-only sm:whitespace-nowrap">
                        Exportar
                      </span>
                    </Button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end">
                    <DropdownMenuItem onClick={handleExportCSV}>Exportar a CSV</DropdownMenuItem>
                    <DropdownMenuItem onClick={handleExportPDF}>Exportar a PDF</DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
                {/* <Dialog open={openAddUser} onOpenChange={setOpenAddUser}>
                    <DialogTrigger asChild>
                        <Button size="sm" className="h-8 gap-1">
                            <PlusCircle className="h-3.5 w-3.5" />
                            <span className="sr-only sm:not-sr-only sm:whitespace-nowrap">
                                Añadir usuario
                            </span>
                        </Button>
                    </DialogTrigger>
                    <DialogContent className="sm:max-w-lg h-[80vh] flex flex-col">
                        <DialogHeader>
                            <DialogTitle>Añadir nuevo usuario</DialogTitle>
                            <DialogDescription>
                                Completa la información para crear un nuevo usuario.
                            </DialogDescription>
                        </DialogHeader>
                        <div className="flex-grow overflow-y-auto px-6">
                            <Form {...form}>
                                <form onSubmit={form.handleSubmit(handleCreateUser)} className="grid gap-4 py-4 px-6">
                                    <FormField
                                        control={form.control}
                                        name="name"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Nombre</FormLabel>
                                                <FormControl>
                                                    <Input placeholder="John" {...field} />
                                                </FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="surnames"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Apellidos</FormLabel>
                                                <FormControl>
                                                    <Input placeholder="Doe" {...field} />
                                                </FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="email"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Email</FormLabel>
                                                <FormControl>
                                                    <Input type="email" placeholder="john.doe@example.com" {...field} />
                                                </FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="password"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Contraseña</FormLabel>
                                                <div className="relative">
                                                  <FormControl>
                                                      <Input type={showPassword ? 'text' : 'password'} {...field} />
                                                  </FormControl>
                                                  <Button
                                                      type="button"
                                                      variant="ghost"
                                                      size="icon"
                                                      className="absolute inset-y-0 right-0 h-full px-3"
                                                      onClick={() => setShowPassword(!showPassword)}
                                                  >
                                                      {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                                                      <span className="sr-only">{showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña'}</span>
                                                  </Button>
                                                </div>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="role"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Rol</FormLabel>
                                                <Select onValueChange={field.onChange} defaultValue={field.value}>
                                                    <FormControl>
                                                        <SelectTrigger>
                                                            <SelectValue placeholder="Selecciona un rol" />
                                                        </SelectTrigger>
                                                    </FormControl>
                                                    <SelectContent>
                                                        <SelectItem value="Admin">Admin</SelectItem>
                                                        <SelectItem value="Orientador">Orientador</SelectItem>
                                                        <SelectItem value="Joven">Joven</SelectItem>
                                                    </SelectContent>
                                                </Select>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="birthdate"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Fecha de nacimiento</FormLabel>
                                                <DatePicker
                                                    date={field.value}
                                                    onDateChange={field.onChange}
                                                />
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="location"
                                        render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Localización</FormLabel>
                                                <Select onValueChange={field.onChange} defaultValue={field.value}>
                                                    <FormControl>
                                                        <SelectTrigger>
                                                            <SelectValue placeholder="Selecciona una ubicación" />
                                                        </SelectTrigger>
                                                    </FormControl>
                                                    <SelectContent>
                                                        {COMUNIDADES.map((c) => (
                                                            <SelectItem key={c} value={c}>{c}</SelectItem>
                                                        ))}
                                                    </SelectContent>
                                                </Select>
                                                <FormMessage />
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="useLocation"
                                        render={({ field }) => (
                                            <FormItem className="flex flex-row items-center space-x-3 space-y-0 rounded-md border p-3 shadow-sm">
                                                <FormControl>
                                                    <Checkbox
                                                        checked={field.value}
                                                        onCheckedChange={field.onChange}
                                                    />
                                                </FormControl>
                                                <div className="space-y-1 leading-none">
                                                    <FormLabel>
                                                        Usar la ubicación en las conversaciones
                                                    </FormLabel>
                                                </div>
                                            </FormItem>
                                        )}
                                    />
                                    <FormField
                                        control={form.control}
                                        name="privacyPolicy"
                                        render={({ field }) => (
                                            <FormItem className="flex flex-row items-start space-x-3 space-y-0">
                                                <FormControl>
                                                    <Checkbox
                                                        checked={field.value}
                                                        onCheckedChange={field.onChange}
                                                    />
                                                </FormControl>
                                                <div className="space-y-1 leading-none">
                                                    <FormLabel>
                                                        Acepta la política de privacidad
                                                    </FormLabel>
                                                    <FormMessage />
                                                </div>
                                            </FormItem>
                                        )}
                                    />
                                    <DialogFooter className="sticky bottom-0 bg-background pt-4">
                                        <DialogClose asChild>
                                            <Button type="button" variant="secondary">
                                                Cancelar
                                            </Button>
                                        </DialogClose>
                                        <Button type="submit">Crear usuario</Button>
                                    </DialogFooter>
                                </form>
                            </Form>
                        </div>
                    </DialogContent>
                </Dialog> */}
              </div>
            </div>
          </CardHeader>
          <CardContent>
            <div className="rounded-md border">
              <Table>
                <TableHeader>
                  {table.getHeaderGroups().map((headerGroup) => (
                    <TableRow key={headerGroup.id}>
                      {headerGroup.headers.map((header) => {
                        return (
                          <TableHead key={header.id}>
                            {header.isPlaceholder
                              ? null
                              : flexRender(
                                header.column.columnDef.header,
                                header.getContext()
                              )}
                          </TableHead>
                        );
                      })}
                    </TableRow>
                  ))}
                </TableHeader>
                <TableBody>
                  {loading ? (
                    Array.from({ length: 5 }).map((_, index) => (
                      <TableRow key={index}>
                        <TableCell colSpan={columns.length}>
                          <div className="flex items-center gap-2">
                            <Skeleton className="h-8 w-8 rounded-full" />
                            <div className="space-y-1">
                              <Skeleton className="h-4 w-24" />
                              <Skeleton className="h-3 w-32" />
                            </div>
                          </div>
                        </TableCell>
                      </TableRow>
                    ))
                  ) : table.getRowModel().rows?.length ? (
                    table.getRowModel().rows.map((row) => (
                      <TableRow
                        key={row.id}
                        data-state={row.getIsSelected() && 'selected'}
                      >
                        {row.getVisibleCells().map((cell) => (
                          <TableCell key={cell.id}>
                            {flexRender(
                              cell.column.columnDef.cell,
                              cell.getContext()
                            )}
                          </TableCell>
                        ))}
                      </TableRow>
                    ))
                  ) : (
                    <TableRow>
                      <TableCell
                        colSpan={columns.length}
                        className="h-24 text-center"
                      >
                        No se han encontrado resultados.
                      </TableCell>
                    </TableRow>
                  )}
                </TableBody>
              </Table>
            </div>
            <div className="flex items-center justify-between space-x-2 py-4">
              <div className="flex-1 text-sm text-muted-foreground">
                {table.getFilteredRowModel().rows.length} de{' '}
                {users.length} fila(s) mostradas.
              </div>
              <div className="flex items-center space-x-6 lg:space-x-8">
                <div className="flex items-center space-x-2">
                  <p className="text-sm font-medium">Filas por página</p>
                  <Select
                    value={`${table.getState().pagination.pageSize}`}
                    onValueChange={(value) => {
                      table.setPageSize(Number(value))
                    }}
                  >
                    <SelectTrigger className="h-8 w-[70px]">
                      <SelectValue placeholder={table.getState().pagination.pageSize} />
                    </SelectTrigger>
                    <SelectContent side="top">
                      {[10, 20, 30, 40, 50].map((pageSize) => (
                        <SelectItem key={pageSize} value={`${pageSize}`}>
                          {pageSize}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <div className="flex w-[100px] items-center justify-center text-sm font-medium">
                  Página {table.getState().pagination.pageIndex + 1} de{' '}
                  {table.getPageCount()}
                </div>
                <div className="flex items-center space-x-2">
                  <Button
                    variant="outline"
                    className="hidden h-8 w-8 p-0 lg:flex"
                    onClick={() => table.setPageIndex(0)}
                    disabled={!table.getCanPreviousPage()}
                  >
                    <span className="sr-only">Ir a la primera página</span>
                    <ChevronsLeft className="h-4 w-4" />
                  </Button>
                  <Button
                    variant="outline"
                    className="h-8 w-8 p-0"
                    onClick={() => table.previousPage()}
                    disabled={!table.getCanPreviousPage()}
                  >
                    <span className="sr-only">Ir a la página anterior</span>
                    <ChevronLeft className="h-4 w-4" />
                  </Button>
                  <Button
                    variant="outline"
                    className="h-8 w-8 p-0"
                    onClick={() => table.nextPage()}
                    disabled={!table.getCanNextPage()}
                  >
                    <span className="sr-only">Ir a la página siguiente</span>
                    <ChevronRight className="h-4 w-4" />
                  </Button>
                  <Button
                    variant="outline"
                    className="hidden h-8 w-8 p-0 lg:flex"
                    onClick={() => table.setPageIndex(table.getPageCount() - 1)}
                    disabled={!table.getCanNextPage()}
                  >
                    <span className="sr-only">Ir a la última página</span>
                    <ChevronsRight className="h-4 w-4" />
                  </Button>
                </div>
              </div>
            </div>
          </CardContent>
        </Card>
      </main>
    </div>
  );
}
