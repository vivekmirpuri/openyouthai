// npm test: prueba ../storage.rules contra el emulador de Storage.
const { readFileSync } = require('node:fs');
const { test, before, after } = require('node:test');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { ref, uploadBytes, getBytes } = require('firebase/storage');
const { doc, setDoc } = require('firebase/firestore');

let env;
const img = new Uint8Array([1, 2, 3]);
const jpg = { contentType: 'image/jpeg' };
const st = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).storage();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-youthai',
    storage: { rules: readFileSync(`${__dirname}/../storage.rules`, 'utf8') },
    firestore: { rules: 'rules_version = "2"; service cloud.firestore { match /{d=**} { allow read; } }' },
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'users/admin'), { role: 'Admin' });
    await setDoc(doc(ctx.firestore(), 'users/ana'), { role: 'Joven' });
    await uploadBytes(ref(ctx.storage(), 'qrCodes/ana.png'), img, { contentType: 'image/png' });
  });
});
after(() => env.cleanup());

test('cada cual sube su foto de perfil, y solo una imagen', async () => {
  await assertSucceeds(uploadBytes(ref(st('ana'), 'users/ana'), img, jpg));
  await assertSucceeds(uploadBytes(ref(st('ana'), 'users/ana/foto.jpg'), img, jpg));
  await assertFails(uploadBytes(ref(st('ana'), 'users/ana'), img, { contentType: 'text/html' }));
  await assertFails(uploadBytes(ref(st('ana'), 'users/luis'), img, jpg));
  await assertFails(uploadBytes(ref(st(null), 'users/ana'), img, jpg));
});

test('solo el admin lee los QR', async () => {
  await assertSucceeds(getBytes(ref(st('admin'), 'qrCodes/ana.png')));
  await assertFails(getBytes(ref(st('ana'), 'qrCodes/ana.png')));
});
