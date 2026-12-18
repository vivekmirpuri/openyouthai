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

async function addInterests() {
  const interestsNames = [
    'Programación',
    'Desarrollo apps', 
    'Soporte informático'
  ];

    for (const interest of interestsNames) {
        const doc = await db.collection('interests').add({ 
          categoryId: '48kJzR62i5jtoosFIzII', // Informática
          name: interest
        });

        await db.doc(`interests/${doc.id}`).set({ id: doc.id }, { merge: true });
    }

}

addInterests();