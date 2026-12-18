/**
 * Minimal example data for a NEW instance, so sign-up, the profile and the
 * vocational test work before you load your own catalogue. It also turns an
 * existing account into the first admin.
 *
 *   node scripts/seed.js --project <id>                    loads the example data
 *   node scripts/seed.js --project <id> --admin <email>    + makes <email> admin
 *   node scripts/seed.js --project <id> --admin <email> --only-admin
 *
 * Example data is only written where the document does not exist: running it
 * again, or on a project with real data, never overwrites anything.
 * --admin needs the account to exist (create it in Authentication → Add user, or
 * sign up in the app). It marks the e-mail as verified, so you can sign in before
 * outgoing mail works.
 *
 * Credentials: `gcloud auth application-default login`, or
 * GOOGLE_APPLICATION_CREDENTIALS with a service-account key of your project.
 * Against the emulator: FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
 */
const admin = require('firebase-admin');
const path = require('path');

const CONFIG_DEFAULT = require(path.join(__dirname, '../../docs/config.default.example.json'));

// The five profiles of the vocational test; the result wheel assumes 7 cards each.
const PERFILES = {
  social: { category: 'Social', color: '#F28B82', tarjetas: [
    'Ayudar a otras personas', 'Enseñar algo que sé', 'Cuidar de alguien', 'Escuchar problemas',
    'Organizar una actividad solidaria', 'Trabajar en equipo', 'Atender al público'] },
  creativo: { category: 'Creativo', color: '#FBBC04', tarjetas: [
    'Dibujar o diseñar', 'Hacer fotos o vídeos', 'Escribir historias', 'Tocar música',
    'Decorar un espacio', 'Inventar ideas nuevas', 'Crear contenido en redes'] },
  tecnico: { category: 'Técnico', color: '#34A853', tarjetas: [
    'Arreglar aparatos', 'Montar muebles', 'Usar herramientas', 'Trabajar con ordenadores',
    'Programar', 'Conducir vehículos', 'Instalar cosas en casa'] },
  analitico: { category: 'Analítico', color: '#4285F4', tarjetas: [
    'Resolver problemas de lógica', 'Investigar cómo funcionan las cosas', 'Trabajar con números',
    'Hacer experimentos', 'Comparar datos', 'Leer sobre ciencia', 'Planificar paso a paso'] },
  emprendedor: { category: 'Emprendedor', color: '#A142F4', tarjetas: [
    'Vender un producto', 'Liderar un grupo', 'Montar mi propio negocio', 'Negociar',
    'Hablar en público', 'Tomar decisiones', 'Convencer a otras personas'] },
};

function ejemplos() {
  const docs = { 'config/default': CONFIG_DEFAULT };
  for (const [id, p] of Object.entries(PERFILES)) {
    docs[`vocacionalCategories/${id}`] = {
      // no 'percentage': the app reads it as a double and Firestore would store 0 as an integer.
      category: p.category, color: p.color, totalSelected: 0,
      text1: `Te interesa el perfil ${p.category}.`, text2: '', text3: '',
    };
    p.tarjetas.forEach((tagName, i) => {
      docs[`vocacionalCards/${id}_${i + 1}`] = {
        tagName, vocacionalCategory: id, image: '', Emoji: '', Unicode: '',
        selected: false, swipeDirection: '',
      };
    });
  }
  const categorias = { deporte: ['Deporte', '⚽', ['Fútbol', 'Baloncesto', 'Correr']],
    cultura: ['Cultura', '🎭', ['Cine', 'Teatro', 'Lectura']],
    tecnologia: ['Tecnología', '💻', ['Videojuegos', 'Programación', 'Redes sociales']] };
  for (const [id, [name, emoji, intereses]] of Object.entries(categorias)) {
    docs[`interestsCategories/${id}`] = { name, emoji };
    intereses.forEach((n, i) => { docs[`interests/${id}_${i + 1}`] = { name: n, categoryId: id }; });
  }
  ['Sin estudios', 'Educación Secundaria (ESO)', 'Bachillerato', 'Formación Profesional', 'Universidad']
    .forEach((name, order) => { docs[`educationLevel/nivel_${order + 1}`] = { name, order: order + 1 }; });
  ['Mujer', 'Hombre', 'No binario', 'Prefiero no decirlo']
    .forEach((name, i) => { docs[`identifications/id_${i + 1}`] = { name }; });
  ['Comunidad de Madrid', 'Andalucía', 'Cataluña']
    .forEach((name, i) => { docs[`communities/c_${i + 1}`] = { name }; });
  // ccaa must be one of app/lib/data/ccas.dart: the app looks centres and towns up by it.
  docs['municipios/madrid'] = { nombre: 'Madrid', provincia: 'Madrid', ccaa: 'Comunidad de Madrid',
    proyectos: ['impulsa_empleo_joven'] };
  docs['centros/ies_ejemplo_madrid'] = { nombre: 'IES Ejemplo', municipioId: 'madrid',
    municipio: 'Madrid', provincia: 'Madrid', ccaa: 'Comunidad de Madrid' };
  docs['proyectos/impulsa_centros'] = { comunidades: ['Comunidad de Madrid'] };
  docs['proyectos/impulsa_empleo_joven'] = { comunidades: ['Comunidad de Madrid'] };
  // The app drops catalogue documents without their own id in an 'id' field.
  for (const ruta of Object.keys(docs)) {
    if (ruta !== 'config/default') docs[ruta] = { id: ruta.split('/')[1], ...docs[ruta] };
  }
  return docs;
}

async function cargarEjemplos(db, docs = ejemplos()) {
  let creados = 0;
  for (const [ruta, datos] of Object.entries(docs)) {
    try {
      await db.doc(ruta).create(datos);
      creados++;
    } catch (e) {
      if (e.code !== 6) throw e; // 6 = ALREADY_EXISTS: keep what is there
    }
  }
  return { creados, total: Object.keys(docs).length };
}

async function hacerAdmin(auth, db, email) {
  const user = await auth.getUserByEmail(email);
  await auth.updateUser(user.uid, { emailVerified: true });
  const ref = db.doc(`users/${user.uid}`);
  const actual = (await ref.get()).data() || {};
  // The admin panel lists people by name: give one only if the account has none.
  await ref.set({
    id: user.uid, email, role: 'Admin', status: 'Activo', ...(actual.name ? {} : { name: 'Admin' }),
  }, { merge: true });
  return user.uid;
}

async function main(args) {
  const arg = (n) => { const i = args.indexOf(n); return i >= 0 ? args[i + 1] : undefined; };
  const projectId = arg('--project');
  const email = arg('--admin');
  if (!projectId || projectId.startsWith('--') || (args.includes('--admin') && !email)) {
    console.error('Uso: node scripts/seed.js --project <id> [--admin <email>] [--only-admin]');
    process.exitCode = 1;
    return;
  }
  admin.initializeApp({ projectId });
  const db = admin.firestore();
  if (!args.includes('--only-admin')) {
    const { creados, total } = await cargarEjemplos(db);
    console.log(`Ejemplos: ${creados} creados, ${total - creados} ya existían.`);
  }
  if (email) console.log(`Admin: ${email} (${await hacerAdmin(admin.auth(), db, email)})`);
}

if (require.main === module) {
  main(process.argv.slice(2)).catch((e) => { console.error(e.message || e); process.exitCode = 1; });
}

module.exports = { ejemplos, cargarEjemplos, hacerAdmin };
