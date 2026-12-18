// Copiar y pegar en la carpeta functions y ejecutar desde allí, para que coja la librería de firebase-admin del package.json
const admin = require('firebase-admin');
const path = require('path');

//PRO
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const db = admin.firestore();

// SET THIS TO FALSE TO ACTUALLY DELETE
const DRY_RUN = false; 

async function deleteRedirectClients() {
  try {
    console.log("Searching for clients with redirect == true...");
    const snapshot = await db.collection('clients').where('redirect', '==', true).get();

    if (snapshot.empty) {
      console.log('No matching documents found.');
      return;
    }

    console.log(`\nFound ${snapshot.size} documents matching redirect == true.`);
    console.log('---------------------------------------------------');
    console.log('Preview of clients to be deleted:');
    
    snapshot.docs.forEach(doc => {
        const data = doc.data();
        console.log(`ID: ${doc.id} | Name: ${data.name || 'N/A'} | Web: ${data.web || 'N/A'}`);
    });
    console.log('---------------------------------------------------');

    if (DRY_RUN) {
        console.log(`\n[DRY RUN] No documents were deleted. Change DRY_RUN to false in the script to execute deletion.`);
        return;
    }

    console.log(`\nProceeding to delete ${snapshot.size} documents...`);

    let deletedCount = 0;
    
    for (const doc of snapshot.docs) {
        // Double check just in case
        const data = doc.data();
        if (data.redirect === true) {
            await db.collection('clients').doc(doc.id).delete();
            console.log(`Deleted client ID: ${doc.id} (redirect: true)`);
            deletedCount++;
        } else {
            console.log(`Skipped client ID: ${doc.id} (redirect check failed locally)`);
        }
    }

    console.log(`Successfully deleted ${deletedCount} clients.`);

  } catch (error) {
    console.error('Error deleting clients:', error);
  }
}

deleteRedirectClients();
