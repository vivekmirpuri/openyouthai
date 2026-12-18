// npm test: arranca el emulador de Firestore y prueba ../firestore.rules.
const { readFileSync } = require('node:fs');
const { test, before, after, beforeEach } = require('node:test');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, addDoc, collection, query, where, orderBy,
  limit, getDocs, getCountFromServer, serverTimestamp, setLogLevel, arrayUnion,
} = require('firebase/firestore');

setLogLevel('error'); // cada denegación esperada sale como aviso del SDK

const google = { email: 'lucia@gmail.com', firebase: { sign_in_provider: 'google.com' } };
const aea = { email: 'Orientadora.Ejemplo@AyudaEnAccion.org', firebase: { sign_in_provider: 'microsoft.com' } };

let env;

/** Firestore con la sesión de `uid` (null: sin sesión). */
const como = (uid, token = google) =>
  (uid ? env.authenticatedContext(uid, token) : env.unauthenticatedContext()).firestore();

/** Cambia un doc saltándose las reglas (lo que haría una función). */
const sinReglas = (ruta, datos) =>
  env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), ruta), datos, { merge: true }));

// Equipo de orientación: un centro de Impulsa Centros y un municipio de Impulsa Empleo Joven.
const C1 = 'proyectos/impulsa_centros/ambitos/c1';
const M1 = 'proyectos/impulsa_empleo_joven/ambitos/m1';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-youthai',
    firestore: { rules: readFileSync(`${__dirname}/../firestore.rules`, 'utf8') },
  });
});

after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const datos = {
      'users/nuevo': { id: 'nuevo', status: 'Pendiente', role: null }, // como lo crea onUserCreated
      'users/joven': { role: 'Joven', name: 'Lucía', idHash: 'ABC123' },
      'users/otroJoven': { role: 'Joven', name: 'Pablo', idHash: 'XYZ789' },
      'users/orientador': { role: 'Orientador', name: 'Marta', place: 'Madrid' },
      'users/admin': { role: 'Admin', name: 'Admin' },
      'users/joven/opportunities/o1': { title: 'Oferta', order: 0 },
      'chats/deJoven': { userId: 'joven', studentId: '', title: 'Mi chat' },
      'chats/deOrientador': { userId: 'orientador', studentId: 'joven', title: 'Lucía' },
      'centros/c1': { nombre: 'IES Uno', ccaa: 'Madrid' },
      'clients/cl1': { name: 'Cliente' },
      'config/default': { categories: [] },
      'mail/m1': { to: 'x@y.org' },
      // Lucía y Ana, del centro c1 (Ana deja ver todo, pero está pendiente);
      // Pablo, del municipio m1, deja ver todo.
      'users/lucia': { role: 'Joven', name: 'Lucía', proyecto: 'impulsa_centros', centroIds: ['c1'] },
      'users/ana': { role: 'Joven', name: 'Ana', proyecto: 'impulsa_centros', centroIds: ['c1'], equipoVeOportunidades: true },
      'users/pablo': { role: 'Joven', name: 'Pablo', proyecto: 'impulsa_empleo_joven', municipioId: 'm1', equipoVeOportunidades: true },
      'users/marta': { role: 'Orientador', name: 'Marta', surnames: 'Rivas', proyecto: 'impulsa_centros', centroIds: ['c1', 'c2'] },
      'users/jorge': { role: 'Orientador', name: 'Jorge', proyecto: 'impulsa_empleo_joven', municipioId: 'm1' },
      'users/otraOri': { role: 'Orientador', name: 'Sara', proyecto: 'impulsa_centros', centroIds: ['c9'] },
      // Mismo id en otro proyecto, y centros que le quedaron de antes: no es del equipo de c1.
      'users/cruzada': { role: 'Orientador', name: 'Eva', proyecto: 'impulsa_empleo_joven', municipioId: 'c1', centroIds: ['c1'] },
      [`${C1}/participantes/lucia`]: { uid: 'lucia', nombre: 'Lucía', estado: 'activa', vinculadaDesde: null },
      [`${C1}/participantes/ana`]: { uid: 'ana', nombre: 'Ana', estado: 'pendiente', vinculadaDesde: null },
      [`${M1}/participantes/pablo`]: { uid: 'pablo', nombre: 'Pablo', estado: 'activa', vinculadaDesde: null },
      [`${C1}/envios/g1`]: { grupo: 'g1', enviadaPor: 'marta', destinatarioIds: ['lucia'] },
      [`${C1}/envios/g2`]: { grupo: 'g2', enviadaPor: 'otraPersona', destinatarioIds: ['ana'] },
      'users/lucia/opportunities/propia': { title: 'Suya', status: 'solicitada' },
      'users/lucia/opportunities/recibida': { title: 'Del equipo', enviadaPorEquipo: true },
      'users/ana/opportunities/recibida': { title: 'Del equipo', enviadaPorEquipo: true },
      'users/pablo/opportunities/propia': { title: 'Suya' },
      'users/marta/notas/n1': { participanteId: 'lucia', texto: 'Llamar el lunes', creadaEl: new Date() },
    };
    for (const [ruta, d] of Object.entries(datos)) await setDoc(doc(ctx.firestore(), ruta), d);
  });
});

test('cada persona lee y edita su perfil, no el de otra', async () => {
  await assertSucceeds(getDoc(doc(como('joven'), 'users/joven')));
  await assertSucceeds(updateDoc(doc(como('joven'), 'users/joven'), { name: 'Lu', role: 'Joven' }));
  await assertFails(getDoc(doc(como('joven'), 'users/otroJoven')));
  await assertFails(updateDoc(doc(como('joven'), 'users/otroJoven'), { name: 'X' }));
  await assertFails(deleteDoc(doc(como('joven'), 'users/joven')));
  await assertFails(getDoc(doc(como(null), 'users/joven')));
});

test('el joven ve a los orientadores, no al resto de usuarios', async () => {
  const db = como('joven');
  await assertSucceeds(getDocs(query(collection(db, 'users'), where('role', '==', 'Orientador'))));
  await assertSucceeds(getDocs(query(collection(db, 'users'),
    where('role', '==', 'Orientador'), where('place', '==', 'Madrid'))));
  await assertSucceeds(getDoc(doc(db, 'users/orientador')));
  await assertFails(getDocs(collection(db, 'users')));
  await assertFails(getDocs(query(collection(db, 'users'), where('idHash', '==', 'XYZ789'), limit(1))));
});

test('el orientador abre al joven por id o por código, sin volcar la colección', async () => {
  const db = como('orientador');
  await assertSucceeds(getDoc(doc(db, 'users/joven')));
  await assertSucceeds(getDocs(query(collection(db, 'users'), where('idHash', '==', 'ABC123'), limit(1))));
  await assertFails(getDocs(collection(db, 'users')));
  await assertFails(updateDoc(doc(db, 'users/joven'), { name: 'X' }));
});

test('rol propio: de vacío a Joven; Orientador solo con cuenta AeA; Admin nunca', async () => {
  const nuevo = (token) => doc(como('nuevo', token), 'users/nuevo');
  await assertFails(updateDoc(nuevo(google), { role: 'Admin' }));
  await assertFails(updateDoc(nuevo(google), { role: 'Orientador' }));
  await assertFails(updateDoc(nuevo({ ...aea, firebase: { sign_in_provider: 'password' } }), { role: 'Orientador' }));
  await assertFails(updateDoc(nuevo({ ...aea, email: 'ana@gmail.com' }), { role: 'Orientador' }));
  await assertSucceeds(updateDoc(nuevo(google), { role: '' })); // User.toMap() escribe '' sin rol
  await assertSucceeds(updateDoc(nuevo(google), { role: 'Joven' }));
  await assertFails(updateDoc(nuevo(google), { role: 'Admin' }));
  await assertFails(updateDoc(nuevo(google), { role: '' }));
  await assertSucceeds(updateDoc(doc(como('joven', aea), 'users/joven'), { role: 'Orientador' }));
});

test('alta de orientador/a con la cuenta Microsoft de Ayuda en Acción (registro.dart)', async () => {
  await assertSucceeds(updateDoc(doc(como('nuevo', aea), 'users/nuevo'), {
    role: 'Orientador', place: 'Madrid', proyecto: 'impulsa_centros', centroIds: ['c1'],
    name: 'Ana', surnames: 'Ruiz', privacyAcceptedAt: serverTimestamp(),
  }));
});

test('el orientador de antes conserva su rol, pero no lo cambia', async () => {
  const yo = doc(como('orientador', google), 'users/orientador');
  await assertSucceeds(updateDoc(yo, { role: 'Orientador', name: 'Marta G.' }));
  await assertFails(updateDoc(yo, { role: 'Joven' }));
  await assertFails(updateDoc(yo, { role: 'Admin' }));
});

test('crear el propio doc: sin rol o Joven, nunca Admin ni Orientador sin AeA', async () => {
  await assertSucceeds(setDoc(doc(como('sinDoc'), 'users/sinDoc'), { avisosVistos: ['x'] }, { merge: true }));
  await assertSucceeds(setDoc(doc(como('a'), 'users/a'), { role: 'Joven' }));
  await assertFails(setDoc(doc(como('b'), 'users/b'), { role: 'Admin' }));
  await assertFails(setDoc(doc(como('c'), 'users/c'), { role: 'Orientador' }));
  await assertFails(setDoc(doc(como('d'), 'users/otro'), { role: 'Joven' }));
  // onUserCreated no pisa un doc que ya exista: nadie se adelanta con la cuenta activa.
  await assertFails(setDoc(doc(como('e'), 'users/e'), { role: 'Joven', status: 'Activo' }));
  await assertSucceeds(setDoc(doc(como('f'), 'users/f'), { role: 'Joven', status: 'Pendiente' }));
});

test('el estado de la cuenta y el equipo no los cambia la propia persona', async () => {
  await sinReglas('users/suspendido', { role: 'Joven', status: 'Suspended', name: 'Leo' });
  const suspendido = doc(como('suspendido'), 'users/suspendido');
  await assertFails(updateDoc(suspendido, { status: 'Activo' }));
  await assertFails(updateDoc(suspendido, { status: '' }));
  await assertSucceeds(updateDoc(suspendido, { name: 'Leo M.', status: 'Suspended' })); // User.toMap()
  await assertSucceeds(updateDoc(doc(como('joven'), 'users/joven'), { status: '' })); // sin estado: ''

  // Mi perfil: el/la orientador/a cambia su equipo solo con la cuenta de AeA
  // (como en el alta); sin ella, no (verían otros participantes).
  const marta = doc(como('marta'), 'users/marta');
  await assertFails(updateDoc(marta, { centroIds: ['c1', 'c2', 'c9'] }));
  await assertFails(updateDoc(marta, { proyecto: 'impulsa_empleo_joven', municipioId: 'm1' }));
  await assertFails(updateDoc(marta, { municipioId: 'm1' }));
  await assertSucceeds(updateDoc(marta, { name: 'Marta R.', centroIds: ['c1', 'c2'] }));
  await assertSucceeds(updateDoc(doc(como('otraOri', aea), 'users/otraOri'), { centroIds: ['c9', 'c2'] }));
  await assertFails(updateDoc(doc(como('otraOri', aea), 'users/otraOri'), { role: 'Joven' }));
  // Orientador/a de antes sin proyecto ni cuenta AeA: tampoco se da un equipo.
  await sinReglas('users/antiguo', { role: 'Orientador', name: 'Rafa' });
  await assertFails(updateDoc(doc(como('antiguo'), 'users/antiguo'), {
    proyecto: 'impulsa_centros', centroIds: ['c1'],
  }));
  await assertSucceeds(updateDoc(doc(como('antiguo'), 'users/antiguo'), { name: 'Rafa G.' }));
  // El/la joven sí: el nuevo equipo tiene que aceptarle (P-J10).
  await assertSucceeds(updateDoc(doc(como('lucia'), 'users/lucia'), { centroIds: ['c9'] }));
  await assertSucceeds(updateDoc(doc(como('pablo'), 'users/pablo'), {
    proyecto: 'impulsa_centros', centroIds: ['c1'], municipioId: null,
  }));

  // El alta del joven (registro.dart, _finalizar) sigue pasando; la del orientador, arriba.
  await assertSucceeds(updateDoc(doc(como('nuevo'), 'users/nuevo'), {
    role: 'Joven', proyecto: 'impulsa_centros', comunidad: 'Madrid', centroIds: ['c1'], name: 'Lucía',
  }));
  // El panel sí.
  await assertSucceeds(updateDoc(doc(como('admin'), 'users/suspendido'), { status: 'Activo' }));
  await assertSucceeds(updateDoc(doc(como('admin'), 'users/marta'), { centroIds: ['c1', 'c2', 'c9'] }));
});

test('Mis oportunidades: su dueño; su equipo, con vinculación activa, las enviadas y con permiso todas', async () => {
  const joven = como('joven');
  await assertSucceeds(getCountFromServer(collection(joven, 'users/joven/opportunities')));
  await assertSucceeds(setDoc(doc(joven, 'users/joven/opportunities/o2'), { title: 'Nueva' }));
  await assertFails(getDocs(collection(como('orientador'), 'users/joven/opportunities')));
  await assertFails(setDoc(doc(como('otroJoven'), 'users/joven/opportunities/o3'), { title: 'X' }));

  const enviadas = (db, uid) =>
    query(collection(db, `users/${uid}/opportunities`), where('enviadaPorEquipo', '==', true));
  // Lucía (activa) no deja verlas: su equipo, solo las que le envió.
  const marta = como('marta');
  await assertSucceeds(getDocs(enviadas(marta, 'lucia')));
  await assertSucceeds(getDoc(doc(marta, 'users/lucia/opportunities/recibida')));
  await assertFails(getDocs(collection(marta, 'users/lucia/opportunities')));
  await assertFails(getDoc(doc(marta, 'users/lucia/opportunities/propia')));
  // Pablo (activa) deja verlas todas.
  const jorge = como('jorge');
  await assertSucceeds(getDocs(collection(jorge, 'users/pablo/opportunities')));
  await assertSucceeds(getDoc(doc(jorge, 'users/pablo/opportunities/propia')));
  await assertSucceeds(getDocs(enviadas(jorge, 'pablo')));
  // Ana deja verlas, pero su vinculación está pendiente.
  await assertFails(getDocs(collection(marta, 'users/ana/opportunities')));
  await assertFails(getDocs(enviadas(marta, 'ana')));
  // Ni otro centro, ni el mismo id en otro proyecto, ni otro equipo, ni otro joven.
  await assertFails(getDocs(enviadas(como('otraOri'), 'lucia')));
  await assertFails(getDocs(enviadas(como('cruzada'), 'lucia')));
  await assertFails(getDocs(enviadas(jorge, 'lucia')));
  await assertFails(getDocs(enviadas(como('pablo'), 'lucia')));
  // El equipo no escribe en ellas.
  await assertFails(setDoc(doc(marta, 'users/lucia/opportunities/x'), { title: 'X', enviadaPorEquipo: true }));
  await assertFails(updateDoc(doc(marta, 'users/lucia/opportunities/recibida'), { status: 'solicitada' }));
  // Desactivada la vinculación, ya no las ve.
  await sinReglas(`${C1}/participantes/lucia`, { estado: 'desactivada' });
  await assertFails(getDocs(enviadas(marta, 'lucia')));
});

test('vinculaciones: las lee el equipo de su ámbito y el propio joven', async () => {
  const marta = como('marta');
  await assertSucceeds(getDocs(collection(marta, `${C1}/participantes`)));
  await assertSucceeds(getDocs(query(collection(marta, `${C1}/participantes`), where('estado', '==', 'pendiente'))));
  await assertSucceeds(getDoc(doc(marta, `${C1}/participantes/lucia`)));
  await assertSucceeds(getDocs(collection(como('jorge'), `${M1}/participantes`)));
  await assertSucceeds(getDoc(doc(como('lucia'), `${C1}/participantes/lucia`)));
  await assertSucceeds(getDocs(collection(como('admin'), `${C1}/participantes`)));

  await assertFails(getDocs(collection(marta, `${M1}/participantes`))); // otro proyecto
  await assertFails(getDocs(collection(como('otraOri'), `${C1}/participantes`))); // otro centro
  await assertFails(getDoc(doc(como('otraOri'), `${C1}/participantes/lucia`)));
  await assertFails(getDocs(collection(como('cruzada'), `${C1}/participantes`))); // mismo id, otro proyecto
  await assertFails(getDocs(collection(como('orientador'), `${C1}/participantes`))); // sin proyecto
  await assertFails(getDocs(collection(como('lucia'), `${C1}/participantes`))); // el joven, solo la suya
  await assertFails(getDoc(doc(como('lucia'), `${C1}/participantes/ana`)));
  await assertFails(getDoc(doc(como('pablo'), `${C1}/participantes/lucia`)));
  await assertFails(getDoc(doc(como(null), `${C1}/participantes/lucia`)));
});

test('vinculaciones: el equipo solo cambia el estado, con sus transiciones', async () => {
  const db = como('marta');
  const ana = doc(db, `${C1}/participantes/ana`);
  const firma = { estadoEl: serverTimestamp(), estadoPor: 'marta', estadoPorNombre: 'Marta Rivas' };
  const pasarA = (estado, extra = {}) => updateDoc(ana, { estado, ...firma, ...extra });
  const desde = { vinculadaDesde: serverTimestamp() };
  const antiguo = new Date(2020, 0, 1);

  await assertFails(pasarA('desactivada')); // pendiente → desactivada
  await assertFails(pasarA('activa')); // sin vinculadaDesde
  await assertFails(pasarA('activa', { vinculadaDesde: antiguo }));
  await assertFails(pasarA('activa', { ...desde, nombre: 'X' })); // fuera de la lista
  await assertFails(pasarA('activa', { ...desde, oportunidades: { total: 99 } }));
  await assertFails(pasarA('activa', { ...desde, estadoPor: 'jorge' }));
  await assertFails(pasarA('activa', { ...desde, estadoEl: antiguo }));

  await assertSucceeds(pasarA('activa', desde)); // pendiente → activa
  await assertFails(pasarA('activa', desde));
  await assertFails(pasarA('pendiente'));
  await assertFails(pasarA('rechazada'));
  await assertFails(pasarA('desactivada', desde)); // la fecha solo cambia al activar
  await assertSucceeds(pasarA('desactivada')); // activa → desactivada
  await assertFails(pasarA('rechazada'));
  await assertSucceeds(pasarA('activa', desde)); // desactivada → activa

  await sinReglas(`${C1}/participantes/ana`, { estado: 'pendiente' });
  await assertSucceeds(pasarA('rechazada')); // pendiente → rechazada
  await assertFails(pasarA('desactivada'));
  await assertSucceeds(pasarA('activa', desde)); // rechazada → activa

  // Ni el propio joven, ni otro centro, ni el mismo id en otro proyecto.
  const desactivar = (uid) => ({ estado: 'desactivada', estadoEl: serverTimestamp(), estadoPor: uid, estadoPorNombre: uid });
  await assertFails(updateDoc(doc(como('lucia'), `${C1}/participantes/lucia`), desactivar('lucia')));
  await assertFails(updateDoc(doc(como('otraOri'), `${C1}/participantes/lucia`), desactivar('otraOri')));
  await assertFails(updateDoc(doc(como('cruzada'), `${C1}/participantes/lucia`), desactivar('cruzada')));
  // Crearlas y borrarlas es cosa de las funciones.
  await assertFails(setDoc(doc(db, `${C1}/participantes/nuevo`), { estado: 'activa' }));
  await assertFails(setDoc(doc(como('nuevo'), `${C1}/participantes/nuevo`), { estado: 'pendiente' }));
  await assertFails(deleteDoc(doc(db, `${C1}/participantes/lucia`)));
});

test('envíos: los lee el equipo; solo quien envió lo quita del registro', async () => {
  const marta = como('marta');
  await assertSucceeds(getDocs(collection(marta, `${C1}/envios`)));
  await assertSucceeds(getDoc(doc(marta, `${C1}/envios/g2`))); // también los del resto del equipo
  await assertFails(getDocs(collection(marta, `${M1}/envios`)));
  await assertFails(getDocs(collection(como('otraOri'), `${C1}/envios`)));
  await assertFails(getDocs(collection(como('cruzada'), `${C1}/envios`)));
  await assertFails(getDocs(collection(como('lucia'), `${C1}/envios`)));

  // Los crea y los amplía compartirOportunidad.
  await assertFails(setDoc(doc(marta, `${C1}/envios/g3`), { grupo: 'g3', enviadaPor: 'marta' }));
  await assertFails(updateDoc(doc(marta, `${C1}/envios/g1`), { destinatarioIds: ['lucia', 'ana'] }));

  await assertFails(deleteDoc(doc(marta, `${C1}/envios/g2`))); // de otra persona
  await assertFails(deleteDoc(doc(como('lucia'), `${C1}/envios/g1`)));
  await assertSucceeds(deleteDoc(doc(marta, `${C1}/envios/g1`)));
});

test('notas de seguimiento: privadas, con participante y texto de 1 a 2000', async () => {
  const db = como('marta');
  const notas = collection(db, 'users/marta/notas');
  await assertSucceeds(getDocs(query(notas, where('participanteId', '==', 'lucia'))));
  await assertSucceeds(addDoc(notas, { participanteId: 'lucia', texto: 'Llamar', creadaEl: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(db, 'users/marta/notas/n1'), { texto: 'x'.repeat(2000), editadaEl: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(db, 'users/marta/notas/n2'), // «Deshacer» tras borrar
    { participanteId: 'lucia', texto: 'Restaurada', creadaEl: new Date() }));
  await assertFails(addDoc(notas, { participanteId: 'lucia', texto: '' }));
  await assertFails(addDoc(notas, { participanteId: 'lucia', texto: 'x'.repeat(2001) }));
  await assertFails(addDoc(notas, { texto: 'Sin participante' }));
  await assertFails(addDoc(notas, { participanteId: 7, texto: 'Hola' }));
  await assertFails(updateDoc(doc(db, 'users/marta/notas/n1'), { texto: '' }));
  await assertSucceeds(deleteDoc(doc(db, 'users/marta/notas/n1')));

  for (const otro of [como('jorge'), como('lucia'), como('admin')]) {
    await assertFails(getDocs(query(collection(otro, 'users/marta/notas'), where('participanteId', '==', 'lucia'))));
    await assertFails(getDoc(doc(otro, 'users/marta/notas/n2')));
    await assertFails(addDoc(collection(otro, 'users/marta/notas'), { participanteId: 'lucia', texto: 'X' }));
  }
});

test('chats: cada cual los suyos; el orientador busca el suyo con un joven', async () => {
  const joven = como('joven');
  await assertSucceeds(addDoc(collection(joven, 'chats'), { userId: 'joven', studentId: '', title: 'Hola' }));
  await assertFails(addDoc(collection(joven, 'chats'), { userId: 'otroJoven', title: 'Hola' }));
  await assertSucceeds(getDocs(query(collection(joven, 'chats'),
    where('userId', '==', 'joven'), orderBy('lastupdate', 'desc'))));
  await assertSucceeds(updateDoc(doc(joven, 'chats/deJoven'), { title: 'Otro' }));
  await assertFails(updateDoc(doc(joven, 'chats/deJoven'), { userId: 'otroJoven' }));
  await assertFails(getDoc(doc(joven, 'chats/deOrientador')));
  await assertFails(getDoc(doc(como('otroJoven'), 'chats/deJoven')));
  await assertFails(deleteDoc(doc(como('otroJoven'), 'chats/deJoven')));
  await assertSucceeds(deleteDoc(doc(joven, 'chats/deJoven')));

  const orientador = como('orientador');
  await assertSucceeds(getDocs(query(collection(orientador, 'chats'),
    where('userId', '==', 'orientador'), where('studentId', '==', 'joven'), limit(1))));
  await assertFails(getDocs(query(collection(orientador, 'chats'), where('studentId', '==', 'joven'), limit(1))));
});

test('catálogos: los lee cualquier sesión y solo los cambia el panel', async () => {
  await assertSucceeds(getDocs(query(collection(como('joven'), 'centros'), where('ccaa', '==', 'Madrid'))));
  await assertSucceeds(getDoc(doc(como('sinDoc'), 'proyectos/impulsa_centros')));
  await assertSucceeds(getDocs(collection(como('joven'), 'identifications')));
  await assertFails(getDocs(collection(como(null), 'centros')));
  await assertFails(setDoc(doc(como('orientador'), 'interests/i1'), { name: 'X' }));
  await assertSucceeds(setDoc(doc(como('admin'), 'centros/c2'), { nombre: 'IES Dos', ccaa: 'Galicia' }));
});

test('centros y municipios del alta: el panel los da de alta y los quita, y cuenta quién los tiene', async () => {
  const admin = como('admin');
  const arzua = { nombre: 'Arzúa', provincia: 'A Coruña', ccaa: 'Galicia', proyectos: [] };
  await assertSucceeds(setDoc(doc(admin, 'municipios/arzua-a-coruna'), arzua));
  await assertSucceeds(updateDoc(doc(admin, 'municipios/arzua-a-coruna'),
    { proyectos: arrayUnion('impulsa_empleo_joven') }));
  await assertSucceeds(setDoc(doc(admin, 'centros/ceip-de-arzua-arzua'), {
    nombre: 'CEIP de Arzúa', municipioId: 'arzua-a-coruna', municipio: 'Arzúa', provincia: 'A Coruña', ccaa: 'Galicia',
  }));
  // Antes de quitar uno, el panel cuenta quién lo tiene en su perfil.
  await assertSucceeds(getCountFromServer(query(collection(admin, 'users'),
    where('centroIds', 'array-contains', 'ceip-de-arzua-arzua'))));
  await assertSucceeds(getCountFromServer(query(collection(admin, 'users'), where('municipioId', '==', 'arzua-a-coruna'))));
  await assertSucceeds(deleteDoc(doc(admin, 'centros/ceip-de-arzua-arzua')));
  await assertSucceeds(deleteDoc(doc(admin, 'municipios/arzua-a-coruna')));

  for (const db of [como('joven'), como('orientador', aea)]) {
    await assertFails(setDoc(doc(db, 'centros/ies-tres-arzua'), { nombre: 'IES Tres', ccaa: 'Galicia' }));
    await assertFails(setDoc(doc(db, 'municipios/melide-a-coruna'), arzua));
    await assertFails(setDoc(doc(db, 'proyectos/impulsa_centros'), { comunidades: ['Galicia'] }));
    await assertFails(deleteDoc(doc(db, 'centros/c1')));
  }
});

test('contacto sin sesión, peticiones de correo y cambios de perfil: solo crear lo propio', async () => {
  await assertSucceeds(addDoc(collection(como(null), 'contacts'),
    { email: 'a@b.org', name: 'A', message: 'Hola', createdAt: serverTimestamp() }));
  await assertSucceeds(addDoc(collection(como('joven'), 'mailRequests'),
    { requesterId: 'joven', orientatorId: 'orientador', template: 't', status: 'pending', requestedAt: serverTimestamp() }));
  await assertFails(addDoc(collection(como('joven'), 'mailRequests'), { requesterId: 'otroJoven' }));
  await assertSucceeds(addDoc(collection(como('joven'), 'usersProfileUpdate'),
    { userId: 'joven', field: 'place', from: 'A', to: 'B', createdAt: serverTimestamp() }));
  await assertFails(addDoc(collection(como('joven'), 'usersProfileUpdate'), { userId: 'otroJoven' }));
});

test('el panel (role Admin) gestiona usuarios, chats, clientes y config', async () => {
  const db = como('admin', { email: 'admin@x.org', firebase: { sign_in_provider: 'password' } });
  await assertSucceeds(getDocs(collection(db, 'users')));
  await assertSucceeds(updateDoc(doc(db, 'users/joven'), { status: 'Suspended' }));
  await assertSucceeds(setDoc(doc(db, 'users/alta'), { role: 'Orientador', status: 'Activo' })); // «Crear usuario»
  await assertSucceeds(getDocs(collection(db, 'chats')));
  await assertSucceeds(addDoc(collection(db, 'clients'), { name: 'Nuevo' }));
  await assertSucceeds(getDoc(doc(db, 'config/default')));
  await assertSucceeds(getDocs(collection(db, 'analyticsFirebase')));
  await assertFails(getDocs(collection(db, 'mail'))); // fuera de las reglas: solo Admin SDK
});

test('quien no es Admin no entra en lo del panel', async () => {
  for (const db of [como('orientador'), como('sinDoc'), como('joven', { ...google, admin: true })]) {
    await assertFails(getDocs(collection(db, 'clients')));
    await assertFails(getDoc(doc(db, 'config/default')));
    await assertFails(getDocs(collection(db, 'analyticsFirebase')));
    await assertFails(getDocs(collection(db, 'chats')));
    await assertFails(getDocs(collection(db, 'contacts')));
    await assertFails(getDocs(collection(db, 'mailRequests')));
    await assertFails(getDocs(collection(db, 'usersProfileUpdate')));
    await assertFails(getDocs(collection(db, 'mail')));
  }
});
