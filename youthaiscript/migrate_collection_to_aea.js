const fs = require("fs");
const path = require("path");
const admin = require("firebase-admin");

const SOURCE_SA = process.env.SOURCE_CREDENTIALS; // Service Account del proyecto ORIGEN 
const TARGET_SA = process.env.TARGET_CREDENTIALS; // Service Account del proyecto DESTINO
 // Colecciones a migrar
const COLLECTIONS = [
  "communities",
  "config",
  "educationLevel",
  "identifications",
  "interests",
  "interestsCategories", 
  "opportunities", 
  "vocacionalCards", 
  "vocacionalCategories"
];
const COPY_SUBCOLLECTIONS = false; // Cambia a true si quieres copiar subcolecciones

const sourceApp = admin.initializeApp(
  { credential: admin.credential.cert(JSON.parse(fs.readFileSync(SOURCE_SA, "utf-8"))) },
  "source"
);
const targetApp = admin.initializeApp(
  { credential: admin.credential.cert(JSON.parse(fs.readFileSync(TARGET_SA, "utf-8"))) },
  "target"
);
const sourceDb = admin.firestore(sourceApp);
const targetDb = admin.firestore(targetApp);

function remapValuesToTargetDB(value) {
  const f = admin.firestore;
  if (value instanceof f.DocumentReference) return targetDb.doc(value.path);
  if (value instanceof f.Timestamp) return value;
  if (value instanceof f.GeoPoint) return value;
  if (Buffer.isBuffer(value)) return value;
  if (Array.isArray(value)) return value.map(remapValuesToTargetDB);
  if (value && typeof value === "object") {
    const out = {};
    for (const [k, v] of Object.entries(value)) out[k] = remapValuesToTargetDB(v);
    return out;
  }
  return value;
}

async function copyDoc(srcRef) {
  const snap = await srcRef.get();
  if (!snap.exists) return;
  const data = remapValuesToTargetDB(snap.data());
  const destRef = targetDb.doc(srcRef.path);
  await destRef.set(data, { merge: false });

  if (!COPY_SUBCOLLECTIONS) return;
  const subs = await srcRef.listCollections();
  for (const sub of subs) await copyCollection(sub.path);
}

async function copyCollection(collectionPath) {
  console.log(`→ Copiando ${collectionPath}`);
  const qs = await sourceDb.collection(collectionPath).get();
  for (const doc of qs.docs) await copyDoc(doc.ref);
  console.log(`✓ ${collectionPath} copiada (${qs.size} docs)`);
}

(async () => {
  try {
    if (!COLLECTIONS.length) throw new Error("No hay colecciones para migrar.");
    for (const col of COLLECTIONS) await copyCollection(col);
    console.log("✅ Migración completada.");
  } catch (e) {
    console.error("❌ Error:", e.message);
    process.exit(1);
  } finally {
    await sourceApp.delete().catch(() => {});
    await targetApp.delete().catch(() => {});
  }
})();
