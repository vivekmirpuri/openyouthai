
'use client';

import { useEffect, useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import { doc, getDoc } from 'firebase/firestore';
import { db } from '@/lib/firebase';
import { SecondaryInfo } from '@/lib/types';
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';
import { Separator } from '@/components/ui/separator';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
import { Button } from '@/components/ui/button';
import { ArrowLeft, ExternalLink } from 'lucide-react';
import { BooleanField, DataField } from '@/components/user-detail-fields';
import { Skeleton } from '@/components/ui/skeleton';
import { Badge } from '@/components/ui/badge';

export default function ClientDetailPage() {
  const [client, setClient] = useState<SecondaryInfo | null>(null);
  const [loading, setLoading] = useState(true);
  const params = useParams();
  const router = useRouter();
  const { id } = params;

  useEffect(() => {
    const fetchClient = async () => {
      if (id) {
        setLoading(true);
        try {
          const clientDocRef = doc(db, 'clients', id as string);
          const clientDoc = await getDoc(clientDocRef);

          if (clientDoc.exists()) {
            const clientData = { id: clientDoc.id, ...clientDoc.data() } as SecondaryInfo;
            setClient(clientData);
          } else {
            console.log('No such client!');
          }
        } catch (error) {
          console.error('Error fetching client: ', error);
        } finally {
          setLoading(false);
        }
      }
    };
    fetchClient();
  }, [id]);

  const formatDate = (date: any) => {
    if (!date) return 'N/A';
    if (date.toDate) {
      return new Intl.DateTimeFormat('es-ES', {
        dateStyle: 'long',
        timeStyle: 'short',
      }).format(date.toDate());
    }
     if (date instanceof Date) {
        return new Intl.DateTimeFormat('es-ES', { dateStyle: 'long', timeStyle: 'short' }).format(date);
    }
    return 'N/A';
  };

  if (loading) {
    return (
        <div className="flex flex-col">
            <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
                <Skeleton className="h-8 w-8" />
                <Skeleton className="h-6 w-48" />
            </header>
            <main className="flex-1 p-4 md:p-6 space-y-6">
                <Card>
                    <CardHeader>
                        <Skeleton className="h-8 w-1/2" />
                        <Skeleton className="h-4 w-1/3" />
                    </CardHeader>
                    <CardContent>
                        <Skeleton className="h-40 w-full" />
                    </CardContent>
                </Card>
            </main>
        </div>
    )
  }

  if (!client) {
    return <div>Cliente no encontrado.</div>;
  }

  return (
    <div className="flex flex-col">
       <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1 flex items-center gap-4">
            <Button variant="outline" size="icon" className="h-8 w-8" onClick={() => router.back()}>
                <ArrowLeft className="h-4 w-4" />
                <span className="sr-only">Volver</span>
            </Button>
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Detalle de Información Secundaria</h1>
        </div>
        <UserNav />
      </header>
      <main className="flex-1 p-4 md:p-6 space-y-6">
        <Card>
            <CardHeader>
                <CardTitle className="text-3xl">{client.name}</CardTitle>
                <CardDescription>
                    <a href={client.web} target="_blank" rel="noopener noreferrer" className="flex items-center gap-1 text-blue-600 hover:underline">
                        {client.web} <ExternalLink className="h-4 w-4" />
                    </a>
                    <p className="text-sm text-muted-foreground mt-1">ID: {client.id}</p>
                </CardDescription>
            </CardHeader>
            <CardContent>
                <Separator className="my-4"/>
                <div className="space-y-4">
                    <p className="text-foreground">{client.description || 'N/A'}</p>
                </div>
                <Separator className="my-4"/>
                <dl className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-x-6 gap-y-4">
                    <DataField label="Frecuencia" value={client.frequency || 'N/A'} />
                    <DataField label="Idioma" value={client.language || 'N/A'} />
                    <DataField label="Ámbito Geográfico" value={<Badge variant="outline">{client.metadataGeographicScope}</Badge>} />
                    <DataField label="Región" value={client.metadataRegion || 'N/A'} />
                    <DataField label="Provincia" value={client.metadataProvince || 'N/A'} />
                    <DataField label="Municipio" value={client.metadataMunicipality || 'N/A'} />
                    <DataField label="Perfil de Usuario" value={client.metadataUserProfile?.replace(/,/g, ', ') || 'N/A'} />
                    <DataField label="Metadato de Uso" value={client.metadataUse?.replace(/,/g, ', ') || 'N/A'} />
                    <DataField label="Metadato General" value={client.generalTags?.replace(/,/g, ', ') || 'N/A'} />
                    <DataField label="Metadato Especifico" value={client.specificTags?.replace(/,/g, ', ') || 'N/A'} />
                    <BooleanField label="Redirección" value={client.redirect} />
                    <DataField label="Fecha de Creación" value={formatDate(client.createdate)} />
                    <DataField label="Último Scraping" value={formatDate(client.lastScraping)} />
                </dl>
                
                <Separator className="my-6" />
                <div className="space-y-4">
                    <h3 className="font-semibold text-lg">Lista Negra (Blacklist)</h3>
                    <div className="flex flex-wrap gap-2">
                        {client.blackList && client.blackList.length > 0 ? (
                            client.blackList.map((item, index) => (
                                <Badge key={index} variant="destructive">{item}</Badge>
                            ))
                        ) : (
                            <p className="text-sm text-muted-foreground">No hay elementos en la lista negra.</p>
                        )}
                    </div>
                </div>
              
                <Separator className="my-6" />
                <div className="space-y-4">
                    <h3 className="font-semibold text-lg">Lista de Inclusión (Include List)</h3>
                    <div className="flex flex-wrap gap-2">
                        {client.includeList && client.includeList.length > 0 ? (
                            client.includeList.map((item, index) => (
                                <Badge key={index} variant="default">{item}</Badge>
                            ))
                         ) : (
                            <p className="text-sm text-muted-foreground">No hay elementos en la lista de inclusión.</p>
                        )}
                    </div>
                </div>
            </CardContent>
        </Card>
      </main>
    </div>
  );
}
