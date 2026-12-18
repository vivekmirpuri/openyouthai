// Igual que app/lib/data/ccas.dart: la app guarda este valor en users/{uid}.place
// y busca a las personas orientadoras de la misma comunidad por él.
export const COMUNIDADES = [
  'Andalucía', 'Aragón', 'Canarias', 'Cantabria', 'Castilla y León', 'Castilla-La Mancha',
  'Cataluña', 'Ceuta', 'Comunidad de Madrid', 'Comunidad Valenciana', 'Extremadura', 'Galicia',
  'Islas Baleares', 'La Rioja', 'Melilla', 'Navarra', 'País Vasco', 'Principado de Asturias',
  'Región de Murcia',
] as const;

// Ids como los del cargador (slug en app/tool/registro_a_firestore.py): sin
// tildes ni signos, en minúsculas y con guiones. Así el panel no duplica lo
// que ya está cargado.
export const slug = (texto: string) =>
  texto
    .normalize('NFKD')
    .replace(/[^\x00-\x7F]/g, '')
    .toLowerCase()
    .replace(/[-/]/g, ' ')
    .split(/\s+/)
    .filter(Boolean)
    .join('-');

// Ids de proyectos/{id} que usa el alta de la app (app/lib/ui/screens/registro.dart).
export const PROYECTOS = [
  { id: 'impulsa_centros', nombre: 'Impulsa Centros' },
  { id: 'impulsa_empleo_joven', nombre: 'Impulsa Empleo Joven' },
] as const;
