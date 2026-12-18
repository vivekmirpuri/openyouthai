// Copiar y pegar en la carpeta functions y ejecutar desde allí, para que coja la librería de firebase-admin del package.json
const admin = require('firebase-admin');
const fs = require('fs');
const { Parser } = require('json2csv');

//DEV
//const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

//PRO
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

async function exportCollectionsToCSV() {
  try {
    const collections = await db.listCollections();

    for (const collection of collections) {
      const snapshot = await collection.get();
      const data = [];

      snapshot.forEach(doc => {
        data.push({ id: doc.id, ...doc.data() });
      });

      if (data.length === 0) {
        console.log(`⚠️ Colección vacía: ${collection.id}`);
        continue;
      }

      const parser = new Parser();
      const csv = parser.parse(data);
      fs.writeFileSync(`${collection.id}.csv`, csv);

      console.log(`✅ Exportada colección "${collection.id}"`);
    }

    console.log('🎉 Exportación completa');
  } catch (error) {
    console.error('❌ Error exportando colecciones:', error);
  }
}

exportCollectionsToCSV();