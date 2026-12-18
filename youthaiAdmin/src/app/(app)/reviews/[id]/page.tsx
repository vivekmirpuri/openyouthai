
'use client';

import { useEffect, useState } from 'react';
import { useRouter, useParams } from 'next/navigation';
import { doc, getDoc } from 'firebase/firestore';
import { db } from '@/lib/firebase';
import { Chat, Message } from '@/lib/types';
import {
  Card,
  CardContent,
  CardHeader,
  CardTitle,
} from '@/components/ui/card';
import { SidebarTrigger } from '@/components/ui/sidebar';
import UserNav from '@/components/user-nav';
import { Button } from '@/components/ui/button';
import { ArrowLeft, ThumbsDown, ThumbsUp } from 'lucide-react';
import { Skeleton } from '@/components/ui/skeleton';
import { Avatar, AvatarFallback, AvatarImage } from '@/components/ui/avatar';
import { cn } from '@/lib/utils';

export default function ChatDetailPage() {
  const [chat, setChat] = useState<Chat | null>(null);
  const [loading, setLoading] = useState(true);
  const params = useParams();
  const router = useRouter();
  const { id } = params;

  useEffect(() => {
    const fetchChat = async () => {
      if (id) {
        setLoading(true);
        try {
          const chatDocRef = doc(db, 'chats', id as string);
          const chatDoc = await getDoc(chatDocRef);

          if (chatDoc.exists()) {
            const chatData = { id: chatDoc.id, ...chatDoc.data() } as Chat;
            // Sort messages by date
            chatData.messages.sort((a, b) => (a.date?.toDate()?.getTime() || 0) - (b.date?.toDate()?.getTime() || 0));
            setChat(chatData);
          } else {
            console.log('No such chat!');
          }
        } catch (error) {
          console.error('Error fetching chat: ', error);
        } finally {
          setLoading(false);
        }
      }
    };
    fetchChat();
  }, [id]);

  const formatDate = (date: any) => {
    if (!date) return '';
    if (date.toDate) {
      return new Intl.DateTimeFormat('es-ES', {
        hour: '2-digit',
        minute: '2-digit',
      }).format(date.toDate());
    }
    return '';
  };
  
  if (loading) {
    return (
        <div className="flex flex-col">
            <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
                <Skeleton className="h-8 w-8" />
                <Skeleton className="h-6 w-48" />
            </header>
            <main className="flex-1 p-4 md:p-6 space-y-4">
                <Skeleton className="h-20 w-full" />
                <Skeleton className="h-20 w-full" />
                <Skeleton className="h-20 w-full" />
            </main>
        </div>
    )
  }

  if (!chat) {
    return <div>Chat no encontrado.</div>;
  }

  return (
    <div className="flex flex-col h-screen">
       <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6 shrink-0">
        <SidebarTrigger className="md:hidden" />
        <div className="flex-1 flex items-center gap-4">
            <Button variant="outline" size="icon" className="h-8 w-8" onClick={() => router.back()}>
                <ArrowLeft className="h-4 w-4" />
                <span className="sr-only">Volver</span>
            </Button>
          <h1 className="text-lg font-semibold md:text-2xl font-headline">Detalle del Chat</h1>
        </div>
        <UserNav />
      </header>
      <main className="flex-1 overflow-y-auto p-4 md:p-6">
        <Card>
            <CardHeader>
                <CardTitle>Conversación</CardTitle>
            </CardHeader>
            <CardContent className="space-y-4">
                {chat.messages.map((message, index) => (
                    <div key={index} className={cn(
                        "flex items-end gap-2",
                        message.role === 'user' ? 'justify-end' : 'justify-start'
                    )}>
                        {message.role === 'assistant' && (
                            <Avatar className="h-8 w-8">
                                <AvatarImage src="https://firebasestorage.googleapis.com/v0/b/youthaid-e7934.appspot.com/o/logo-youthai-chat.png?alt=media&token=8410bf23-a9e9-4409-88a8-8713c4b05683" alt="YoüthAI Logo" />
                                <AvatarFallback>Y</AvatarFallback>
                            </Avatar>
                        )}
                        <div className={cn(
                            "max-w-md rounded-lg p-3",
                            message.role === 'user'
                                ? "bg-primary text-primary-foreground"
                                : "bg-muted"
                        )}>
                            <p className="text-sm">{message.content}</p>
                            <p className="text-xs text-right mt-1 opacity-70">{formatDate(message.date)}</p>
                        </div>
                        {message.quality === 'like' && (
                            <ThumbsUp className="h-5 w-5 text-green-500" />
                        )}
                        {message.quality === 'dislike' && (
                            <ThumbsDown className="h-5 w-5 text-red-500" />
                        )}
                    </div>
                ))}
            </CardContent>
        </Card>
      </main>
    </div>
  );
}
