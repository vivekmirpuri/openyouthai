
'use client';

import { useEffect, useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import { doc, getDoc, collection, getDocs } from 'firebase/firestore';
import { db, storage } from '@/lib/firebase';
import { ref, getDownloadURL } from 'firebase/storage';
import { User, VocacionalCard, VocacionalCategory } from '@/lib/types';
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { Badge } from '@/components/ui/badge';
import { Separator } from '@/components/ui/separator';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
import { Button } from '@/components/ui/button';
import { ArrowLeft } from 'lucide-react';
import { BooleanField, DataField } from '@/components/user-detail-fields';
import { Skeleton } from '@/components/ui/skeleton';

export default function UserDetailPage() {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);
  const [educationalLevel, setEducationalLevel] = useState('');
  const [interests, setInterests] = useState<string[]>([]);
  const [identifications, setIdentifications] = useState<string[]>([]);
  const [qrImageUrl, setQrImageUrl] = useState<string | null>(null);
  const params = useParams();
  const router = useRouter();
  const { id } = params;

  useEffect(() => {
    const fetchUser = async () => {
      if (id) {
        setLoading(true);
        try {
          const userDocRef = doc(db, 'users', id as string);
          const userDoc = await getDoc(userDocRef);

          if (userDoc.exists()) {
            const userData = { id: userDoc.id, ...userDoc.data() } as User;
            setUser(userData);

            if (userData.qrCodePath) {
              const qrRef = ref(storage, userData.qrCodePath);
              const url = await getDownloadURL(qrRef);
              setQrImageUrl(url);
            }
            
            if (userData.educationalLevel) {
              const eduDoc = await getDoc(doc(db, 'educationLevel', userData.educationalLevel));
              if (eduDoc.exists()) {
                setEducationalLevel(eduDoc.data().name);
              }
            }

            if (userData.interests && userData.interests.length > 0) {
              const interestsSnapshot = await getDocs(collection(db, 'interests'));
              const interestsMap = new Map(interestsSnapshot.docs.map(doc => [doc.id, doc.data().name]));
              setInterests(userData.interests.map(interestId => interestsMap.get(interestId) || ''));
            }

            if (userData.identifications && userData.identifications.length > 0) {
              const idsSnapshot = await getDocs(collection(db, 'identifications'));
              const idsMap = new Map(idsSnapshot.docs.map(doc => [doc.id, doc.data().name]));
              setIdentifications(userData.identifications.map(id => idsMap.get(id) || ''));
            }

          } else {
            console.log('No such user!');
          }
        } catch (error) {
          console.error('Error fetching user: ', error);
        } finally {
          setLoading(false);
        }
      }
    };
    fetchUser();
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

  const formatDateOnly = (date: any) => {
    if (!date) return 'N/A';
    if (date.toDate) {
      return new Intl.DateTimeFormat('es-ES', {
        dateStyle: 'long',
      }).format(date.toDate());
    }
    if (date instanceof Date) {
      return new Intl.DateTimeFormat('es-ES', { dateStyle: 'long' }).format(date);
    }
    return 'N/A';
  };
  
  const getInitials = (name?: string, surnames?: string) => {
    let initials = 'U';
    if (name) {
      const nameParts = name.split(' ');
      if (surnames && surnames.length > 0) {
        const surnameParts = surnames.split(' ');
        initials = `${nameParts[0]?.[0] || ''}${surnameParts[0]?.[0] || ''}`;
      } else if (nameParts.length > 1 && nameParts[1]) {
        initials = `${nameParts[0][0]}${nameParts[1][0]}`;
      } else {
        initials = name.substring(0, 2);
      }
    }
    return initials.toUpperCase();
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

  if (!user) {
    return <div>Usuario no encontrado.</div>;
  }
  
  const selectedVocacionalCards = user.vocacionalCards?.filter(card => card.selected) || [];

  return (
    <div className="flex flex-col">
       <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1 flex items-center gap-4">
            <Button variant="outline" size="icon" className="h-8 w-8" onClick={() => router.back()}>
                <ArrowLeft className="h-4 w-4" />
                <span className="sr-only">Volver</span>
            </Button>
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Detalle del usuario</h1>
        </div>
        <UserNav />
      </header>
      <main className="flex-1 p-4 md:p-6 space-y-6">
        <Card>
            <CardHeader className="flex flex-row items-center gap-4">
                 <Avatar className="h-20 w-20">
                    <AvatarImage src={user.avatar} data-ai-hint="user avatar"/>
                    <AvatarFallback className="text-3xl">{getInitials(user.name, user.surnames)}</AvatarFallback>
                </Avatar>
                <div className='space-y-1'>
                    <CardTitle className="text-3xl">{user.name} {user.surnames}</CardTitle>
                    <CardDescription>
                      {user.email}
                      <p className="text-sm text-muted-foreground mt-1">ID: {user.id}</p>
                    </CardDescription>
                </div>
            </CardHeader>
            <CardContent>
                <Separator className="my-4"/>
                <dl className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-x-6 gap-y-4">
                    <DataField label="ID Hash" value={user.idHash || 'N/A'} />
                    <DataField label="Rol" value={<Badge variant="default">{user.role}</Badge>} />
                    <DataField label="Tipo de Autenticación" value={user.authenticationType || 'N/A'} />
                    <DataField label="Fecha de Nacimiento" value={formatDateOnly(user.birthdate)} />
                    <DataField label="Fecha de Creación" value={formatDate(user.createDate)} />
                    <DataField label="Ubicación" value={user.place || 'N/A'} />
                    <DataField label="Discapacidad" value={user.disability || 'N/A'} />
                    <DataField label="Nivel Educativo" value={educationalLevel || 'N/A'} />
                    <DataField label="Última Formación" value={user.lastEducation || 'N/A'} />
                    <DataField label="Disponibilidad para mudarse" value={user.moveOutside || 'N/A'} />
                    <BooleanField label="Comprobación de discapacidad" value={user.checkDisability} />
                    <BooleanField label="Comprobación de ubicación" value={user.checkPlace} />
                    <DataField label="Comunidades para mudarse" value={user.communitiesToMove?.join(', ') || 'N/A'} />
                </dl>
                
                {interests.length > 0 && (
                  <>
                    <Separator className="my-6" />
                    <div className="space-y-4">
                        <h3 className="font-semibold text-lg">Intereses</h3>
                        <div className="flex flex-wrap gap-2">
                            {interests.map((interest, index) => (
                                <Badge key={index} variant="default">{interest}</Badge>
                            ))}
                        </div>
                    </div>
                  </>
                )}

                {identifications.length > 0 && (
                  <>
                    <Separator className="my-6" />
                    <div className="space-y-4">
                        <h3 className="font-semibold text-lg">Identificaciones</h3>
                        <div className="flex flex-wrap gap-2">
                            {identifications.map((identification, index) => (
                                <Badge key={index} variant="default">{identification}</Badge>
                            ))}
                        </div>
                    </div>
                  </>
                )}

                {qrImageUrl && (
                    <>
                        <Separator className="my-6" />
                        <div className="space-y-2">
                            <h3 className="font-semibold text-lg">Código QR</h3>
                             <img src={qrImageUrl} alt="Código QR del usuario" className="w-32 h-32 border rounded-md" data-ai-hint="qr code"/>
                        </div>
                    </>
                )}
            </CardContent>
        </Card>
        
        {selectedVocacionalCards.length > 0 && (
            <Card>
                <CardHeader>
                    <CardTitle>Tarjetas Vocacionales Seleccionadas</CardTitle>
                    <CardDescription>Tarjetas que el usuario ha marcado como de interés.</CardDescription>
                </CardHeader>
                <CardContent className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 xl:grid-cols-5 gap-4">
                    {selectedVocacionalCards.map((card: VocacionalCard) => (
                        <Card key={card.id} className="p-2 flex flex-col items-center justify-center text-center">
                            <span className="text-4xl mb-4">{card.Emoji}</span>
                            <p className="text-sm font-medium">{card.tagName}</p>
                        </Card>
                    ))}
                </CardContent>
            </Card>
        )}

        {user.vocacionalCategories && user.vocacionalCategories.length > 0 && (
            <Card>
                <CardHeader>
                    <CardTitle>Categorías Vocacionales</CardTitle>
                     <CardDescription>Resumen de las categorías de interés del usuario.</CardDescription>
                </CardHeader>
                 <CardContent className="grid grid-cols-1 md:grid-cols-2 gap-4">
                    {user.vocacionalCategories.map((category: VocacionalCategory) => (
                        <Card key={category.category} className="p-4">
                            <div className="flex justify-between items-start">
                                <h4 className="font-semibold">{category.category}</h4>
                                <Badge style={{ backgroundColor: category.color }} className="text-white">{category.percentage.toFixed(2)}%</Badge>
                            </div>
                            <p className="text-sm text-muted-foreground mt-2">{category.text1}</p>
                            <p className="text-sm text-muted-foreground mt-1">{category.text2}</p>
                        </Card>
                    ))}
                </CardContent>
            </Card>
        )}
      </main>
    </div>
  );
}
