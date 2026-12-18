import { SidebarTrigger } from '@/components/ui/sidebar';
import {
    Accordion,
    AccordionContent,
    AccordionItem,
    AccordionTrigger,
} from "@/components/ui/accordion"
import UserNav from '@/components/user-nav';
import {
    Card,
    CardContent,
    CardDescription,
    CardHeader,
    CardTitle,
} from '@/components/ui/card';

export default function HelpPage() {
    return (
        <div className="flex flex-col">
            <header className="flex h-14 items-center gap-4 border-b bg-muted/40 px-6">
                <SidebarTrigger className="md:hidden" />
                <div className="flex-1">
                    <h1 className="text-lg font-semibold md:text-2xl font-headline">Ayuda</h1>
                </div>
                <UserNav />
            </header>
            <main className="flex flex-1 flex-col gap-4 p-4 md:gap-8 md:p-6">
                <Card>
                    <CardHeader>
                        <CardTitle>Escanear webs para la información secundaria</CardTitle>
                        <CardDescription>
                            Guía sobre cómo funciona el scraper y cómo optimizar su uso.
                        </CardDescription>
                    </CardHeader>
                    <CardContent>
                        <Accordion type="single" collapsible className="w-full">
                            <AccordionItem value="item-1">
                                <AccordionTrigger>Estrategia para webs grandes y subdominios</AccordionTrigger>
                                <AccordionContent>
                                    Si una web es inmensa y no podemos saber el alcance de subdominios que tiene, mucho mejor subdividirla en subdominios concretos y escanear esos subdominios. Tardará menos y tendremos menos ruido en la base de datos.
                                </AccordionContent>
                            </AccordionItem>
                            <AccordionItem value="item-2">
                                <AccordionTrigger>Qué Información se escanea</AccordionTrigger>
                                <AccordionContent className="space-y-2">
                                    <p>
                                        El sistema escanea exclusivamente la información que esté reflejada en <strong>texto plano</strong> en cada web y descarga los <strong>documentos multimedia</strong> que encuentre.
                                    </p>
                                    <p>
                                        Toda la información que no esté a la vista, o en documentos, no se escanea.
                                    </p>
                                    <p className="text-muted-foreground">
                                        <em>Ejemplos de recursos no útiles:</em> vídeos incrustados, buscadores interactivos, páginas web resumen que contengan muchos enlaces externos...
                                    </p>
                                </AccordionContent>
                            </AccordionItem>
                            <AccordionItem value="item-3">
                                <AccordionTrigger>Lógica de subdominios</AccordionTrigger>
                                <AccordionContent>
                                    <p className="mb-2">
                                        Sólo se escanean los subdominios que empiecen por la misma raíz que la web principal que pongamos como URL principal.
                                    </p>
                                    <p className="text-muted-foreground">
                                        <em>Por ejemplo: si ponemos como URL principal <span className="text-primary underline">https://ayudaenaccion.org/quienes-somos/</span>, todos los enlaces que <strong>NO</strong> empiecen por ese texto exacto quedan descartados.</em>
                                    </p>
                                </AccordionContent>
                            </AccordionItem>
                            <AccordionItem value="item-4">
                                <AccordionTrigger>Control de enlaces (BlackList / IncludeList)</AccordionTrigger>
                                <AccordionContent className="space-y-4">
                                    <div>
                                        <h4 className="font-semibold mb-1">BlackList (Lista negra)</h4>
                                        <p>
                                            Podemos añadir cadenas de texto para excluir cualquier enlace que contenga dicha cadena.
                                        </p>
                                    </div>
                                    <div>
                                        <h4 className="font-semibold mb-1">IncludeList (Lista de inclusión)</h4>
                                        <p>
                                            Funciona de manera contraria: todos los enlaces que contengan la cadena de texto definida serán tenidos en cuenta <strong>aunque NO empiecen por la URL principal</strong>.
                                        </p>
                                    </div>
                                    <p className="text-sm text-muted-foreground mt-2">
                                        Nota: La BlackList tiene mayor prioridad que la IncludeList.
                                    </p>
                                </AccordionContent>
                            </AccordionItem>
                        </Accordion>
                    </CardContent>
                </Card>
            </main>
        </div>
    );
}
