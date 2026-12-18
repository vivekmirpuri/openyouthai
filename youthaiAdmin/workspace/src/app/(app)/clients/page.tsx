
'use client';

import { useEffect, useState, useMemo } from 'react';
import { collection, getDocs, doc, addDoc, Timestamp, getDoc } from 'firebase/firestore';
import { db } from '@/lib/firebase';
import { MoreHorizontal, PlusCircle, Search, ExternalLink, CheckCircle, XCircle, ArrowUpDown, ChevronLeft, ChevronRight, ChevronsLeft, ChevronsRight, FileDown, Trash2 } from 'lucide-react';
import type { SecondaryInfo, CategoryMap } from '@/lib/types';
import { Badge } from '@/components/ui/badge';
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
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { Checkbox } from '@/components/ui/checkbox';
import { Label } from '@/components/ui/label';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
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
} from '@tanstack/react-table';
import { useRouter } from 'next/navigation';
import { useToast } from '@/hooks/use-toast';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger, DialogFooter, DialogClose } from '@/components/ui/dialog';
import { useForm, useWatch, useFieldArray } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import * as z from 'zod';
import { Form, FormControl, FormField, FormItem, FormLabel, FormMessage, FormDescription } from '@/components/ui/form';
import { Switch } from '@/components/ui/switch';
import { Textarea } from '@/components/ui/textarea';

const addSecondaryInfoSchema = z.object({
  name: z.string().min(1, { message: "El nombre es obligatorio." }),
  web: z.string().url({ message: "Por favor, introduce una URL válida." }),
  description: z.string().min(1, { message: "La descripción es obligatoria." }),
  language: z.string().min(1, { message: "El idioma es obligatorio." }),
  frequency: z.enum(['years', 'months', 'weeks', 'days'], { required_error: "Debes seleccionar una frecuencia." }),
  metadataGeographicScope: z.enum(['Estatal', 'Comunidad Autónoma', 'Provincia', 'Municipio'], { required_error: "Debes seleccionar un ámbito." }),
  metadataRegion: z.string().optional(),
  metadataProvince: z.string().optional(),
  metadataMunicipality: z.string().optional(),
  metadataUserProfile: z.enum(['Participante', 'Orientador', 'Participante,Orientador'], { required_error: "Debes seleccionar un perfil." }),
  metadataUse: z.array(z.string()).refine(value => value.some(item => item), {
    message: "Debes seleccionar al menos un metadato de uso.",
  }),
  redirect: z.boolean().default(false),
  blackList: z.array(z.object({ value: z.string().url({ message: "Por favor introduce una URL válida." }) })).optional(),
  includeList: z.array(z.object({ value: z.string().url({ message: "Por favor introduce una URL válida." }) })).optional(),
});


export default function ClientsPage() {
  const [secondaryInfoData, setSecondaryInfoData] = useState<SecondaryInfo[]>([]);
  const [categories, setCategories] = useState<CategoryMap[]>([]);
  const [loading, setLoading] = useState(true);
  const [sorting, setSorting] = useState<SortingState>([]);
  const [columnFilters, setColumnFilters] = useState<ColumnFiltersState>([]);
  const router = useRouter();
  const { toast } = useToast();
  const [openAddInfo, setOpenAddInfo] = useState(false);

  const form = useForm<z.infer<typeof addSecondaryInfoSchema>>({
    resolver: zodResolver(addSecondaryInfoSchema),
    defaultValues: {
      name: "",
      web: "",
      description: "",
      language: "es",
      redirect: false,
      metadataRegion: "",
      metadataProvince: "",
      metadataMunicipality: "",
      metadataUse: [],
      blackList: [],
      includeList: [],
    }
  });

  const { fields: blackListFields, append: appendBlackList, remove: removeBlackList } = useFieldArray({
    control: form.control,
    name: "blackList",
  });

  const { fields: includeListFields, append: appendIncludeList, remove: removeIncludeList } = useFieldArray({
    control: form.control,
    name: "includeList",
  });
  
  const watchedScope = useWatch({
    control: form.control,
    name: 'metadataGeographicScope'
  });


  const fetchData = async () => {
    setLoading(true);
    try {
      const clientsCollection = collection(db, 'clients');
      const clientsSnapshot = await getDocs(clientsCollection);
      const clientsList = clientsSnapshot.docs.map(doc => ({ id: doc.id, ...doc.data() } as SecondaryInfo));
      setSecondaryInfoData(clientsList);

      const categoriesDocRef = doc(db, 'config', 'default');
      const categoriesDoc = await getDoc(categoriesDocRef);
      if (categoriesDoc.exists()) {
          const configData = categoriesDoc.data();
          if (configData && configData.categoriesMap) {
              const categoriesList = Object.keys(configData.categoriesMap).map(key => ({ id: key }));
              setCategories(categoriesList);
          }
      }

    } catch (error) {
      console.error("Error fetching data: ", error);
      toast({ variant: 'destructive', title: 'Error', description: 'No se pudieron cargar los datos.'});
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchData();
  }, [toast]);

  const handleCreateSecondaryInfo = async (values: z.infer<typeof addSecondaryInfoSchema>) => {
    try {
      const newInfo: Omit<SecondaryInfo, 'id'> = {
        ...values,
        metadataUse: values.metadataUse.join(','),
        metadataRegion: values.metadataRegion || "",
        metadataProvince: values.metadataProvince || "",
        metadataMunicipality: values.metadataMunicipality || "",
        createdate: Timestamp.now(),
        lastScraping: Timestamp.now(),
        scrapping: false,
        processed: false,
        agentImageUrl: "https://placehold.co/400x400.png",
        blackList: values.blackList?.map(item => item.value) || [],
        includeList: values.includeList?.map(item => item.value) || [],
        pendingUrlsFile: "",
        scrapedLinksFile: "",
        visitedUrlsFile: "",
      };

      await addDoc(collection(db, 'clients'), newInfo);
      
      toast({
        title: "Información creada",
        description: "El nuevo registro ha sido añadido correctamente.",
      });

      setOpenAddInfo(false);
      form.reset();
      fetchData(); // Refresh the data list
    } catch (error: any) {
       console.error("Error creating secondary info:", error);
      toast({
        variant: "destructive",
        title: "Error al crear",
        description: error.message || "Ha ocurrido un error inesperado.",
      });
    }
  };


  const columns: ColumnDef<SecondaryInfo>[] = useMemo(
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
        cell: ({ row }) => <div className="font-medium">{row.getValue('name')}</div>,
      },
      {
        accessorKey: 'web',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Web
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => (
          <a href={row.getValue('web')} target="_blank" rel="noopener noreferrer" className="flex items-center gap-1 text-blue-600 hover:underline">
            {row.getValue('web')}
            <ExternalLink className="h-3 w-3" />
          </a>
        ),
      },
      {
        accessorKey: 'scrapping',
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
        cell: ({ row }) => {
            const isScrapping = row.getValue('scrapping');
            return isScrapping ? (
                <Badge variant="default">Actualizando...</Badge>
            ) : (
                <Badge variant="secondary">Actualizada</Badge>
            )
        }
      },
      {
        accessorKey: 'redirect',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Redirección
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => (
          row.getValue('redirect') ? <CheckCircle className="h-5 w-5 text-green-500" /> : <XCircle className="h-5 w-5 text-red-500" />
        ),
        filterFn: (row, id, value) => {
          if (!value) return true;
          return row.getValue(id) === true;
        }
      },
      {
        accessorKey: 'metadataGeographicScope',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Ámbito
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => <Badge variant="outline">{row.getValue('metadataGeographicScope')}</Badge>,
      },
      {
        accessorKey: 'metadataRegion',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Comunidad Autónoma
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
      },
      {
        accessorKey: 'metadataProvince',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Provincia
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
      },
      {
        accessorKey: 'metadataMunicipality',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Municipio
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
      },
      {
        accessorKey: 'metadataUserProfile',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Perfil
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => <span>{row.getValue('metadataUserProfile')?.replace(/,/g, ', ')}</span>,
        filterFn: (row, id, value) => {
          if (!value || value === 'all') return true;
          return row.getValue(id) === value;
        },
      },
      {
        accessorKey: 'metadataUse',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Metadato
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
        cell: ({ row }) => <span>{row.getValue('metadataUse')?.replace(/,/g, ', ')}</span>,
      },
      {
        accessorKey: 'frequency',
        header: ({ column }) => {
          return (
            <Button
              variant="ghost"
              onClick={() =>
                column.toggleSorting(column.getIsSorted() === 'asc')
              }
            >
              Frecuencia
              <ArrowUpDown className="ml-2 h-4 w-4" />
            </Button>
          );
        },
      },
      {
        id: 'actions',
        cell: ({ row }) => (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button aria-haspopup="true" size="icon" variant="ghost">
                <MoreHorizontal className="h-4 w-4" />
                <span className="sr-only">Alternar menú</span>
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              <DropdownMenuLabel>Acciones</DropdownMenuLabel>
              <DropdownMenuItem onClick={() => router.push(`/clients/${row.original.id}`)}>Ver detalle</DropdownMenuItem>
              <DropdownMenuItem>Actualizar</DropdownMenuItem>
              <DropdownMenuItem>Eliminar</DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
        ),
      },
    ],
    [router]
  );

  const table = useReactTable({
    data: secondaryInfoData,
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
  
  const handleExportCSV = () => {
    const data = table.getFilteredRowModel().rows.map(row => row.original);
    const headers = ['Nombre', 'Web', 'Redirección', 'Ámbito Geográfico', 'Región', 'Provincia', 'Municipio', 'Perfil de Usuario', 'Metadato de Uso', 'Frecuencia', 'Fecha de Creación'];
    
    const getRedirectText = (redirect: boolean) => (redirect ? 'Sí' : 'No');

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

    const csvContent = [
      headers.join(','),
      ...data.map(item => [
        `"${item.name || ''}"`,
        `"${item.web || ''}"`,
        `"${getRedirectText(item.redirect)}"`,
        `"${item.metadataGeographicScope || ''}"`,
        `"${item.metadataRegion || ''}"`,
        `"${item.metadataProvince || ''}"`,
        `"${item.metadataMunicipality || ''}"`,
        `"${item.metadataUserProfile || ''}"`,
        `"${item.metadataUse || ''}"`,
        `"${item.frequency || ''}"`,
        `"${formatDate(item.createdate)}"`
      ].join(','))
    ].join('\n');

    const blob = new Blob([`\uFEFF${csvContent}`], { type: 'text/csv;charset=utf-8;' });
    const link = document.createElement('a');
    const url = URL.createObjectURL(blob);
    link.setAttribute('href', url);
    link.setAttribute('download', 'informacion_secundaria.csv');
    link.style.visibility = 'hidden';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  };

  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Información Secundaria</h1>
        </div>
        <UserNav />
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <Card>
          <CardHeader>
            <CardTitle>Gestión de Información secundaria</CardTitle>
            <CardDescription>
              Una lista de toda la información secundaria del sistema.
            </CardDescription>
            <div className="flex items-center gap-4 pt-4 flex-wrap">
                <div className="relative flex-grow min-w-[200px]">
                    <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
                    <Input placeholder="Buscar por nombre..." className="pl-8" value={(table.getColumn('name')?.getFilterValue() as string) ?? ''} onChange={(e) => table.getColumn('name')?.setFilterValue(e.target.value)} />
                </div>
                 <div className="relative flex-grow min-w-[200px]">
                    <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
                    <Input placeholder="Buscar por web..." className="pl-8" value={(table.getColumn('web')?.getFilterValue() as string) ?? ''} onChange={(e) => table.getColumn('web')?.setFilterValue(e.target.value)} />
                </div>
                <div className="flex items-center space-x-2">
                    <Checkbox
                        id="redirect-filter"
                        checked={(table.getColumn('redirect')?.getFilterValue() as boolean) ?? false}
                        onCheckedChange={(value) =>
                          table.getColumn('redirect')?.setFilterValue(value ? true : undefined)
                        }
                    />
                    <Label htmlFor="redirect-filter" className="text-sm font-medium">
                        Mostrar solo con redirección
                    </Label>
                </div>
                 <div className="relative flex-grow min-w-[200px]">
                    <Select value={(table.getColumn('metadataGeographicScope')?.getFilterValue() as string) ?? 'all'} onValueChange={(value) => table.getColumn('metadataGeographicScope')?.setFilterValue(value === 'all' ? '' : value)}>
                        <SelectTrigger><SelectValue placeholder="Filtrar por ámbito..." /></SelectTrigger>
                        <SelectContent>
                            <SelectItem value="all">Todos los ámbitos</SelectItem>
                            <SelectItem value="Estatal">Estatal</SelectItem>
                            <SelectItem value="Comunidad Autónoma">Comunidad Autónoma</SelectItem>
                            <SelectItem value="Provincia">Provincia</SelectItem>
                            <SelectItem value="Municipio">Municipio</SelectItem>
                        </SelectContent>
                    </Select>
                </div>
                <div className="relative flex-grow min-w-[180px]">
                     <Select value={(table.getColumn('metadataUserProfile')?.getFilterValue() as string) ?? 'all'} onValueChange={(value) => table.getColumn('metadataUserProfile')?.setFilterValue(value === 'all' ? '' : value)}>
                        <SelectTrigger><SelectValue placeholder="Filtrar por perfil..." /></SelectTrigger>
                        <SelectContent>
                            <SelectItem value="all">Todos los perfiles</SelectItem>
                            <SelectItem value="Participante">Participante</SelectItem>
                            <SelectItem value="Orientador">Orientador</SelectItem>
                            <SelectItem value="Participante,Orientador">Ambos</SelectItem>
                        </SelectContent>
                    </Select>
                </div>
                <div className="relative flex-grow min-w-[180px]">
                     <Select value={(table.getColumn('metadataUse')?.getFilterValue() as string) ?? 'all'} onValueChange={(value) => table.getColumn('metadataUse')?.setFilterValue(value === 'all' ? '' : value)}>
                        <SelectTrigger><SelectValue placeholder="Filtrar por metadato..." /></SelectTrigger>
                        <SelectContent>
                            <SelectItem value="all">Todos los metadatos</SelectItem>
                            {categories.map(cat => <SelectItem key={cat.id} value={cat.id}>{cat.id}</SelectItem>)}
                        </SelectContent>
                    </Select>
                </div>
                 <div className="relative flex-grow min-w-[180px]">
                     <Select value={(table.getColumn('frequency')?.getFilterValue() as string) ?? 'all'} onValueChange={(value) => table.getColumn('frequency')?.setFilterValue(value === 'all' ? '' : value)}>
                        <SelectTrigger><SelectValue placeholder="Filtrar por frecuencia..." /></SelectTrigger>
                        <SelectContent>
                            <SelectItem value="all">Toda Frecuencia</SelectItem>
                            <SelectItem value="years">Años</SelectItem>
                            <SelectItem value="months">Meses</SelectItem>
                            <SelectItem value="weeks">Semanas</SelectItem>
                            <SelectItem value="days">Días</SelectItem>
                        </SelectContent>
                    </Select>
                </div>
                 <div className="ml-auto flex items-center gap-2">
                    <Button variant="outline" className="h-8 gap-1" onClick={handleExportCSV}>
                        <FileDown className="h-3.5 w-3.5" />
                        <span className="sr-only sm:not-sr-only sm:whitespace-nowrap">
                            Exportar a CSV
                        </span>
                    </Button>
                    <Dialog open={openAddInfo} onOpenChange={setOpenAddInfo}>
                        <DialogTrigger asChild>
                            <Button size="sm" className="h-8 gap-1">
                                <PlusCircle className="h-4 w-4" />
                                Añadir Información
                            </Button>
                        </DialogTrigger>
                        <DialogContent className="sm:max-w-2xl h-[90vh] flex flex-col">
                            <DialogHeader>
                                <DialogTitle>Añadir Nueva Información Secundaria</DialogTitle>
                                <DialogDescription>
                                    Completa el formulario para añadir un nuevo registro.
                                </DialogDescription>
                            </DialogHeader>
                            <div className="flex-grow overflow-y-auto px-1 -mx-1 pr-4">
                                <Form {...form}>
                                    <form onSubmit={form.handleSubmit(handleCreateSecondaryInfo)} className="grid gap-4 py-4 pl-1">
                                        <FormField control={form.control} name="name" render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Nombre</FormLabel>
                                                <FormControl><Input placeholder="Nombre del sitio" {...field} /></FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )} />
                                        <FormField control={form.control} name="web" render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Web</FormLabel>
                                                <FormControl><Input placeholder="https://ejemplo.com" {...field} /></FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )} />
                                        <FormField control={form.control} name="description" render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Descripción</FormLabel>
                                                <FormControl><Textarea placeholder="Describe el sitio web..." {...field} /></FormControl>
                                                <FormMessage />
                                            </FormItem>
                                        )} />
                                        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                            <FormField control={form.control} name="language" render={({ field }) => (
                                                <FormItem>
                                                    <FormLabel>Idioma</FormLabel>
                                                    <FormControl><Input {...field} disabled /></FormControl>
                                                    <FormMessage />
                                                </FormItem>
                                            )} />
                                            <FormField control={form.control} name="frequency" render={({ field }) => (
                                                <FormItem>
                                                    <FormLabel>Frecuencia de Scraping</FormLabel>
                                                    <Select onValueChange={field.onChange} defaultValue={field.value}>
                                                        <FormControl><SelectTrigger><SelectValue placeholder="Selecciona frecuencia" /></SelectTrigger></FormControl>
                                                        <SelectContent>
                                                            <SelectItem value="years">Años</SelectItem>
                                                            <SelectItem value="months">Meses</SelectItem>
                                                            <SelectItem value="weeks">Semanas</SelectItem>
                                                            <SelectItem value="days">Días</SelectItem>
                                                        </SelectContent>
                                                    </Select>
                                                    <FormMessage />
                                                </FormItem>
                                            )} />
                                        </div>
                                        <FormField control={form.control} name="metadataGeographicScope" render={({ field }) => (
                                            <FormItem>
                                                <FormLabel>Ámbito Geográfico</FormLabel>
                                                 <Select onValueChange={field.onChange} defaultValue={field.value}>
                                                    <FormControl><SelectTrigger><SelectValue placeholder="Selecciona ámbito" /></SelectTrigger></FormControl>
                                                    <SelectContent>
                                                        <SelectItem value="Estatal">Estatal</SelectItem>
                                                        <SelectItem value="Comunidad Autónoma">Comunidad Autónoma</SelectItem>
                                                        <SelectItem value="Provincia">Provincia</SelectItem>
                                                        <SelectItem value="Municipio">Municipio</SelectItem>
                                                    </SelectContent>
                                                </Select>
                                                <FormMessage />
                                            </FormItem>
                                        )} />

                                        {(watchedScope === 'Comunidad Autónoma' || watchedScope === 'Provincia' || watchedScope === 'Municipio') && (
                                            <FormField control={form.control} name="metadataRegion" render={({ field }) => (
                                                <FormItem><FormLabel>Región</FormLabel><FormControl><Input placeholder="Ej: Andalucía" {...field} /></FormControl><FormMessage /></FormItem>
                                            )} />
                                        )}
                                        {(watchedScope === 'Provincia' || watchedScope === 'Municipio') && (
                                            <FormField control={form.control} name="metadataProvince" render={({ field }) => (
                                                <FormItem><FormLabel>Provincia</FormLabel><FormControl><Input placeholder="Ej: Sevilla" {...field} /></FormControl><FormMessage /></FormItem>
                                            )} />
                                        )}
                                        {watchedScope === 'Municipio' && (
                                            <FormField control={form.control} name="metadataMunicipality" render={({ field }) => (
                                                <FormItem><FormLabel>Municipio</FormLabel><FormControl><Input placeholder="Ej: Sevilla" {...field} /></FormControl><FormMessage /></FormItem>
                                            )} />
                                        )}

                                        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                                            <FormField control={form.control} name="metadataUserProfile" render={({ field }) => (
                                                <FormItem>
                                                    <FormLabel>Perfil de Usuario</FormLabel>
                                                    <Select onValueChange={field.onChange} defaultValue={field.value}>
                                                        <FormControl><SelectTrigger><SelectValue placeholder="Selecciona perfil" /></SelectTrigger></FormControl>
                                                        <SelectContent>
                                                            <SelectItem value="Participante">Participante</SelectItem>
                                                            <SelectItem value="Orientador">Orientador</SelectItem>
                                                            <SelectItem value="Participante,Orientador">Ambos</SelectItem>
                                                        </SelectContent>
                                                    </Select>
                                                    <FormMessage />
                                                </FormItem>
                                            )} />
                                            <FormField
                                              control={form.control}
                                              name="metadataUse"
                                              render={() => (
                                                <FormItem>
                                                  <div className="mb-4">
                                                    <FormLabel className="text-base">Metadato de Uso</FormLabel>
                                                    <FormDescription>
                                                      Selecciona uno o más metadatos.
                                                    </FormDescription>
                                                  </div>
                                                  <div className="grid grid-cols-1 gap-2">
                                                    {categories.map((item) => (
                                                      <FormField
                                                        key={item.id}
                                                        control={form.control}
                                                        name="metadataUse"
                                                        render={({ field }) => {
                                                          return (
                                                            <FormItem
                                                              key={item.id}
                                                              className="flex flex-row items-start space-x-3 space-y-0"
                                                            >
                                                              <FormControl>
                                                                <Checkbox
                                                                  checked={field.value?.includes(item.id)}
                                                                  onCheckedChange={(checked) => {
                                                                    return checked
                                                                      ? field.onChange([...(field.value || []), item.id])
                                                                      : field.onChange(
                                                                          field.value?.filter(
                                                                            (value) => value !== item.id
                                                                          )
                                                                        )
                                                                  }}
                                                                />
                                                              </FormControl>
                                                              <FormLabel className="font-normal">
                                                                {item.id}
                                                              </FormLabel>
                                                            </FormItem>
                                                          )
                                                        }}
                                                      />
                                                    ))}
                                                  </div>
                                                  <FormMessage />
                                                </FormItem>
                                              )}
                                            />
                                        </div>
                                         <FormField control={form.control} name="redirect" render={({ field }) => (
                                            <FormItem className="flex flex-row items-center justify-between rounded-lg border p-3 shadow-sm">
                                                <div className="space-y-0.5">
                                                    <FormLabel>Redirección</FormLabel>
                                                    <FormDescription>
                                                        ¿El sitio web tiene una redirección?
                                                    </FormDescription>
                                                </div>
                                                <FormControl><Switch checked={field.value} onCheckedChange={field.onChange} /></FormControl>
                                            </FormItem>
                                        )} />
                                        <div className="space-y-2">
                                            <FormLabel>Lista Negra (Blacklist)</FormLabel>
                                            {blackListFields.map((field, index) => (
                                                <FormField
                                                    control={form.control}
                                                    key={field.id}
                                                    name={`blackList.${index}.value`}
                                                    render={({ field }) => (
                                                        <FormItem>
                                                            <div className="flex items-center gap-2">
                                                                <FormControl>
                                                                    <Input {...field} placeholder="https://ejemplo.com/no-incluir"/>
                                                                </FormControl>
                                                                <Button type="button" variant="ghost" size="icon" onClick={() => removeBlackList(index)}>
                                                                    <Trash2 className="h-4 w-4 text-destructive"/>
                                                                </Button>
                                                            </div>
                                                            <FormMessage/>
                                                        </FormItem>
                                                    )}
                                                />
                                            ))}
                                            <Button
                                                type="button"
                                                variant="default"
                                                size="icon"
                                                className="mt-2"
                                                onClick={() => appendBlackList({ value: "" })}
                                            >
                                                <PlusCircle className="h-4 w-4" />
                                                <span className="sr-only">Añadir Enlace</span>
                                            </Button>
                                        </div>
                                         <div className="space-y-2">
                                            <FormLabel>Lista de Inclusión (Include List)</FormLabel>
                                            {includeListFields.map((field, index) => (
                                                <FormField
                                                    control={form.control}
                                                    key={field.id}
                                                    name={`includeList.${index}.value`}
                                                    render={({ field }) => (
                                                        <FormItem>
                                                             <div className="flex items-center gap-2">
                                                                <FormControl>
                                                                    <Input {...field} placeholder="https://ejemplo.com/incluir"/>
                                                                </FormControl>
                                                                 <Button type="button" variant="ghost" size="icon" onClick={() => removeIncludeList(index)}>
                                                                    <Trash2 className="h-4 w-4 text-destructive"/>
                                                                </Button>
                                                            </div>
                                                            <FormMessage/>
                                                        </FormItem>
                                                    )}
                                                />
                                            ))}
                                            <Button
                                                type="button"
                                                variant="default"
                                                size="icon"
                                                className="mt-2"
                                                onClick={() => appendIncludeList({ value: "" })}
                                            >
                                                <PlusCircle className="h-4 w-4" />
                                                <span className="sr-only">Añadir Enlace</span>
                                            </Button>
                                        </div>
                                        <DialogFooter className="sticky bottom-0 bg-background pt-4 -mx-1 -mb-4 px-1 pb-1">
                                            <DialogClose asChild>
                                                <Button type="button" variant="secondary">Cancelar</Button>
                                            </DialogClose>
                                            <Button type="submit">Crear</Button>
                                        </DialogFooter>
                                    </form>
                                </Form>
                            </div>
                        </DialogContent>
                    </Dialog>
                </div>
            </div>
          </CardHeader>
          <CardContent>
             <div className="rounded-md border">
              <Table>
                <TableHeader>
                  {table.getHeaderGroups().map((headerGroup) => (
                    <TableRow key={headerGroup.id}>
                      {headerGroup.headers.map((header) => (
                        <TableHead key={header.id} className={header.column.getCanSort() ? 'cursor-pointer select-none' : ''}>
                          {header.isPlaceholder ? null : flexRender(header.column.columnDef.header, header.getContext())}
                        </TableHead>
                      ))}
                    </TableRow>
                  ))}
                </TableHeader>
                <TableBody>
                  {loading ? (
                    Array.from({ length: 10 }).map((_, index) => (
                      <TableRow key={index}>
                        {columns.map((column, colIndex) => (
                            <TableCell key={colIndex}><Skeleton className="h-5 w-full" /></TableCell>
                        ))}
                      </TableRow>
                    ))
                  ) : table.getRowModel().rows?.length ? (
                    table.getRowModel().rows.map((row) => (
                      <TableRow key={row.id} data-state={row.getIsSelected() && 'selected'}>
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
                    {secondaryInfoData.length} fila(s) mostradas.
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
                  <Button variant="outline" className="hidden h-8 w-8 p-0 lg:flex" onClick={() => table.setPageIndex(0)} disabled={!table.getCanPreviousPage()}>
                    <span className="sr-only">Ir a la primera página</span>
                    <ChevronsLeft className="h-4 w-4" />
                  </Button>
                  <Button variant="outline" className="h-8 w-8 p-0" onClick={() => table.previousPage()} disabled={!table.getCanPreviousPage()}>
                    <span className="sr-only">Ir a la página anterior</span>
                    <ChevronLeft className="h-4 w-4" />
                  </Button>
                  <Button variant="outline" className="h-8 w-8 p-0" onClick={() => table.nextPage()} disabled={!table.getCanNextPage()}>
                    <span className="sr-only">Ir a la página siguiente</span>
                    <ChevronRight className="h-4 w-4" />
                  </Button>
                  <Button variant="outline" className="hidden h-8 w-8 p-0 lg:flex" onClick={() => table.setPageIndex(table.getPageCount() - 1)} disabled={!table.getCanNextPage()}>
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

    