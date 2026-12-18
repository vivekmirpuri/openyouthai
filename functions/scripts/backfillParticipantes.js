/**
 * Una vez, al desplegar sincronizarParticipante: crea la vinculación
 * (proyectos/{p}/ambitos/{a}/participantes/{uid}) de los jóvenes que ya
 * estaban dados de alta, pendiente y con los contadores de lo que tengan
 * guardado, igual que el trigger. Nunca toca una que ya exista (ni su estado).
 *
 *   node scripts/backfillParticipantes.js --project youthaidev           solo cuenta
 *   node scripts/backfillParticipantes.js --project youthaidev --write   crea las que faltan
 *
 * Credenciales: las de `gcloud auth application-default login`.
 */
const admin = require('firebase-admin');
const orientacion = require('../orientacion');

async function main(args) {
  const i = args.indexOf('--project');
  const projectId = i >= 0 ? args[i + 1] : undefined;
  if (!projectId || projectId.startsWith('--')) {
    console.error('Uso: node scripts/backfillParticipantes.js --project <id> [--write]');
    process.exitCode = 1;
    return;
  }
  const escribir = args.includes('--write');
  admin.initializeApp({ credential: admin.credential.applicationDefault(), projectId });
  const db = admin.firestore();
  const catalogos = new Map(); // nombre y provincia de cada centro o municipio, leídos una vez

  let conEquipo = 0;
  let faltan = 0;
  let creadas = 0;
  let ultimo = null;
  for (;;) {
    let pagina = db.collection('users').where('role', '==', 'Joven').limit(300);
    if (ultimo) pagina = pagina.startAfter(ultimo);
    const usuarios = await pagina.get();
    if (usuarios.empty) break;
    ultimo = usuarios.docs[usuarios.docs.length - 1];

    const jovenes = usuarios.docs
      .map((u) => ({ uid: u.id, user: u.data(), ambito: orientacion.ambitoDelJoven(u.data()) }))
      .filter((j) => j.ambito);
    conEquipo += jovenes.length;
    if (!jovenes.length) continue;
    const vinculaciones = await db.getAll(...jovenes.map((j) => db.doc(orientacion.rutaParticipante(j.ambito, j.uid))));

    for (const [k, j] of jovenes.entries()) {
      const ref = vinculaciones[k].ref;
      if (vinculaciones[k].exists) continue;
      faltan++;
      console.log(`${escribir ? 'Creo' : 'Falta'} ${ref.path}`);
      if (!escribir) continue;

      const catalogo = orientacion.catalogoDelAmbito(j.ambito);
      if (!catalogos.has(catalogo)) catalogos.set(catalogo, (await db.doc(catalogo).get()).data() ?? {});
      const { nombre = '', provincia = '' } = catalogos.get(catalogo);
      const oportunidades = await db.collection(`users/${j.uid}/opportunities`).get();
      const perfil = orientacion.perfilParticipante(j.uid, j.user, j.ambito, String(nombre), String(provincia));
      const nueva = orientacion.participanteNuevo(perfil, j.user, oportunidades.docs.map((d) => d.data()), new Date());
      // ALREADY_EXISTS (6): la ha creado el trigger entretanto; se queda la suya.
      await ref.create(nueva).then(() => { creadas++; }, (e) => { if (e.code !== 6) throw e; });
    }
  }
  console.log(`${conEquipo} jóvenes con equipo, ${faltan} sin vinculación: ${
    escribir ? `${creadas} creadas.` : 'no se ha escrito nada (añade --write para crearlas).'}`);
}

if (require.main === module) {
  main(process.argv.slice(2)).catch((e) => {
    console.error(e);
    process.exitCode = 1;
  });
}
