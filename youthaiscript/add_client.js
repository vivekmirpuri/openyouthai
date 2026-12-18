// Copiar y pegar en la carpeta functions y ejecutar desde allí, para que coja la librería de firebase-admin del package.json
const admin = require('firebase-admin');
const XLSX = require("xlsx");
const fs = require("fs");
// const { Pinecone } = require('@pinecone-database/pinecone'); // Not used


//PRO
const path = require('path');
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();
db.settings({ ignoreUndefinedProperties: true });

// Initialize Pinecone

const workbook = XLSX.readFile("clienteRedirigirDescripcion.xlsx");
const sheetName = workbook.SheetNames[0];
const worksheet = workbook.Sheets[sheetName];
const jsonData = XLSX.utils.sheet_to_json(worksheet);




async function addClient(row) {

  try {
    const newClient = {
      name: row.name || "",
      web: row.web || "",
      description: row.description || "",
      redirect: row.redirect !== undefined ? row.redirect : true, // Default to true if undefined
      blackList: [],
      includeList: [],
      metadataProvince: row.metadataProvince || "",
      metadataMunicipality : row.metadataMunicipality || "",
      metadataUse: row.metadataUse || "",
      metadataGeographicScope: "Provincia",
      metadataRegion: row.metadataRegion || "",
      metadataUserProfile: "Participante,Orientador",
      specificTags: row.metadataSpecificUse || "",
      generalTags: row.metadataGeneralUse ||""
    };
    
    if (!newClient.name && !newClient.web) {
        console.log("Skipping empty row.");
        return;
    }

    const docRef = await db.collection('clients').add(newClient);
    console.log(`Documento añadido con nombre ${newClient.name} y ID: ${docRef.id}`);
    return docRef.id;
  } catch (error) {
    console.error('Error al añadir cliente:', error);
    throw error;
  }
}

// Main execution
(async () => {
  for(const row of jsonData){ // FIXED: for...of instead of for...in
    await addClient(row);
  }
})();
