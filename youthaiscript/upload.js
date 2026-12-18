const admin = require('firebase-admin');
const fs = require('fs');

// Inicializa la app de Firebase
//DEV
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

//PRO
//const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);


admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

async function uploadCollection(collectionName, jsonFilePath) {
  const data = JSON.parse(fs.readFileSync(jsonFilePath, 'utf8'));

  for (const [index, item] of data.entries()) {
    try {
      // Generar un ID único basado en el índice o usa `add` para que Firestore genere un ID automático
      const docRef = db.collection(collectionName).doc(); 
      await docRef.set(item);
      console.log(`Documento ${index + 1} subido:`, item);
    } catch (error) {
      console.error(`Error subiendo el documento ${index + 1}:`, error);
    }
  }

  console.log(`Todos los documentos de ${jsonFilePath} se han subido a la colección '${collectionName}'`);
}

// Reemplaza 'vocacionalCards' con el nombre de tu colección y la ruta al JSON
uploadCollection('vocacionalCards', process.argv[2]);