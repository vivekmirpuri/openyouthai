'use client';

import { useState, useEffect, useRef } from 'react';
import { useAuthState } from 'react-firebase-hooks/auth';
import { auth, db, storage } from '@/lib/firebase';
import { doc, getDoc, updateDoc } from 'firebase/firestore';
import { ref, uploadBytes, getDownloadURL } from 'firebase/storage';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card';
import { useToast } from '@/hooks/use-toast';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
import { Camera } from 'lucide-react';

type UserProfile = {
  name: string;
  surnames?: string;
  email: string;
  avatar: string;
};

export default function ProfilePage() {
  const [user, loading] = useAuthState(auth);
  const { toast } = useToast();
  const [profile, setProfile] = useState<UserProfile | null>(null);
  const [name, setName] = useState('');
  const [surnames, setSurnames] = useState('');
  const [avatarFile, setAvatarFile] = useState<File | null>(null);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const fetchUserProfile = async () => {
      if (user) {
        const userDocRef = doc(db, 'users', user.uid);
        const userDoc = await getDoc(userDocRef);
        if (userDoc.exists()) {
          const userData = userDoc.data() as UserProfile;
          setProfile(userData);
          setName(userData.name || '');
          setSurnames(userData.surnames || '');
        }
      }
    };
    fetchUserProfile();
  }, [user]);

  const handleAvatarChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    if (e.target.files && e.target.files[0]) {
      const file = e.target.files[0];
      setAvatarFile(file);
      const reader = new FileReader();
      reader.onload = (event) => {
        if (profile && event.target?.result) {
            setProfile({ ...profile, avatar: event.target.result as string });
        }
      };
      reader.readAsDataURL(file);
    }
  };

  const handleSaveChanges = async () => {
    if (!user) return;
    setIsUploading(true);

    let avatarUrl = profile?.avatar;

    if (avatarFile) {
      const storageRef = ref(storage, `users/${user.uid}/${avatarFile.name}`);
      try {
        await uploadBytes(storageRef, avatarFile);
        avatarUrl = await getDownloadURL(storageRef);
      } catch (error) {
        console.error("Error uploading image: ", error);
        toast({
          variant: "destructive",
          title: "Error al subir la imagen",
          description: "No se pudo subir la nueva foto de perfil.",
        });
        setIsUploading(false);
        return;
      }
    }
    
    const userDocRef = doc(db, 'users', user.uid);
    try {
      await updateDoc(userDocRef, {
        name: name,
        surnames: surnames,
        avatar: avatarUrl,
      });

      if(profile) {
        setProfile({...profile, name: name, surnames: surnames, avatar: avatarUrl});
      }
      toast({
        title: "Perfil actualizado",
        description: "Tu información ha sido guardada correctamente.",
      });
    } catch (error) {
       console.error("Error updating profile: ", error);
      toast({
        variant: "destructive",
        title: "Error al guardar",
        description: "No se pudo actualizar tu perfil.",
      });
    } finally {
      setIsUploading(false);
      setAvatarFile(null);
    }
  };

  const getInitials = (nameStr: string, surnamesStr?: string) => {
    if (!nameStr) return 'U';
    if (surnamesStr && surnamesStr.length > 0) {
      return `${nameStr[0]}${surnamesStr[0]}`;
    }
    const names = nameStr.split(' ');
    if (names.length > 1 && names[1]) {
      return `${names[0][0]}${names[1][0]}`;
    }
    return nameStr.substring(0, 2);
  }

  if (loading) {
    return <div>Cargando...</div>;
  }

  return (
    <div className="flex flex-col">
      <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1">
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Perfil</h1>
        </div>
        <UserNav />
      </header>
      <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
        <Card>
            <CardHeader>
                <CardTitle>Editar Perfil</CardTitle>
                <CardDescription>Actualiza tu información personal y foto de perfil.</CardDescription>
            </CardHeader>
          <CardContent>
            <div className="flex flex-col items-center gap-6 md:flex-row md:items-start">
              <div className="relative">
                <Avatar className="h-32 w-32">
                  <AvatarImage src={profile?.avatar} data-ai-hint="user avatar" />
                  <AvatarFallback>{profile ? getInitials(profile.name, profile.surnames) : 'U'}</AvatarFallback>
                </Avatar>
                <Button 
                    variant="outline"
                    size="icon"
                    className="absolute bottom-1 right-1 rounded-full"
                    onClick={() => fileInputRef.current?.click()}>
                  <Camera className="h-5 w-5" />
                </Button>
                <Input 
                    type="file" 
                    className="hidden" 
                    ref={fileInputRef} 
                    onChange={handleAvatarChange}
                    accept="image/*" 
                />
              </div>
              <div className="grid gap-4 flex-1 w-full">
                <div className="grid gap-2">
                  <Label htmlFor="name">Nombre</Label>
                  <Input id="name" value={name} onChange={(e) => setName(e.target.value)} />
                </div>
                <div className="grid gap-2">
                  <Label htmlFor="surnames">Apellidos</Label>
                  <Input id="surnames" value={surnames} onChange={(e) => setSurnames(e.target.value)} />
                </div>
                <div className="grid gap-2">
                  <Label htmlFor="email">Correo electrónico</Label>
                  <Input id="email" value={profile?.email || ''} disabled />
                </div>
              </div>
            </div>
            <div className="mt-6 flex justify-end">
              <Button onClick={handleSaveChanges} disabled={isUploading}>
                {isUploading ? 'Guardando...' : 'Guardar cambios'}
              </Button>
            </div>
          </CardContent>
        </Card>
      </main>
    </div>
  );
}
