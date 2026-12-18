'use client';

import { useEffect, useState, createContext, useContext } from 'react';
import Link from 'next/link';
import { onAuthStateChanged, User } from 'firebase/auth';
import { auth } from '@/lib/firebase';
import {
    Dialog,
    DialogContent,
    DialogDescription,
    DialogHeader,
    DialogTitle,
} from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';

// Create a context for auth dialog control
interface AuthDialogContextType {
    showAuthDialog: () => void;
}

const AuthDialogContext = createContext<AuthDialogContextType | null>(null);

export const useAuthDialog = () => {
    const context = useContext(AuthDialogContext);
    if (!context) {
        throw new Error('useAuthDialog must be used within AuthCheck');
    }
    return context;
};

export default function AuthCheck({ children }: { children?: React.ReactNode }) {
    const [loading, setLoading] = useState(true);
    const [showDialog, setShowDialog] = useState(false);

    useEffect(() => {
        const unsubscribe = onAuthStateChanged(auth, (currentUser) => {
            setLoading(false);
            if (!currentUser) {
                setShowDialog(true);
            } else {
                setShowDialog(false);
            }
        });

        return () => unsubscribe();
    }, []);

    const showAuthDialog = () => {
        setShowDialog(true);
    };

    if (loading) return null;

    return (
        <AuthDialogContext.Provider value={{ showAuthDialog }}>
            {children}
            <Dialog open={showDialog} onOpenChange={() => { }}>
                <DialogContent
                    className="sm:max-w-md [&>button]:hidden text-center z-[100] bg-background"
                    onPointerDownOutside={(e) => e.preventDefault()}
                    onEscapeKeyDown={(e) => e.preventDefault()}
                >
                    <DialogHeader>
                        <DialogTitle>Acceso Restringido</DialogTitle>
                        <DialogDescription>
                            Necesitas iniciar sesión para acceder a los datos de esta aplicación.
                        </DialogDescription>
                    </DialogHeader>
                    <div className="flex items-center justify-center py-4">
                        <Button asChild>
                            <Link href="/login">Iniciar Sesión</Link>
                        </Button>
                    </div>
                </DialogContent>
            </Dialog>
        </AuthDialogContext.Provider>
    );
}
