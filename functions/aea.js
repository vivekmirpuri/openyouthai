/** Las cuentas de Microsoft son solo para el personal de Ayuda en Acción
 * (alta de orientador/a). La app hace la misma comprobación (esCorreoAeA). */
exports.esCorreoAeA = (correo) =>
  (correo || '').trim().toLowerCase().endsWith('@ayudaenaccion.org');
