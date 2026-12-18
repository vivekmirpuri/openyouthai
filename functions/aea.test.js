const { esCorreoAeA } = require('./aea');

test('solo valen correos de Ayuda en Acción', () => {
  expect(esCorreoAeA(' Persona.Ejemplo@AyudaEnAccion.org ')).toBe(true);
  expect(esCorreoAeA('marta@notayudaenaccion.org')).toBe(false);
  expect(esCorreoAeA('marta@ayudaenaccion.org.evil.com')).toBe(false);
  expect(esCorreoAeA(undefined)).toBe(false);
});
