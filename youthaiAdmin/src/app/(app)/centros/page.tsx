'use client';

import { useCallback, useEffect, useState } from 'react';
import {
  arrayRemove,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getCountFromServer,
  getDoc,
  onSnapshot,
  query,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';
import { Trash2 } from 'lucide-react';
import { db } from '@/lib/firebase';
import { useAuthDialog } from '@/components/auth-check';
import { useToast } from '@/hooks/use-toast';
import UserNav from '@/components/user-nav';
import { SidebarTrigger } from '@/components/ui/sidebar';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Switch } from '@/components/ui/switch';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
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
import { COMUNIDADES, PROYECTOS, slug } from '@/lib/territorio';
import type { Centro, Municipio, User } from '@/lib/types';

const EMPLEO_JOVEN = 'impulsa_empleo_joven';

const ordenados = <T extends { nombre: string }>(lista: T[]) =>
  lista.sort((a, b) => a.nombre.localeCompare(b.nombre, 'es'));

const sinTildes = (texto: string) => texto.normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const nombreCompleto = (u: User) => [u.name, u.surnames].filter(Boolean).join(' ');

/** Personas con este centro o municipio en su perfil (el alta los guarda ahí). */
const contarVinculados = async (campo: 'centroIds' | 'municipioId', id: string) =>
  (
    await getCountFromServer(
      query(
        collection(db, 'users'),
        campo === 'centroIds' ? where(campo, 'array-contains', id) : where(campo, '==', id)
      )
    )
  ).data().count;

/**
 * Papelera con confirmación; [bloqueado] explica por qué no se puede borrar.
 * Al abrirla cuenta quién lo tiene: borrarlo les dejaría un id sin centro o
 * municipio (y al equipo de orientación, sin nombre).
 */
function Borrar({
  nombre,
  bloqueado,
  contar,
  onBorrar,
}: {
  nombre: string;
  bloqueado?: string;
  contar: () => Promise<number>;
  onBorrar: () => void;
}) {
  // null: contando o sin poder contar (entonces no se deja borrar).
  const [vinculados, setVinculados] = useState<number | null>(null);
  const abrir = (abierto: boolean) => {
    if (!abierto) return;
    setVinculados(null);
    contar().then(setVinculados, () => setVinculados(null));
  };
  return (
    <AlertDialog onOpenChange={abrir}>
      <AlertDialogTrigger asChild>
        <Button variant="ghost" size="icon" disabled={!!bloqueado} title={bloqueado ?? `Eliminar ${nombre}`} aria-label={`Eliminar ${nombre}`}>
          <Trash2 className="h-4 w-4" />
        </Button>
      </AlertDialogTrigger>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>¿Eliminar {nombre}?</AlertDialogTitle>
          <AlertDialogDescription>
            {vinculados === null
              ? 'Comprobando si alguien lo tiene en su perfil…'
              : vinculados > 0
                ? `${vinculados} ${vinculados === 1 ? 'persona lo tiene' : 'personas lo tienen'} en su perfil: no se puede eliminar.`
                : 'Nadie lo tiene en su perfil. Deja de aparecer en el alta.'}
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Cancelar</AlertDialogCancel>
          <AlertDialogAction disabled={vinculados !== 0} onClick={onBorrar}>
            Eliminar
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}

/**
 * Datos del alta de la app (Figma LOGIN v2): los municipios (territorio de
 * Impulsa Empleo Joven y lugar de los centros) y los centros de Impulsa
 * Centros, cada uno en su municipio. El alta ofrece todas las comunidades.
 */
export default function CentrosPage() {
  const { showAuthDialog } = useAuthDialog();
  const { toast } = useToast();
  const [comunidad, setComunidad] = useState<string>(COMUNIDADES[0]);
  const [municipios, setMunicipios] = useState<Municipio[]>([]);
  const [centros, setCentros] = useState<Centro[]>([]);
  const [nuevoMunicipio, setNuevoMunicipio] = useState({ nombre: '', provincia: '', empleoJoven: false });
  const [nuevoCentro, setNuevoCentro] = useState({ nombre: '', municipioId: '' });
  const [orientadores, setOrientadores] = useState<User[]>([]);
  const [filtro, setFiltro] = useState({ busqueda: '', proyecto: 'todos', ambito: 'todos' });

  const fallo = useCallback(
    (error: any) => {
      if (error?.code === 'permission-denied') return showAuthDialog();
      toast({ variant: 'destructive', title: 'No se pudo completar', description: error?.message });
    },
    [showAuthDialog, toast]
  );
  const avisar = (description: string, title = 'Faltan datos') =>
    toast({ variant: 'destructive', title, description });

  useEffect(() => {
    const deLaComunidad = (coleccion: string) => query(collection(db, coleccion), where('ccaa', '==', comunidad));
    const parar = [
      onSnapshot(
        deLaComunidad('municipios'),
        (s) => setMunicipios(ordenados(s.docs.map((d) => ({ id: d.id, ...d.data() }) as Municipio))),
        fallo
      ),
      onSnapshot(
        deLaComunidad('centros'),
        (s) => setCentros(ordenados(s.docs.map((d) => ({ id: d.id, ...d.data() }) as Centro))),
        fallo
      ),
    ];
    return () => parar.forEach((p) => p());
  }, [comunidad, fallo]);

  // Orientadores/as de todas las comunidades; abajo se cruzan con los centros y
  // municipios de la elegida.
  // shortcut: los lee todos de una vez (decenas); con cientos, filtrar en Firestore por proyecto y ámbito.
  useEffect(
    () =>
      onSnapshot(
        query(collection(db, 'users'), where('role', '==', 'Orientador')),
        (s) => setOrientadores(s.docs.map((d) => ({ id: d.id, ...d.data() }) as User).filter((u) => !u.removed)),
        fallo
      ),
    [fallo]
  );

  // Lo que cada orientador/a tiene en esta comunidad: sus centros (Impulsa
  // Centros) o su municipio (Impulsa Empleo Joven), como lo eligió al darse de alta.
  const asignados = orientadores
    .map((o): { o: User; ambitos: { id: string; nombre: string }[] } => ({
      o,
      ambitos:
        o.proyecto === 'impulsa_centros'
          ? centros.filter((c) => o.centroIds?.includes(c.id))
          : municipios.filter((m) => o.proyecto === 'impulsa_empleo_joven' && m.id === o.municipioId),
    }))
    .filter(({ ambitos }) => ambitos.length > 0)
    .sort((a, b) => nombreCompleto(a.o).localeCompare(nombreCompleto(b.o), 'es'));
  const ambitosConAlguien = ordenados([
    ...new Map(asignados.flatMap(({ ambitos }) => ambitos).map((a) => [a.id, a] as const)).values(),
  ]);
  const visibles = asignados.filter(
    ({ o, ambitos }) =>
      (filtro.proyecto === 'todos' || o.proyecto === filtro.proyecto) &&
      (filtro.ambito === 'todos' || ambitos.some((a) => a.id === filtro.ambito)) &&
      sinTildes(`${nombreCompleto(o)} ${o.email}`).includes(sinTildes(filtro.busqueda.trim()))
  );

  const crearMunicipio = async () => {
    const nombre = nuevoMunicipio.nombre.trim();
    const provincia = nuevoMunicipio.provincia.trim();
    if (!nombre || !provincia) return avisar('Escribe el nombre del municipio y su provincia.');
    const ref = doc(db, 'municipios', slug(`${nombre} ${provincia}`));
    try {
      if ((await getDoc(ref)).exists()) return avisar(`${nombre} (${provincia}) ya está dado de alta.`, 'Ya existe');
      await setDoc(ref, {
        nombre,
        provincia,
        ccaa: comunidad,
        proyectos: nuevoMunicipio.empleoJoven ? [EMPLEO_JOVEN] : [],
      });
      setNuevoMunicipio({ nombre: '', provincia: '', empleoJoven: false });
    } catch (error) {
      fallo(error);
    }
  };

  const crearCentro = async () => {
    const nombre = nuevoCentro.nombre.trim();
    const municipio = municipios.find((m) => m.id === nuevoCentro.municipioId);
    if (!nombre || !municipio) return avisar('Escribe el nombre del centro y elige su municipio.');
    const ref = doc(db, 'centros', slug(`${nombre} ${municipio.nombre}`));
    try {
      if ((await getDoc(ref)).exists()) return avisar(`${nombre} ya está en ${municipio.nombre}.`, 'Ya existe');
      // Municipio, provincia y comunidad van copiados: el alta filtra y muestra
      // los centros sin leer sus municipios.
      await setDoc(ref, {
        nombre,
        municipioId: municipio.id,
        municipio: municipio.nombre,
        provincia: municipio.provincia,
        ccaa: comunidad,
      });
      setNuevoCentro({ nombre: '', municipioId: '' });
    } catch (error) {
      fallo(error);
    }
  };

  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Centros y municipios</h1>
        </div>
        <UserNav />
      </header>
      <main className="grid flex-1 content-start items-start gap-4 p-4 md:gap-8 md:p-6 xl:grid-cols-2">
        <div className="flex items-center gap-3 xl:col-span-2">
          <span className="text-sm font-medium">Comunidad autónoma</span>
          <Select
            value={comunidad}
            onValueChange={(c) => {
              setComunidad(c);
              setFiltro((f) => ({ ...f, ambito: 'todos' }));
            }}
          >
            <SelectTrigger className="w-64" aria-label="Comunidad autónoma">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {COMUNIDADES.map((c) => (
                <SelectItem key={c} value={c}>
                  {c}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>

        <Card>
          <CardHeader>
            <CardTitle>Municipios</CardTitle>
            <CardDescription>
              Los de Impulsa Empleo Joven se pueden elegir en el alta; los demás solo agrupan centros.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="flex flex-wrap items-center gap-2">
              <Input
                className="w-56"
                placeholder="Municipio"
                aria-label="Nombre del municipio"
                value={nuevoMunicipio.nombre}
                onChange={(e) => setNuevoMunicipio({ ...nuevoMunicipio, nombre: e.target.value })}
              />
              <Input
                className="w-48"
                placeholder="Provincia"
                aria-label="Provincia del municipio"
                value={nuevoMunicipio.provincia}
                onChange={(e) => setNuevoMunicipio({ ...nuevoMunicipio, provincia: e.target.value })}
              />
              <label className="flex items-center gap-2 text-sm">
                <Switch
                  checked={nuevoMunicipio.empleoJoven}
                  onCheckedChange={(empleoJoven) => setNuevoMunicipio({ ...nuevoMunicipio, empleoJoven })}
                />
                Impulsa Empleo Joven
              </label>
              <Button onClick={crearMunicipio}>Añadir municipio</Button>
            </div>
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Municipio</TableHead>
                  <TableHead>Provincia</TableHead>
                  <TableHead>Impulsa Empleo Joven</TableHead>
                  <TableHead>Centros</TableHead>
                  <TableHead />
                </TableRow>
              </TableHeader>
              <TableBody>
                {municipios.map((m) => {
                  const suyos = centros.filter((c) => c.municipioId === m.id).length;
                  return (
                    <TableRow key={m.id}>
                      <TableCell>{m.nombre}</TableCell>
                      <TableCell>{m.provincia}</TableCell>
                      <TableCell>
                        <Switch
                          aria-label={`Impulsa Empleo Joven en ${m.nombre}`}
                          checked={m.proyectos?.includes(EMPLEO_JOVEN) ?? false}
                          onCheckedChange={(activo) =>
                            updateDoc(doc(db, 'municipios', m.id), {
                              proyectos: activo ? arrayUnion(EMPLEO_JOVEN) : arrayRemove(EMPLEO_JOVEN),
                            }).catch(fallo)
                          }
                        />
                      </TableCell>
                      <TableCell>{suyos}</TableCell>
                      <TableCell className="text-right">
                        <Borrar
                          nombre={m.nombre}
                          bloqueado={suyos > 0 ? 'Tiene centros: elimínalos antes.' : undefined}
                          contar={() => contarVinculados('municipioId', m.id)}
                          onBorrar={() => deleteDoc(doc(db, 'municipios', m.id)).catch(fallo)}
                        />
                      </TableCell>
                    </TableRow>
                  );
                })}
                {municipios.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={5} className="text-muted-foreground">
                      No hay municipios en {comunidad}.
                    </TableCell>
                  </TableRow>
                )}
              </TableBody>
            </Table>
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Centros de Impulsa Centros</CardTitle>
            <CardDescription>Cada centro va en uno de los municipios de arriba.</CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="flex flex-wrap items-center gap-2">
              <Input
                className="w-72"
                placeholder="Centro"
                aria-label="Nombre del centro"
                value={nuevoCentro.nombre}
                onChange={(e) => setNuevoCentro({ ...nuevoCentro, nombre: e.target.value })}
              />
              <Select
                value={nuevoCentro.municipioId}
                onValueChange={(municipioId) => setNuevoCentro({ ...nuevoCentro, municipioId })}
              >
                <SelectTrigger className="w-56" aria-label="Municipio del centro">
                  <SelectValue placeholder="Municipio" />
                </SelectTrigger>
                <SelectContent>
                  {municipios.map((m) => (
                    <SelectItem key={m.id} value={m.id}>
                      {m.nombre} ({m.provincia})
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
              <Button onClick={crearCentro} disabled={municipios.length === 0}>
                Añadir centro
              </Button>
            </div>
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Centro</TableHead>
                  <TableHead>Municipio</TableHead>
                  <TableHead>Provincia</TableHead>
                  <TableHead />
                </TableRow>
              </TableHeader>
              <TableBody>
                {centros.map((c) => (
                  <TableRow key={c.id}>
                    <TableCell>{c.nombre}</TableCell>
                    <TableCell>{c.municipio}</TableCell>
                    <TableCell>{c.provincia}</TableCell>
                    <TableCell className="text-right">
                      <Borrar
                        nombre={c.nombre}
                        contar={() => contarVinculados('centroIds', c.id)}
                        onBorrar={() => deleteDoc(doc(db, 'centros', c.id)).catch(fallo)}
                      />
                    </TableCell>
                  </TableRow>
                ))}
                {centros.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={4} className="text-muted-foreground">
                      No hay centros en {comunidad}.
                    </TableCell>
                  </TableRow>
                )}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
        <Card className="xl:col-start-2 xl:row-span-2 xl:row-start-2">
          <CardHeader>
            <CardTitle>Orientadores/as asignados/as</CardTitle>
            <CardDescription>
              Quien tiene en su perfil un centro o un municipio de {comunidad}. Lo elige al darse de alta.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="flex flex-wrap items-center gap-2">
              <Input
                className="w-56"
                placeholder="Buscar por nombre o correo"
                aria-label="Buscar orientador/a por nombre o correo"
                value={filtro.busqueda}
                onChange={(e) => setFiltro({ ...filtro, busqueda: e.target.value })}
              />
              <Select value={filtro.proyecto} onValueChange={(proyecto) => setFiltro({ ...filtro, proyecto })}>
                <SelectTrigger className="w-48" aria-label="Proyecto">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todos">Todos los proyectos</SelectItem>
                  {PROYECTOS.map((p) => (
                    <SelectItem key={p.id} value={p.id}>
                      {p.nombre}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
              <Select value={filtro.ambito} onValueChange={(ambito) => setFiltro({ ...filtro, ambito })}>
                <SelectTrigger className="w-60" aria-label="Centro o municipio">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="todos">Todos los centros y municipios</SelectItem>
                  {ambitosConAlguien.map((a) => (
                    <SelectItem key={a.id} value={a.id}>
                      {a.nombre}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Orientador/a</TableHead>
                  <TableHead>Proyecto</TableHead>
                  <TableHead>Centros / municipio</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {visibles.map(({ o, ambitos }) => (
                  <TableRow key={o.id}>
                    <TableCell>
                      <div className="font-medium">{nombreCompleto(o) || '—'}</div>
                      <div className="text-xs text-muted-foreground">{o.email}</div>
                    </TableCell>
                    <TableCell>{PROYECTOS.find((p) => p.id === o.proyecto)?.nombre}</TableCell>
                    <TableCell>{ambitos.map((a) => a.nombre).join(', ')}</TableCell>
                  </TableRow>
                ))}
                {visibles.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={3} className="text-muted-foreground">
                      {asignados.length === 0
                        ? `No hay orientadores/as asignados/as en ${comunidad}.`
                        : 'Nadie coincide con los filtros.'}
                    </TableCell>
                  </TableRow>
                )}
              </TableBody>
            </Table>
          </CardContent>
        </Card>
      </main>
    </div>
  );
}
