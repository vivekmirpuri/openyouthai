const { activarYDarBienvenida, crearDocDeUsuario } = require('./welcome');

jest.mock('firebase-admin/firestore', () => ({
  FieldValue: { serverTimestamp: () => 'ahora' },
}));

/** Firestore en memoria: las transacciones van de una en una, como en el real. */
function dbFalsa(usuarios) {
  const docs = { ...usuarios };
  const correos = [];
  let cola = Promise.resolve();
  let id = 0;
  const ref = (coleccion, clave) => ({ coleccion, clave });
  const db = {
    correos,
    docs,
    collection: (coleccion) => ({ doc: (clave = `m${id++}`) => ref(coleccion, clave) }),
    runTransaction(fn) {
      const vuelta = cola.then(() => fn({
        get: async (r) => ({ data: () => docs[r.clave] }),
        set: (r, datos, opciones) => {
          if (r.coleccion === 'mail') correos.push(datos);
          else docs[r.clave] = opciones?.merge ? { ...docs[r.clave], ...datos } : datos;
        },
      }));
      cola = vuelta.catch(() => {});
      return vuelta;
    },
  };
  return db;
}

const correos = {
  bienvenida: () => ({ subject: '¡Bienvenido/a a YoüthAI!', html: '<p>hola</p>' }),
  avisoAdmin: (email) => ({ to: 'admin@x.org', subject: 'Nuevo usuario', html: email }),
};

test('dos verificaciones a la vez: una sola bienvenida', async () => {
  const db = dbFalsa({ u1: { status: 'Pendiente', email: 'ana@x.org' } });

  const resultados = await Promise.all([
    activarYDarBienvenida(db, { uid: 'u1', email: 'ana@x.org', ...correos }),
    activarYDarBienvenida(db, { uid: 'u1', email: 'ana@x.org', ...correos }),
  ]);

  expect(resultados.sort()).toEqual(['bienvenida', 'yaEnviada']);
  expect(db.correos.map((c) => c.to)).toEqual(['ana@x.org', 'admin@x.org']);
  expect(db.docs.u1).toMatchObject({ status: 'Activo', welcomeSent: true });
});

test('sin correo en el token usa el guardado', async () => {
  const db = dbFalsa({ u1: { status: 'Pendiente', email: 'ana@x.org' } });
  await activarYDarBienvenida(db, { uid: 'u1', ...correos });
  expect(db.correos[0].to).toBe('ana@x.org');
  expect(db.correos[1].message.html).toBe('ana@x.org');
});

test('una cuenta suspendida no se activa ni recibe correos', async () => {
  const db = dbFalsa({ u1: { status: 'Suspended', email: 'ana@x.org' } });
  expect(await activarYDarBienvenida(db, { uid: 'u1', ...correos })).toBe('noActivable');
  expect(db.correos).toEqual([]);
  expect(db.docs.u1.status).toBe('Suspended');
});

test('ya bienvenida pero en Pendiente: se activa sin volver a escribir', async () => {
  const db = dbFalsa({ u1: { status: 'Pendiente', welcomeSent: true } });
  expect(await activarYDarBienvenida(db, { uid: 'u1', ...correos })).toBe('yaEnviada');
  expect(db.correos).toEqual([]);
  expect(db.docs.u1.status).toBe('Activo');
});

test('onUserCreated no pisa el doc que ya escribió el panel: solo completa lo que falta', async () => {
  const db = dbFalsa({ u1: { role: 'Orientador', status: 'Activo', email: 'ana@x.org', name: 'Ana' } });
  const nuevo = (uid) => ({ id: uid, email: 'ana@x.org', authenticationType: 'password', status: 'Pendiente', role: null });

  await crearDocDeUsuario(db, 'u1', nuevo('u1'));
  expect(db.docs.u1).toEqual({
    role: 'Orientador', status: 'Activo', email: 'ana@x.org', name: 'Ana', id: 'u1', authenticationType: 'password',
  });

  await crearDocDeUsuario(db, 'u2', nuevo('u2'));
  expect(db.docs.u2).toEqual(nuevo('u2'));
});
