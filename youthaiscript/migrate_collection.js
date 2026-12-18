// Copiar y pegar en la carpeta functions y ejecutar desde allí, para que coja la librería de firebase-admin del package.jsonconst sourceAdmin = require('firebase-admin');
const sourceAdmin = require('firebase-admin');
const targetAdmin = require('firebase-admin');

//DEV
const devServiceAccount = require(process.env.SOURCE_CREDENTIALS);

//PRO
const proServiceAccount = require(process.env.TARGET_CREDENTIALS);

sourceAdmin.initializeApp({
  credential: sourceAdmin.credential.cert(devServiceAccount),
}, 'sourceApp');

targetAdmin.initializeApp({
  credential: targetAdmin.credential.cert(proServiceAccount),
}, 'targetApp');

const sourceDb = sourceAdmin.firestore(sourceAdmin.app('sourceApp'));
const targetDb = targetAdmin.firestore(targetAdmin.app('targetApp'));

async function migrateCollection(collectionName) {
  const snapshot = await sourceDb.collection(collectionName).get();

  for (const doc of snapshot.docs) {
    await targetDb.collection(collectionName).doc(doc.id).set(doc.data());
    console.log(`Migrated doc ${doc.id} in ${collectionName}`);
  }

  console.log(`✅ Migrated collection ${collectionName}`);
}

migrateCollection('collectionName'); // TODO: Write the name of the collection you want to migrate