const { FieldValue } = require('firebase-admin/firestore');

/**
 * Activa la cuenta tras verificar el correo y, solo la primera vez, encola la
 * bienvenida al usuario y el aviso al admin.
 *
 * Todo va en una transacción: el clic en "Continuar" tras verificar
 * (verifyEmailCallback) y la app al detectar la verificación
 * (onFirstEmailVerification) llegan casi a la vez. Con leer, comprobar y
 * escribir por separado los dos veían welcomeSent=false y la persona recibía
 * dos bienvenidas. Dentro de la transacción, la segunda se reintenta, ya ve
 * welcomeSent=true y no encola nada.
 *
 * 'Suspended' (u otro estado del panel) no se toca: es la única barrera real
 * de suspensión, porque la cuenta no se deshabilita en Auth.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {{uid: string, email?: string,
 *          bienvenida: () => {subject: string, html: string},
 *          avisoAdmin: (email: string) => {to: string, subject: string, html: string}}} opciones
 * @returns {Promise<'bienvenida' | 'yaEnviada' | 'noActivable'>}
 */
function activarYDarBienvenida(db, { uid, email, bienvenida, avisoAdmin }) {
  const userRef = db.collection('users').doc(uid);
  return db.runTransaction(async (tx) => {
    const datos = (await tx.get(userRef)).data() || {};
    const estado = datos.status || 'Pendiente';
    if (estado !== 'Pendiente' && estado !== 'Activo') return 'noActivable';

    // El estado se escribe siempre, no solo la primera vez: hay cuentas con
    // welcomeSent=true que se quedaron en 'Pendiente'.
    tx.set(userRef, {
      status: 'Activo',
      emailVerifiedAt: FieldValue.serverTimestamp(),
      welcomeSent: true,
    }, { merge: true });
    if (datos.welcomeSent) return 'yaEnviada';

    const destinatario = email || datos.email || '';
    if (destinatario) {
      tx.set(db.collection('mail').doc(), { to: destinatario, message: bienvenida() });
    }
    const { to, ...mensajeAdmin } = avisoAdmin(destinatario || '(sin email)');
    tx.set(db.collection('mail').doc(), { to, message: mensajeAdmin });
    return 'bienvenida';
  });
}

/**
 * El doc users/{uid} de una cuenta nueva (onUserCreated). Si ya existe (el
 * panel lo escribe al «Crear usuario», a menudo antes de que llegue el
 * trigger), solo se completa lo que falte: su rol y su estado se quedan.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {object} datos
 */
function crearDocDeUsuario(db, uid, datos) {
  const userRef = db.collection('users').doc(uid);
  return db.runTransaction(async (tx) => {
    const actuales = (await tx.get(userRef)).data();
    const faltan = actuales
      ? Object.fromEntries(Object.entries(datos).filter(([campo]) => !(campo in actuales)))
      : datos;
    if (Object.keys(faltan).length) tx.set(userRef, faltan, { merge: true });
  });
}

module.exports = { activarYDarBienvenida, crearDocDeUsuario };
