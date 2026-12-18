// Copiar y pegar en la carpeta functions y ejecutar desde allí, para que coja la librería de firebase-admin del package.json
const admin = require('firebase-admin');

//DEV
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

//PRO
//const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);


admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

async function setIds() {
    const collectionName = "provisional"; // Asignar el nombre de la colección a la que queremos añadirle los IDs

    const snapshot = await db.collection(collectionName).get();

    for (const document of snapshot.docs) {
        await db.doc(`${collectionName}/${document.id}`).set({ id: document.id }, { merge: true });
    }

}

setIds();