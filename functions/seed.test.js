const fs = require('fs');
const path = require('path');
const { ejemplos, cargarEjemplos, hacerAdmin } = require('./scripts/seed');

const docs = ejemplos();
const de = (col) => Object.entries(docs).filter(([r]) => r.startsWith(`${col}/`));

test('each vocational profile has the 7 cards the result wheel assumes', () => {
  const perfiles = de('vocacionalCategories').map(([r]) => r.split('/')[1]);
  expect(perfiles).toHaveLength(5);
  for (const p of perfiles) {
    expect(de('vocacionalCards').filter(([, d]) => d.vocacionalCategory === p)).toHaveLength(7);
  }
});

test('interests point to existing categories', () => {
  const categorias = new Set(de('interestsCategories').map(([r]) => r.split('/')[1]));
  for (const [, d] of de('interests')) expect(categorias.has(d.categoryId)).toBe(true);
});

test('centres and towns use a community the app knows', () => {
  const ccaas = fs.readFileSync(path.join(__dirname, '../app/lib/data/ccas.dart'), 'utf8');
  for (const [, d] of [...de('centros'), ...de('municipios')]) expect(ccaas).toContain(`"${d.ccaa}"`);
});

test('never overwrites an existing document', async () => {
  const escritos = [];
  const db = { doc: (r) => ({ create: async (d) => {
    if (r === 'config/default') throw Object.assign(new Error('exists'), { code: 6 });
    escritos.push(r);
  } }) };
  const { creados, total } = await cargarEjemplos(db, { 'config/default': {}, 'interests/a': {} });
  expect([creados, total, escritos]).toEqual([1, 2, ['interests/a']]);
});

test('every catalogue document carries its own id, as the app requires', () => {
  for (const [ruta, d] of Object.entries(docs)) {
    if (ruta !== 'config/default') expect(d.id).toBe(ruta.split('/')[1]);
  }
});

test('the first admin keeps their name, and gets one if they had none', async () => {
  const auth = { getUserByEmail: async () => ({ uid: 'u1' }), updateUser: async () => {} };
  const escrito = (previo) => {
    let datos;
    const db = { doc: () => ({ get: async () => ({ data: () => previo }), set: async (d) => { datos = d; } }) };
    return hacerAdmin(auth, db, 'a@b.org').then(() => datos);
  };
  expect((await escrito(undefined)).name).toBe('Admin');
  expect((await escrito({ name: 'Lucía' })).name).toBeUndefined();
  expect((await escrito({ name: 'Lucía' })).role).toBe('Admin');
});
