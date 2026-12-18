const admin = require('firebase-admin');
const fs = require('fs');

//DEV
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

//PRO
//const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);


admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

async function downloadCollection(collectionName) {
  const snapshot = await db.collection(collectionName).get();
  const docs = snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));

  fs.writeFileSync(`${collectionName}.json`, JSON.stringify(docs, null, 2));
  console.log(`Colección ${collectionName} descargada con éxito.`);
}

// Reemplaza 'tu_coleccion' con el nombre de tu colección
downloadCollection('vocacionalCategories');

