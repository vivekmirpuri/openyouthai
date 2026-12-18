const admin = require("firebase-admin");
const { Pinecone } = require("@pinecone-database/pinecone");
const { getStorage } = require("firebase-admin/storage");
const { defineSecret, defineString } = require('firebase-functions/params');

// Define secrets and parameters (matching index.js pattern)
const PINECONE_AEA_API_KEY = defineSecret('PINECONE_AEA_API_KEY');
const pinecone_aea_index = defineString('PINECONE_AEA_INDEX');
const pinecone_aea_host = defineString('PINECONE_AEA_HOST');
const bucketName = defineString('STORAGE_BUCKET_NAME');

//DEV
//const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

//PRO
const path = require('path');
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  storageBucket: bucketName.value()
});

const firestore = admin.firestore();
const bucket = getStorage().bucket();

// Helper function to get Pinecone index (matching index.js pattern)
function getPineconeIndex() {
  const pc = new Pinecone({ apiKey: PINECONE_AEA_API_KEY.value() });

  const indexName = pinecone_aea_index.value();
  const host = pinecone_aea_host.value();

  return pc.index(indexName, host);
}

const pineconeIndex = getPineconeIndex();

// Poner la ID del cliente que queramos borrar TODOS los datos

async function deleteClientData(clientId = "PQosnDzKarp9MTDUcI4P") {
  try {
    // 1. Eliminar documento de "clients"
    await firestore.collection("clients").doc(clientId).delete();
    console.log(`Documento ${clientId} eliminado de "clients"`);

    // 2. Eliminar todos los documentos de "files"
    const filesSnapshot = await firestore.collection("files").where("client", "==", clientId).get();
    const deleteFilePromises = [];
    filesSnapshot.forEach(doc => {
      deleteFilePromises.push(doc.ref.delete());
    });
    await Promise.all(deleteFilePromises);
    console.log(`Eliminados ${deleteFilePromises.length} documentos de "files" con client == ${clientId}`);


    // 3. Eliminar carpeta en Storage
    const [files] = await bucket.getFiles({ prefix: `clients/${clientId}/` });
    await Promise.all(files.map(file => file.delete()));
    console.log(`Carpeta clients/${clientId}/ eliminada del Storage`);

    // 4. Eliminar vectores en Pinecone
    const namespace = "";
    const prefix = clientId;
    let paginationToken = undefined;
    let deleteCount = 0;

    do {
      const response = await pineconeIndex.namespace(namespace).listPaginated({
        prefix: prefix,
        limit: 100,
        ...(paginationToken && { paginationToken }),
      });

      const idsToDelete = response.vectors.map(v => v.id);
      paginationToken = response.pagination?.next;

      if (idsToDelete.length > 0) {
        await pineconeIndex.namespace(namespace).deleteMany(idsToDelete);
        deleteCount += idsToDelete.length;
        console.log(`Eliminados ${idsToDelete.length} vectores de Pinecone con prefijo ${prefix}`);
      }

    } while (paginationToken);

    console.log(`Total de vectores eliminados: ${deleteCount}`)

    console.log("Proceso completado.");

  } catch (error) {
    console.error("Error eliminando datos del cliente:", error);
  }
};

const clientIds = [
  "QhwTar8CbBmABqnT1yqx",
  "8oqOtn2rLCPfwyQE7sMe",
  "KOxW67lHPYiFxc3Inz4G",
  "9XjRi2kbI8XjmAyLQTRS",
];

(async () => {
  for (const clientId of clientIds) {
    console.log(`Eliminando datos para el cliente: ${clientId}`);
    await deleteClientData(clientId);
  }
})();