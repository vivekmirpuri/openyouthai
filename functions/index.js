// INFO: OpenAI API and assistant keys have been set as environment variables
const admin = require("firebase-admin");
const { FieldValue, FieldPath, Filter, Timestamp } = require('firebase-admin/firestore');
const { Storage } = require('@google-cloud/storage');
const { OpenAI } = require("openai");
const axios = require('axios');
const FormData = require('form-data');
const stream = require('stream');
const path = require('path');
const os = require('os');
const fs = require('fs');
const { v4: uuidv4 } = require('uuid');
const chromium = require('@sparticuz/chromium');
const { chromium: playwrightChromium } = require('playwright-extra');
const stealth = require('puppeteer-extra-plugin-stealth')();
playwrightChromium.use(stealth);
const { PlaywrightBlocker } = require('@cliqz/adblocker-playwright');
const fetch = require('cross-fetch');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentCreated, onDocumentUpdated, onDocumentWritten, onDocumentDeleted } = require('firebase-functions/v2/firestore');
const { onObjectFinalized } = require("firebase-functions/v2/storage");
const functions = require('firebase-functions/v1');
const https = require('https');
const qr = require('qrcode');
const crypto = require('crypto');
const { onRequest, onCall, HttpsError } = require('firebase-functions/v2/https');
const { getStorage } = require("firebase-admin/storage");
const { BigQuery } = require('@google-cloud/bigquery');
const bigquery = new BigQuery();
const { defineSecret, defineString } = require('firebase-functions/params');
const { Logging } = require('@google-cloud/logging');


// Definir API Keys en Secret Manager 
// Si queremos actualizarlas ejecutamos "firebase functions:secrets:set NOMBRE_DEL_SECRET" y luego nos pide el valor
const FALLBACK_API_KEY = defineSecret('FALLBACK_API_KEY');
const OPENAI_AEA_API_KEY = defineSecret('OPENAI_AEA_API_KEY');
const PINECONE_AEA_API_KEY = defineSecret('PINECONE_AEA_API_KEY');
const INFOJOBS_API_KEY = defineSecret('INFOJOBS_API_KEY');
const INFOJOBS_CLIENT_ID = defineSecret('INFOJOBS_CLIENT_ID');
const CHAT_MASTER_KEY = defineSecret('CHAT_MASTER_KEY');

// Parámetros Strings (no son Secrets, son públicos)
// Si queremos actualizarlos, se cambian en functions/.env.<id-del-proyecto> (ver functions/.env.example)
const pinecone_aea_index = defineString('PINECONE_AEA_INDEX');
const pinecone_aea_host = defineString('PINECONE_AEA_HOST');
const hosting_domain = defineString("HOSTING_DOMAIN");
const callback_fn_url = defineString("CALLBACK_FN_URL");
const continue_url = defineString("CONTINUE_URL");
const bucketName = defineString("STORAGE_BUCKET_NAME");

const { Pinecone } = require('@pinecone-database/pinecone');
const { user } = require("firebase-functions/v1/auth");
const {
  SHARE_TTL_MS: CHAT_SHARE_TTL_MS,
  isCrawler,
  renderChatShareHtml,
  renderUnavailableHtml,
  evaluateShareState,
} = require('./chatShare');
const {
  SEARCH_URL: INFOJOBS_SEARCH_URL,
  DETAIL_URL: INFOJOBS_DETAIL_URL,
  buildSearchParams,
  mapSearchResponse,
  mapDetail,
  authHeader: infojobsAuthHeader,
} = require('./infojobsSearch');
const shareOpportunity = require('./shareOpportunity');
const { activarYDarBienvenida, crearDocDeUsuario } = require('./welcome');
const orientacion = require('./orientacion');
const { esCorreoAeA } = require('./aea');

// Constantes 
const openaiModel = "gpt-4o-mini";
const embeddingModel = "text-embedding-3-large"; //Si cambiamos el modelo, cambiar dimensiones en el índice de Pinecone o en el getEmbeddingWithRetry para que coincidan
const chatTemperature = 0.4;
const orchestratorTemperature = 1.0;
const chatMaxCompletionTokens = 1000; // Preparado para cuando queramos empezar a usarlo
const orchestratorMaxCompletionTokens = 1000; // Preparado para cuando queramos empezar a usarlo
const topK = 20;
const chunkSize = 500;
const overlapSizeValue = 50;
const MAX_REQUEST_SIZE = 4 * 1024 * 1024;
const MINIMUM_SCORE = 0.5;
const BATCH_SIZE = 5;  // infojobs retrieval

//changed from functions.config().app?.admin_email || "youthAI@ayudaenaccion.org"; to process.env.APP_ADMIN_EMAIL || "youthAI@ayudaenaccion.org";
const APP_ADMIN_EMAIL = process.env.APP_ADMIN_EMAIL || "admin@example.org";
// Se usaba en resendVerificationEmail pero no estaba declarada: la segunda
// pulsacion de "Reenviar" lanzaba ReferenceError y el usuario veia "INTERNAL".
const RESEND_COOLDOWN_SECONDS = 60;

// TODO: Mejorar etiquetas
//          · Formación: Debe tener información sobre títulos y demás
const metadataUse = {
  "Orientación educativa": "Recursos y actividades destinados a guiar y apoyar a los estudiantes en su trayectoria académica, como elegir cursos, estrategias de estudio o conocer alternativas de formación. Incluye información sobre centros educativos",
  "Orientación vocacional": "Ayuda para identificar intereses, habilidades y valores personales, con el objetivo de elegir una opcion formativa o laboral que mejor se adapte a la persona",
  "Orientación laboral": "Apoyo para la búsqueda de empleo y desarrollo profesional, incluyendo asesoramiento sobre cómo mejorar el currículum, prepararse para entrevistas y definir objetivos de carrera.",
  "Empleo": "Recursos que facilitan la búsqueda activa de trabajo, como portales de empleo, ferias de trabajo, y programas de inserción laboral.",
  "Formación": "Recursos que facilitan la búsqueda de formaciones u ofrecen la formación en línea",
  "Emprendimiento": "Información y apoyo para aquellos interesados en iniciar un negocio propio, incluyendo capacitación en habilidades empresariales y acceso a recursos financieros o de asesoría.",
  "Becas y ayudas al estudio": "Información sobre becas, ayudas económicas y programas de financiamiento que faciliten el acceso y continuidad en la formación académica.",
  "Voluntariado": "Oportunidades y guías para participar en actividades de voluntariado, en áreas como el desarrollo comunitario, la ayuda humanitaria, y el apoyo social.",
  "Asesoramiento/intervención social": "Recursos de apoyo a personas en situación de vulnerabilidad, con orientación en temas de bienestar, acceso al recurso y servicios sociales.",
  "Saludo": "Cualquier mensaje que pueda ser interpretado como un saludo (en español), como por ejemplo 'Hola', 'Buenos días', '¿Cómo estás?'",
};

var lastFragmentTokensCount = 0;

admin.initializeApp();
const firestore = admin.firestore();

/** Firebase user of an HTTP request that sends "Authorization: Bearer <ID token>"; null if none. */
async function usuarioDeLaPeticion(req) {
  const m = /^Bearer (.+)$/.exec(req.get('authorization') || '');
  if (!m) return null;
  try { return await admin.auth().verifyIdToken(m[1]); } catch { return null; }
}


const storage = new Storage();

// Definir constantes en milisegundos
const MILLISECONDS_IN_A_SECOND = 1000;
const SECONDS_IN_A_MINUTE = 60;
const MINUTES_IN_AN_HOUR = 60;
const HOURS_IN_A_DAY = 24;
const DAYS_IN_A_WEEK = 7;
const DAYS_IN_A_YEAR = 365;
const DAYS_IN_A_MONTH = 30.44; // Aproximado (promedio de días en un mes)

// Día en milisegundos
const ONE_DAY_MS = MILLISECONDS_IN_A_SECOND * SECONDS_IN_A_MINUTE * MINUTES_IN_AN_HOUR * HOURS_IN_A_DAY;

// Semana en milisegundos
const ONE_WEEK_MS = ONE_DAY_MS * DAYS_IN_A_WEEK;

// Mes en milisegundos (aproximado)
const ONE_MONTH_MS = ONE_DAY_MS * DAYS_IN_A_MONTH;

// Año en milisegundos (aproximado)
const ONE_YEAR_MS = ONE_DAY_MS * DAYS_IN_A_YEAR;

// Agentes para simular navegaciones reales en el Scraping
const userAgents = [
  // Chrome (Windows)
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.6367.91 Safari/537.36',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:124.0) Gecko/20100101 Firefox/124.0',
  // Chrome (macOS)
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 13_6_1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/123.0.6312.86 Safari/537.36',
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 12_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15',
  // Chrome (Linux)
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.6367.78 Safari/537.36',
  // Firefox (Windows)
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:122.0) Gecko/20100101 Firefox/122.0',
  // Firefox (macOS)
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 13.4; rv:125.0) Gecko/20100101 Firefox/125.0',
];

exports.timeConstants = {
  ONE_DAY_MS,
  ONE_WEEK_MS,
  ONE_MONTH_MS,
  ONE_YEAR_MS
};

// Para llamar esta función, tiene que ser dentro de una Cloud que tenga declarado "secrets" porque si no la API Key no existe aun
function getPineconeIndex() {
  const pc = new Pinecone({ apiKey: PINECONE_AEA_API_KEY.value() });

  const indexName = pinecone_aea_index.value();
  const host = pinecone_aea_host.value();

  return pc.index(indexName, host);
}

exports.onUserStatusChange = functions.firestore
  .document("users/{userId}")
  .onUpdate(async (change, context) => {
    const newValue = change.after.data();
    const previousValue = change.before.data();
    const userId = context.params.userId;

    // Comprueba si el estado ha cambiado a "Suspended"
    if (newValue.status === "Suspended" && previousValue.status !== "Suspended") {
      try {
        await admin.auth().updateUser(userId, {
          disabled: true,
        });
        console.log(`Usuario con UID: ${userId} ha sido inhabilitado.`);
      } catch (error) {
        console.error("Error al inhabilitar el usuario:", error);
      }
    } else if (newValue.status !== "Suspended" && previousValue.status === "Suspended") {
      // Opcional: Si quieres rehabilitar al usuario cuando su estado deja de ser "Suspended"
      try {
        await admin.auth().updateUser(userId, {
          disabled: false,
        });
        console.log(`Usuario con UID: ${userId} ha sido rehabilitado.`);
      } catch (error) {
        console.error("Error al rehabilitar el usuario:", error);
      }
    }
  });

exports.onUserMarkedAsRemoved = onDocumentUpdated('users/{userId}', async (event) => {
  const before = event.data?.before?.data();
  const after = event.data?.after?.data();
  const userId = event.params.userId;

  if (!before || !after) return;

  const wasRemoved = !!before.removed;
  const isRemoved = !!after.removed;

  // Solo actuar si el campo `removed` cambió y ahora es true
  if (wasRemoved === isRemoved || isRemoved !== true) return;

  try {
    await admin.auth().deleteUser(userId);
    console.log("🗑️ Usuario eliminado en Auth:", userId);
  } catch (err) {
    console.log("🗑️❌ Error al eliminar en Auth:", userId, err.message);
  }
});

exports.onAuthUserDeleted = functions.auth.user().onDelete(async (user) => {
  try {
    const uid = user.uid;
    if (!uid) {
      console.log("❗ No se recibió UID en el evento de onUserDeleted");
      return;
    }

    const timestamp = Date.now().toString();
    const userRef = admin.firestore().doc(`users/${uid}`);
    // Sin doc no hay nada que anonimizar (p. ej. la cuenta de Microsoft que
    // no es de Ayuda en Acción): set con merge crearía uno «Anónimo».
    if (!(await userRef.get()).exists) return;

    // Lo que promete «Eliminar cuenta» (Mi perfil P-J06 / P-O03): fuera el
    // perfil, las conversaciones y las oportunidades guardadas. El doc queda
    // anónimo, solo con el rol y la fecha de alta para las estadísticas.
    const borrar = FieldValue.delete();
    await userRef.set(
      {
        name: "Anónimo",
        surnames: timestamp,
        email: `anonimo${timestamp}@youthai.com`,
        avatar: "",
        ...Object.fromEntries([
          "birthdate", "place", "provincia", "proyecto", "centroIds", "municipioId",
          "situacion", "situacionOtra", "objetivo", "objetivoOtro", "checkPlace",
          "equipoVeOportunidades", "avisosVistos", "qrImage",
        ].map((campo) => [campo, borrar])),
      },
      { merge: true }
    );
    const db = admin.firestore();
    const chats = await db.collection("chats").where("userId", "==", uid).get();
    await Promise.all([
      db.recursiveDelete(userRef.collection("opportunities")),
      db.recursiveDelete(userRef.collection("notas")),
      ...chats.docs.map((chat) => db.recursiveDelete(chat.ref)),
    ]);

    // 🧹 Borrar carpeta del Storage en users/uid si existiera
    const bucket = storage.bucket(bucketName.value());
    const prefix = `users/${uid}`;

    try {
      const [files] = await bucket.getFiles({ prefix });
      if (files.length > 0) {
        await bucket.deleteFiles({ prefix, force: true });
        console.log(`🗂️ Carpeta de Storage eliminada: ${prefix} (${files.length} archivos)`);
      } else {
        console.log(`🗂️ No había archivos en: ${prefix}`);
      }
    } catch (storageErr) {
      console.log("🗂️❌ Error eliminando carpeta de Storage:", prefix, storageErr.message || storageErr);
    }

    console.log("🧹 Usuario anonimizado en Firestore:", uid);
  } catch (err) {
    console.log("🧹❌ Error al anonimizar usuario en Firestore:", err?.message || err);
  }
}
);

exports.onUserDelete = functions.firestore
  .document("users/{userId}")
  .onDelete(async (snap, context) => {
    const userId = context.params.userId;
    console.log(`🗑️ Intentando eliminar al usuario ${userId} de Authentication.`);

    try {
      await admin.auth().deleteUser(userId);
      console.log(`✅ Usuario con UID: ${userId} ha sido eliminado correctamente.`);
    } catch (error) {
      console.error("Error al eliminar el usuario:", error);
    }
  });

exports.createClient = onDocumentCreated('clients/{clientId}', async (event) => {
  const clientId = event.params.clientId;
  await admin.firestore().doc(`clients/${clientId}`).set({
    id: clientId,
    language: "es",
    scrapping: false,
    processed: false,
    createdate: new Date(),
    agentImageUrl: "https://firebasestorage.googleapis.com/v0/b/youthaid-e7934.appspot.com/o/icon.png?alt=media&token=bf7fa33e-199f-4872-a87b-69ed6137b261" // Ya no existe
  }, { merge: true });
});


exports.createChat = onDocumentCreated('chats/{chatId}', async (event) => {
  const chatId = event.params.chatId;

  return admin.firestore().doc(`chats/${chatId}`).set({ id: chatId, createdate: new Date(), messages: [] }, { merge: true });
});

function hasValidCharacter(str) {
  const regex = /[a-zA-Z0-9]/;
  return regex.test(str);
}


/**
 * Lee una colección y devuelve un diccionario { idDoc: nombre }.
 */
async function fetchCatalogMap(db, collectionName) {
  const snap = await db.collection(collectionName).get();
  const map = {};
  snap.forEach(doc => {
    const data = doc.data();
    map[doc.id] = data?.name ?? data?.title ?? ""; // ajusta si tu campo se llama distinto
  });

  return map;
}

function calculateAge(birthdate) {
  if (!birthdate || typeof birthdate.toDate !== "function") return null;
  const b = birthdate.toDate();
  if (!b) return null;
  const now = new Date();
  let age = now.getFullYear() - b.getFullYear();
  const m = now.getMonth() - b.getMonth();
  if (m < 0 || (m === 0 && now.getDate() < b.getDate())) age--;
  return age;
}

const safeLower = s => (typeof s === "string" ? s.toLowerCase() : s);

// Están desactivados todos los datos recogidos en el Match profesional, sólo usamos los del Más sobre mí
async function generateUserProfileFromFirestore(user, db) {
  const parts = [];

  // Lee catálogos en paralelo
  const [
    allEducationalLevels,
    //allInterests,
    allOpportunities,
    //allIdentifications
  ] = await Promise.all([
    fetchCatalogMap(db, "educationLevel"),
    //fetchCatalogMap(db, "interests"),
    fetchCatalogMap(db, "opportunities"),
    //fetchCatalogMap(db, "identifications"),
  ]);

  const findNameById = (map, id) => (id && map[id]) ? map[id] : null;
  const idsToNames = (ids, map) =>
    (Array.isArray(ids) ? ids.map(id => findNameById(map, id)).filter(Boolean) : []);

  // Nombre y apellidos
  if (user?.name && user?.surnames) {
    parts.push(`Me llamo ${user.name} ${user.surnames}.`);
  } else if (user?.name) {
    parts.push(`Me llamo ${user.name}.`);
  }

  // Edad
  const age = calculateAge(user?.birthdate);
  if (typeof age === "number") {
    parts.push(`Tengo ${age} años.`);
  }

  // Nivel educativo y última formación
  if (user?.educationalLevel) {
    const levelName = findNameById(allEducationalLevels, user.educationalLevel);
    if (levelName) {
      parts.push(`Mi nivel de estudios es ${levelName}.`);
    } else {
      console.warn(`No se encontró el nivel educativo con ID: ${user?.educationalLevel}`);
    }
  }

  if (user?.lastEducation) {
    parts.push(`Mi última formación ha sido sobre ${user.lastEducation}.`);
  }

  // Discapacidad
  if (user?.disability) {
    const d = safeLower(user.disability);
    if (d !== "no") {
      parts.push(`Tengo una discapacidad reconocida como "${user.disability}".`);
    } else {
      parts.push("No tengo ninguna discapacidad reconocida.");
    }
  }

  // VocacionalCards seleccionadas
  /*if (Array.isArray(user?.vocacionalCards) && user.vocacionalCards.length) {
    const selected = user.vocacionalCards
      .filter(card => card?.selected === true)
      .map(card => safeLower(card?.tagName))
      .filter(Boolean);
    if (selected.length) {
      parts.push(`Soy una persona a la que le gusta ${selected.join(", ")}.`);
    }
  }*/

  // VocacionalCategories (ordenadas por %)
  /*if (Array.isArray(user?.vocacionalCategories) && user.vocacionalCategories.length) {
    const names = [...user.vocacionalCategories]
      .sort((a, b) => (b?.percentage ?? 0) - (a?.percentage ?? 0))
      .map(c => c?.category)
      .filter(Boolean);
    if (names.length) {
      parts.push(`Según mi perfil vocacional, mis áreas principales son: ${names.join(", ")}.`);
    }
  }*/

  // Identificaciones
  /*if (Array.isArray(user?.identifications) && user.identifications.length) {
    const found = idsToNames(user.identifications, allIdentifications);
    if (found.length) {
      parts.push(`Me identifico con colectivos como: ${found.join(", ")}.`);
    }
  }*/

  // Intereses
  /*if (Array.isArray(user?.interests) && user.interests.length) {
    const found = idsToNames(user.interests, allInterests);
    if (found.length) {
      parts.push(`Mis intereses personales incluyen: ${found.join(", ")}.`);
    }
  }*/

  // Oportunidades
  if (Array.isArray(user?.opportunities) && user.opportunities.length) {
    const found = idsToNames(user.opportunities, allOpportunities);
    if (found.length) {
      parts.push(`Estoy buscando oportunidades relacionadas con: ${found.join(", ")}.`);
    }
  }

  // Lugar de residencia (según tu versión actual lo añades siempre que exista)
  if (user?.place) {
    parts.push(
      `Por defecto, usa la información exclusivamente dentro de mi Comunidad Autónoma, ${user.place}, ` +
      `salvo que en la pregunta/cuestión final del usuario se mencione explícitamente otra localización.` //+
      //`Lo mismo para el resto de datos que no sean la ubicación.`
    );
  }

  if (!parts.length) {
    return "No hay información suficiente para generar un resumen del perfil.";
  }

  return parts.join(" ");
}

exports.updateChat = onDocumentUpdated({
  document: 'chats/{chatId}',
  secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY, CHAT_MASTER_KEY],
}, async (event) => {
  const configDoc = await admin.firestore().collection('config').doc('default').get();
  const config = configDoc.data();
  const chatId = event.params.chatId;
  const newMessages = event.data.after.data().messages;
  const previousMessages = event.data.before.data().messages ?? [];
  const userId = event.data.after.data().userId;

  const masterKey = CHAT_MASTER_KEY.value();
  const seed = `${masterKey}-${userId}`;

  const openai = new OpenAI({
    apiKey: OPENAI_AEA_API_KEY.value(),
    timeout: 120000,
  });
  const pc = new Pinecone({
    apiKey: PINECONE_AEA_API_KEY.value(),
  });
  const pineconeIndex = getPineconeIndex();

  const lastIdx = newMessages.length - 1;

  if (newMessages.length === (previousMessages.length + 1) && newMessages[lastIdx].role === "user") {
    newMessages[lastIdx] = {
      ...newMessages[lastIdx],
      date: new Date(),
    };

    const plainMessages = newMessages.map(msg => {
      // Deobfuscate user and assistant messages content
      if (msg.content) {
        return { ...msg, content: deobfuscate(seed, msg.content) };
      }
      return msg;
    });

    const userCreateChatDoc = await admin.firestore().collection('users').doc(userId).get();
    // Orchestrator
    var chatMessages = plainMessages.slice(-config.messagesToRetrieve).map((message) => ({ "role": message.role, "content": message.content }));
    chatMessages.push({ "role": "user", "content": config.orchestratorPrompt });
    const questionDate = new Date();

    var orchestratorSystemPrompt = config.orchestratorSystemPrompt;
    if (newMessages[lastIdx].customMode) {
      const studentId = event.data.after.data().studentId;
      const profileData = studentId
        ? (await admin.firestore().doc(`users/${studentId}`).get()).data()
        : userCreateChatDoc.data();
      const userProfile = await generateUserProfileFromFirestore(profileData, admin.firestore());
      orchestratorSystemPrompt += `\n\n`;
      orchestratorSystemPrompt += config.orchestratorSystemPromptCustomMode.replace('${userProfile}', userProfile);
    }

    console.log(`Orchestrator System Prompt: ${orchestratorSystemPrompt}`)
    const openaiResponsePre = await openai.chat.completions.create({
      model: config.openAiModel,
      service_tier: "priority",
      temperature: config.orchestratorTemperature,
      // max_completion_tokens: config.orchestratorMaxCompletionTokens,
      messages: [
        { "role": "system", "content": orchestratorSystemPrompt },
        ...chatMessages
      ],

    });
    console.log(`openaiResponsePre: ${JSON.stringify(openaiResponsePre, null, 2)}`);
    // TEMPORARY FIX: Remove quotes from the response, GET ONLY LAST 3 LETTERS OF KEY
    console.log("DEBUG: x function using API key:", OPENAI_AEA_API_KEY.value().slice(-4));

    const assistantResponsePre = openaiResponsePre.choices[0].message.content.trim().replace(/"/g, "");
    console.log(`Respuesta generada por OpenAI Prepregunta: ${assistantResponsePre}`);
    const orchestratorAnswerDate = new Date();
    var userMessageWithThread = assistantResponsePre || "";

    // Trazabilidad (E029): metadatos comunes de cada mensaje de asistente
    const traceBase = {
      configVersion: config.configVersionAsistente || null,
      // updateTime real de config/default: detecta bumps de version olvidados
      configUpdatedAt: configDoc.updateTime ? configDoc.updateTime.toMillis() : null,
      openAiModel: config.openAiModel,
      // TODO(pre-lanzamiento): ofuscar o dejar de registrar este campo — puede
      // contener el texto literal de la persona (solo grupo de evaluacion por ahora)
      userMessageWithThread,
      orchestratorResponseTimeMs: orchestratorAnswerDate - questionDate,
    };

    // Main Chat
    if (userMessageWithThread === "Saludo") {
      // TODO: En vez de llamar a la API para saludar, meter un array con varios saludos y un shuffle
      const openaiResponse = await openai.chat.completions.create({
        model: config.openAiModel,
        service_tier: "priority",
        temperature: config.greetingsTemperature,
        messages: [
          {
            "role": "user",
            "content": userMessageWithThread
          }
        ]
      });
      const assistantResponse = openaiResponse.choices[0].message.content.trim();
      const finalAnswerDate = new Date();

      newMessages.push({
        "content": obfuscate(seed, assistantResponse),
        "date": new Date(),
        "role": "assistant",
        "openAiUsage": openaiResponse.usage,
        "responseTimeMs": (finalAnswerDate - questionDate),
        ...traceBase,
        "answerRoute": "saludo",
        "retrievalDetails": null,
      });
      const data = event.data.after.data();
      const id = (data.studentId !== null && data.studentId !== undefined && data.studentId !== '')
        ? data.studentId
        : data.userId;
      const userDoc = await admin.firestore().collection('users').doc(id).get();


      // Información geográfica de CCAA removida del prompt
      return admin.firestore().doc(`chats/${chatId}`).set({ messages: newMessages }, { merge: true });
    } else {
      // Lógica de CCAA removida de los prompts


      // Añadir el diagnóstico vocacional aquí siempre que hagamos la query a Pinecone? 
      /*if (userDoc.data().vocacionalCategories) {

        console.log(`El usuario ha completado el diagnóstico vocacional.`)
        const vocacionalCategories = userDoc.data().vocacionalCategories;
        let vocacionalPrompt = `Soy una persona con los siguientes intereses vocacionales: `;
        for (const vocacion of vocacionalCategories) {
          vocacionalPrompt += `${vocacion.percentage}% ${vocacion.category}, `;
        }
        vocacionalPrompt = vocacionalPrompt.replace(/,(?!.*,)/, '.'); // Sustituye última coma por un punto
        userMessageWithThread = `${vocacionalPrompt} ${userMessageWithThread}`;
        console.log(`User message with thread: ${userMessageWithThread}`);
      }*/

      const embeddingResponse = await openai.embeddings.create({
        model: config.embeddingModel,
        input: userMessageWithThread,
      });
      console.log(`embeddingResponse: ${JSON.stringify(embeddingResponse, null, 2)}`);
      if (embeddingResponse.data && embeddingResponse.data.length > 0) {
        // Filtros geográficos de CCAA removidos de Pinecone

        const queryEmbedding = embeddingResponse.data[0].embedding;
        const searchResults = await pineconeIndex.query({
          vector: queryEmbedding,
          topK: config.topK,
          includeMetadata: true,
        });
        if (searchResults.matches.length === 0) {
          console.error('No se encontraron coincidencias en Pinecone.');
        }
        else {
          console.log(`[Pinecone] Máximo score encontrado: ${searchResults.matches[0].score}`);
        }

        searchResults.matches = searchResults.matches.filter((match) => match.score >= config.min_score);

        // Reranker
        const rerankingModel = config.rerankingModel;
        const query = userMessageWithThread;
        const documents = searchResults.matches.map((vector) => vector.metadata);
        const rerankOptions = {
          rankFields: ['text'],
          topN: config.topN,
          returnDocuments: true,
          /*parameters: {
            truncate: "END"
          },*/
        };

        let rerankedSearchResults;
        if (searchResults.matches.length != 0) {
          rerankedSearchResults = await pc.inference.rerank(
            rerankingModel,
            query,
            documents,
            rerankOptions
          );
          console.log(`[Reranker] Máximo score encontrado: ${rerankedSearchResults.data?.[0]?.score || 0}`);
          // rerankedSearchResults.data = rerankedSearchResults.data.filter((data) => data.score >= config.min_score);}
        }

        const context = rerankedSearchResults ?
          rerankedSearchResults.data.map((data) => data.document.text).join('\n') :
          searchResults.matches.map((match) => match.metadata.text).join('\n');


        console.log(`Contexto relevante encontrado: ${context}`);

        // Trazabilidad (E029): ids y scores del retrieval, sin textos (context
        // es derivable: chunks del reranker en su orden, concatenados).
        // ponytail: <2KB por mensaje dentro del doc de chat (limite 1MiB);
        // si topK sube mucho o los chats se alargan, mover a subcoleccion.
        const pineconeMatches = searchResults.matches.map((m) => ({ id: m.id, score: m.score }));
        const retrievalDetails = {
          pineconeMatches,
          rerankedMatches: rerankedSearchResults
            ? rerankedSearchResults.data.map((d) => ({ index: d.index, score: d.score }))
            : null,
          pineconeMatchCount: pineconeMatches.length,
          pineconeTopScore: pineconeMatches[0]?.score || 0,
        };

        let prompt = '';
        const answerRoute = hasValidCharacter(context) ? 'con_documentos' : 'sin_documentos';
        if (answerRoute === 'con_documentos') {
          prompt += config.chatPrompt.replace('${context}', context).replace('${userMessageWithThread}', userMessageWithThread)
          const redirectLinks = rerankedSearchResults ?
            rerankedSearchResults.data.map((data) => data.document.metadataLink) :
            searchResults.matches.map((match) => match.metadata.metadataLink);
          const filteredLinks = redirectLinks.filter(link => link);
          if (filteredLinks.length != 0) {
            const redirectLinksString = filteredLinks.join(', ');
            prompt += config.redirectPrompt.replace('${redirectLinksString}', redirectLinksString);
          }
        } else {
          prompt = config.noDataPrompt;
          admin.firestore().collection(`unresolvedQueries`).add({
            userId: userCreateChatDoc.id,
            chatId: chatId,
            context: context, // Va a estar siempre vacío en esta parte del código
            prompt: userMessageWithThread,
            userQuestion: plainMessages[plainMessages.length - 1].content,
            date: FieldValue.serverTimestamp(),
            score: searchResults.matches?.[0]?.score || 0,
            rerankerScore: rerankedSearchResults?.data?.[0]?.score || 0,
            configVersion: config.configVersionAsistente || null,
          });
        }

        const openaiResponse = await openai.chat.completions.create({
          model: config.openAiModel,
          service_tier: "priority",
          temperature: config.chatTemperature,
          // max_completion_tokens: chatMaxCompletionTokens,
          messages: [
            {
              "role": "system",
              "content": [
                {
                  "type": "text",
                  "text": prompt
                }
              ]
            }
          ]
        });
        console.log(`openaiResponse: ${JSON.stringify(openaiResponse, null, 2)}`);
        const assistantResponse = openaiResponse.choices[0].message.content.trim();
        console.log(`Respuesta generada por OpenAI: ${assistantResponse}`);
        const finalAnswerDate = new Date();

        newMessages.push({
          "content": obfuscate(seed, assistantResponse),
          "date": new Date(),
          "role": "assistant",
          "openAiUsage": openaiResponse.usage,
          "pineconeUsage": searchResults.usage,
          "responseTimeMs": (finalAnswerDate - questionDate),
          ...traceBase,
          "answerRoute": answerRoute,
          "retrievalDetails": retrievalDetails,
        });
        return admin.firestore().doc(`chats/${chatId}`).set({ messages: newMessages }, { merge: true });
      } else {
        console.error('No se encontraron embeddings en la respuesta de OpenAI.');
      }
    }
  }
});
/* TODO: Descomentar y revisar cuando empecemos a scrapear por frecuencia
exports.updateClientsJob = onSchedule(
  {
    schedule: 'every 24 hours',
  },
  async (event) => {
    const clientsRef = admin.firestore().collection('clients');
    const snapshot = await clientsRef.get();
    const currentTime = Timestamp.now().toMillis(); // Obtener el tiempo actual en milisegundos

      //     snapshot.forEach(async (doc) => {
      //       const clientData = doc.data();
      //       const lastScrapping = clientData.lastScraping.toMillis(); // Convertir a milisegundos
      //       const frequency = clientData.frequency; // Obtener el campo de frecuencia

      //       let interval = 0;

      //       // Establecer el intervalo dependiendo de la frecuencia
      //       switch (frequency) {
      //         case 'days':
      //           interval = ONE_DAY_MS;
      //           break;
      //         case 'weeks':
      //           interval = ONE_WEEK_MS;
      //           break;
      //         case 'months':
      //           interval = ONE_MONTH_MS;
      //           break;
      //         case 'years':
      //           interval = ONE_YEAR_MS;
      //           break;
      //         default:
      //           console.log(`Frecuencia desconocida para el cliente ${doc.id}`);
      //           return; // Salir si la frecuencia no es válida
      //       }

      //       // Comprobar si ha pasado el intervalo necesario
      //       if (lastScrapping + interval < currentTime) {
      //         let web = clientData.web;

      //         // Verificar si el campo "web" necesita modificación
      //         if (web.endsWith('/')) {
      //           web = web.slice(0, -1); // Eliminar el "/"
      //         } else {
      //           web = web + '/'; // Añadir el "/"
      //         }

      //         // Actualizar el documento con el nuevo valor de "web"
      //         await clientsRef.doc(doc.id).update({
      //           web: web,
      //         });

      //         console.log(`Client ${doc.id} actualizado el campo web: ${web}`);
      //       }
      //     });
      //   }
      // );
    }
  }
});
*/
/*
exports.onWebChange = onDocumentWritten(
  {
    memory: '8GiB',
    timeoutSeconds: 540,
    document: 'clients/{clientId}',

    // Limit concurrency and instances
    maxInstances: 1,
    concurrency: 1,
  },
  async (event) => {
    console.log('Ok');
    console.log('Iniciando función onWrite...');

    if (!event.data.after.exists) {
      console.log('Document does not exist after the change.');
      return null;
    }

    const dataBefore = event.data.before.data() || {};
    const dataAfter = event.data.after.data();

    const clientId = event.params.clientId;
    if (!clientId) {
      console.log('Client ID is missing in event params.');
      return null;
    }

    console.log('Client ID:', clientId);

    if (!dataAfter || !dataAfter.web) {
      console.log('No web attribute found, exiting function.');
      return null;
    }

    //  Guard against overlapping scrapes
    if (dataAfter.scrapping === true && dataBefore.scrapping === true) {
      console.log('Scrape already running — exiting.');
      return null;
    }

    // Obtiene redirect para saber si hay que redirigir a otra URL
    const redirect = dataAfter.redirect;
    if (redirect) {
      console.log('Redirect:', redirect);
      console.log('Description:', dataAfter.description);
      console.log('LastScrapping:', dataAfter.lastScraping);
      if ((dataAfter.description && /\w/.test(dataAfter.description)) && (dataAfter.lastScraping === null || dataAfter.lastScraping === undefined)) {
        console.log('Description found, creating text file.');
        const docRef = admin.firestore().collection('clients').doc(clientId);
        await docRef.update({
          scrapping: true
        });

        const filePath = `clients/${clientId}/documents/Link_${clientId}.txt`;
        const file = storage.bucket(bucketName.value()).file(filePath);

        try {
          // Guardar la descripción como un archivo txt en Storage
          await file.save(dataAfter.description);
          await docRef.update({
            scrapping: false,
            lastScraping: FieldValue.serverTimestamp(),
          });
          console.log(`Archivo Link_${clientId}.txt creado en ${filePath}.`);
        } catch (error) {
          console.error(`Error al guardar el archivo Link_${clientId}.txt: ${error.message}`);
        }
      } else {
        console.log('No description found, skipping file creation.');
      }

      return null;
    } else {
      console.log('No redirect found, continuing with web content processing.');
      // Obtiene la URL base y su hostname
      const baseUrl = dataAfter.web;
      console.log('Base URL:', baseUrl);

      // Get the Document Reference
      const docRef = admin.firestore().collection('clients').doc(clientId);

      // Mark as active before long-running logic
      await docRef.update({ scrapping: true });

      let visitedUrls = new Set();
      let pendingUrls = [];
      let allLinks = new Set();

      // Function to create an empty file if it doesn't exist
      async function createEmptyFileIfNotExists(path) {
        const fileName = path;
        const file = storage.bucket(bucketName.value()).file(fileName);

        const exists = await file.exists();
        if (!exists[0]) {
          console.log(`El archivo ${fileName} no existe. Creando archivo vacío.`);
          const emptyData = JSON.stringify([]);
          await file.save(emptyData);
          console.log(`Archivo vacío creado en ${fileName}.`);
        }
      }

      // Verify or create empty files if they don't exist
      await createEmptyFileIfNotExists(`clients/${clientId}/visitedUrls.json`);
      await createEmptyFileIfNotExists(`clients/${clientId}/pendingUrls.json`);
      await createEmptyFileIfNotExists(`clients/${clientId}/scrapedLinks.json`);

      if ((dataBefore.web !== dataAfter.web) || (!dataBefore.processed && dataAfter.processed)) {
        console.log('Web attribute has changed or processing started, resetting state.');
        pendingUrls = [baseUrl];
        await docRef.update({
          scrapping: true,
          scrapingNotificationSent: false,
          lastScraping: FieldValue.serverTimestamp(),
        });
      } else {
        console.log('Web attribute has not changed, continuing with current state.');

        if (dataAfter.visitedUrlsFile) {
          visitedUrls = new Set(await downloadFromStorage(dataAfter.visitedUrlsFile));
        } else {
          visitedUrls = new Set(); // Initialize if no file
        }

        if (dataAfter.pendingUrlsFile) {
          pendingUrls = await downloadFromStorage(dataAfter.pendingUrlsFile);
        } else {
          pendingUrls = []; // Initialize if no file
        }

        if (dataAfter.scrapedLinksFile) {
          allLinks = new Set(await downloadFromStorage(dataAfter.scrapedLinksFile));
        } else {
          allLinks = new Set(); // Initialize if no file
        }
      }

      const shardLimit = 1; // Limit the number of URLs processed in each execution
      const totalExecutionTime = 500000; // Total execution time in milliseconds
      const startTime = Date.now();

      let pendingUrlsPath = ''; // Ensure it's initialized

      // Function to retry scraping
      async function retry(fn, retries = 3) {
        for (let i = 0; i < retries; i++) {
          try {
            return await fn();
          } catch (error) {
            console.error(`Intento ${i + 1} fallido: ${error.message}`);
            if (i === retries - 1) throw error;
          }
        }
      }

      const scrapePage = async (page, currentUrl) => {
        console.log(`Scraping URL: ${currentUrl}`);
      
        if (visitedUrls.has(currentUrl)) {
          console.log(`URL ${currentUrl} ya ha sido visitada.`);
          return;
        }
      
        pendingUrls = pendingUrls.filter((url) => url !== currentUrl);
        visitedUrls.add(currentUrl);

        // si es media return 
        const fileExtensions = [
          '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx',
          '.jpg', '.jpeg', '.png', '.gif', '.webp', '.svg',
          '.zip', '.rar', '.7z', '.mp3', '.mp4', '.mov', '.avi'
        ];
        if (fileExtensions.some(ext => currentUrl.toLowerCase().endsWith(ext))) {
          console.log(`Skipping file URL: ${currentUrl}`);
          allLinks.add(currentUrl);
          return;
        }
        try {
          // Navega a la página con un tiempo de espera mayor
          await page.goto(currentUrl, { waitUntil: 'domcontentloaded', timeout: 30000 });      
          // Espera a que la red esté inactiva para asegurar que el contenido dinámico cargue
          //await page.waitForLoadState('networkidle');
      
          let links = [];

          const blockedDomains = [
            'autenticacion?',
            // '#', // La web del IGALPE tiene enlaces útiles con #
            'facebook.com',
            'instagram.com',
            'twitter.com',
            'linkedin.com',
            'youtube.com',
            'youtube.es',
            'docreader.readspeaker.com',
            'tel:',
            'mailto:',
            '.jpg',
          ];

          const blockedDomainsSelector = blockedDomains.map(domain => `:not([href*="${domain}"])`).join('');

          const aElements = await page.locator('body').locator(`a[href]${blockedDomainsSelector}`).all();

          for (const element of aElements) {
            //  Lower timeout per element
            let href = await element.getAttribute('href', { timeout: 2000 });
            if (href) {
              href = href.trim();
              
              // Comprobar si el href contiene las cadenas 'pdf', 'doc', o 'docx'
              const keywords = ['.pdf', '.doc', '.docx'];
              const containsKeyword = keywords.some(keyword => href.endsWith(keyword));

              if (!href.startsWith("http") && !href.startsWith("www.")) {
                if (href.startsWith("/")) {
                  href = href.substring(1);
                }
                // Añadir el enlace relativo al Dominio principal, porque hay veces que la web base scrapeada es un subdominio
                const parsedUrl = new URL(baseUrl);
                const baseDomain = `${parsedUrl.protocol}//${parsedUrl.hostname}/`; 
                href = `${baseDomain}${href}`;
              }  
              let hrefUrl;
              try {
                hrefUrl = new URL(href);
              } catch (error) {
                console.error(`Invalid URL: ${href}`);
                continue;
              }


              // Añadir el enlace si empieza con la baseUrl o contiene una de las palabras clave
              if (dataAfter.blackList && dataAfter.blackList.some(domain => href.includes(domain))) {
                console.log(`El enlace ${href} contiene un subdominio de la black list del cliente. `);

              } else if ((href.startsWith(baseUrl)  ) || containsKeyword || (dataAfter.includeList && dataAfter.includeList.some(domain => href.includes(domain)))) {
                  links.push(href);
                }
              }
          }
      
          console.log(`Total de enlaces encontrados en ${currentUrl}: ${links.length}`);
      
          // Procesa los enlaces encontrados
          links.forEach((link) => {
            if (!visitedUrls.has(link) && !pendingUrls.includes(link)) {
              console.log(`Añadiendo enlace a pendingUrls: ${link}`);
              allLinks.add(link);
              pendingUrls.push(link);
            }
          });
        } catch (error) {
          console.error(`Error al intentar scrape URL ${currentUrl}: ${error.message}`);
          pendingUrls = pendingUrls.filter((url) => url !== currentUrl);
        }
      };

      let processedCount = 0;
      let browser = null;
      let context = null;
      let page = null;

      try {
        //  Serverless-safe Chromium launch
        browser = await playwrightChromium.launch({
          executablePath: await chromium.executablePath(),
          headless: true,
          args: [
            ...chromium.args,
            '--no-sandbox',
            '--disable-setuid-sandbox',
            '--disable-dev-shm-usage',
            '--disable-gpu',
            '--no-zygote',
            '--disable-blink-features=AutomationControlled',
          ],
        });

        context = await browser.newContext({  
          viewport: { width: 1280, height: 800 },
          locale: 'es-ES',
          userAgent: userAgents[Math.floor(Math.random() * userAgents.length)],
        });

        // Block heavy resources globally (images/media/fonts)
        await context.route('**//*', (route) => {
const type = route.request().resourceType();
if (type === 'image' || type === 'media' || type === 'font') return route.abort();
return route.continue();
});
 
page = await context.newPage();
page.setDefaultNavigationTimeout(30000);
page.setDefaultTimeout(8000);

await page.setExtraHTTPHeaders({ 'accept-language': 'es-ES,es;q=0.9' });

while (pendingUrls.length > 0 && processedCount < shardLimit) {
const urlToProcess = pendingUrls.shift();
console.log(`Procesando URL pendiente: ${urlToProcess}`);

// Retry in case of error
await retry(() => scrapePage(page, urlToProcess));
processedCount++;
console.log(`URLs procesadas hasta ahora: ${processedCount}`);

// batch save
console.log(`Saving crawler state after ${processedCount} URLs...`);
const visitedUrlsPath = await saveToStorage(clientId, Array.from(visitedUrls), 'visitedUrls');
pendingUrlsPath = await saveToStorage(clientId, pendingUrls, 'pendingUrls');
const scrapedLinksPath = await saveToStorage(clientId, Array.from(allLinks), 'scrapedLinks');
 
await docRef.update({
visitedUrlsFile: visitedUrlsPath,
pendingUrlsFile: pendingUrlsPath,
scrapedLinksFile: scrapedLinksPath,
});
 

// Check if total execution time exceeded
if (Date.now() - startTime > totalExecutionTime) {
console.log('Tiempo máximo de ejecución alcanzado, reprogramando función...');
break;
}
}

} catch (error) {
console.error(`Error al lanzar Playwright o procesar URLs: ${error.message}`);
} finally {
//  Robust cleanup
try { if (page) await page.close({ runBeforeUnload: false }); } catch (e) {
console.error('Error closing page:', e?.message || e);
}
try { if (context) await context.close(); } catch (e) {
console.error('Error closing context:', e?.message || e);
}
try { if (browser) await browser.close(); } catch (e) {
console.error('Error closing browser:', e?.message || e);
}
}

if (pendingUrls.length > 0) {
// pendingUrlsPath is already initialized
await docRef.update({
pendingUrlsFile: pendingUrlsPath,
scrapping: true,
lastScraping: FieldValue.serverTimestamp(),
});
console.log('Hay URLs pendientes, actualizando Firestore para reprogramar.');
} else {
await docRef.update({
scrapping: false,
});
console.log('No hay URLs pendientes. Scraping finalizado.');
}
}
return null;
}
); */






exports.onWebChange = onDocumentWritten(
  {
    memory: '8GiB',
    timeoutSeconds: 540,
    document: 'clients/{clientId}',
    maxInstances: 1,
    concurrency: 1,
  },
  async (event) => {
    console.log('Ok');
    console.log('Iniciando función onWrite...');

    if (!event.data.after.exists) {
      console.log('Document does not exist after the change.');
      return null;
    }

    const dataBefore = event.data.before.data() || {};
    const dataAfter = event.data.after.data();

    const clientId = event.params.clientId;
    if (!clientId) {
      console.log('Client ID is missing in event params.');
      return null;
    }

    console.log('Client ID:', clientId);

    if (!dataAfter || !dataAfter.web) {
      console.log('No web attribute found, exiting function.');
      return null;
    }

    // Obtiene redirect para saber si hay que redirigir a otra URL
    const redirect = dataAfter.redirect;
    if (redirect) {
      console.log('Redirect:', redirect);
      console.log('Description:', dataAfter.description);
      console.log('LastScrapping:', dataAfter.lastScraping);
      if ((dataAfter.description && /\w/.test(dataAfter.description)) && (dataAfter.lastScraping === null || dataAfter.lastScraping === undefined)) {
        console.log('Description found, creating text file.');
        const docRef = admin.firestore().collection('clients').doc(clientId);
        await docRef.update({
          scrapping: true
        });

        const filePath = `clients/${clientId}/documents/Link_${clientId}.txt`;
        const file = storage.bucket(bucketName.value()).file(filePath);

        try {
          // Guardar la descripción como un archivo txt en Storage
          await file.save(dataAfter.description);
          await docRef.update({
            scrapping: false,
            // scrapingCompletedAt: FieldValue.serverTimestamp(),
            scrapingNotificationSent: false,
            lastScraping: FieldValue.serverTimestamp(),
          });
          console.log(`Archivo Link_${clientId}.txt creado en ${filePath}.`);
        } catch (error) {
          console.error(`Error al guardar el archivo Link_${clientId}.txt: ${error.message}`);

        }
      } else {
        console.log('No description found, skipping file creation.');
      }

      return null;
    } else {
      console.log('No redirect found, continuing with web content processing.');
      // Obtiene la URL base y su hostname
      const baseUrl = dataAfter.web;
      console.log('Base URL:', baseUrl);

      // Get the Document Reference
      const docRef = admin.firestore().collection('clients').doc(clientId);

      let visitedUrls = new Set();
      let pendingUrls = [];
      let allLinks = new Set();

      // Function to create an empty file if it doesn't exist
      async function createEmptyFileIfNotExists(path) {
        const fileName = path;
        const file = storage.bucket(bucketName.value()).file(fileName);

        const exists = await file.exists();
        if (!exists[0]) {
          console.log(`El archivo ${fileName} no existe. Creando archivo vacío.`);
          const emptyData = JSON.stringify([baseUrl]);
          await file.save(emptyData);
          console.log(`Archivo vacío creado en ${fileName}.`);
        }
      }

      // Verify or create empty files if they don't exist
      await createEmptyFileIfNotExists(`clients/${clientId}/visitedUrls.json`);
      await createEmptyFileIfNotExists(`clients/${clientId}/pendingUrls.json`);
      await createEmptyFileIfNotExists(`clients/${clientId}/scrapedLinks.json`);

      if ((dataBefore.web !== dataAfter.web) || (!dataBefore.processed && dataAfter.processed)) {
        console.log('Web attribute has changed or processing started, resetting state.');
        pendingUrls = [baseUrl];
        await docRef.update({
          scrapping: true,
          scrapingNotificationSent: false,
          lastScraping: FieldValue.serverTimestamp(),
        });
      } else {
        console.log('Web attribute has not changed, continuing with current state.');

        if (dataAfter.visitedUrlsFile) {
          visitedUrls = new Set(await downloadFromStorage(dataAfter.visitedUrlsFile));
        } else {
          visitedUrls = new Set(); // Initialize if no file
        }

        if (dataAfter.pendingUrlsFile) {
          pendingUrls = await downloadFromStorage(dataAfter.pendingUrlsFile);
        } else {
          pendingUrls = []; // Initialize if no file
        }

        if (dataAfter.scrapedLinksFile) {
          allLinks = new Set(await downloadFromStorage(dataAfter.scrapedLinksFile));
        } else {
          allLinks = new Set(); // Initialize if no file
        }
      }

      const shardLimit = 1; // Limit the number of URLs processed in each execution
      const totalExecutionTime = 500000; // Total execution time in milliseconds
      const startTime = Date.now();

      let pendingUrlsPath = ''; // Ensure it's initialized

      // Function to retry scraping
      async function retry(fn, retries = 3) {
        for (let i = 0; i < retries; i++) {
          try {
            return await fn();
          } catch (error) {
            console.error(`Intento ${i + 1} fallido: ${error.message}`);
            if (i === retries - 1) throw error;
          }
        }
      }

      const scrapePage = async (page, currentUrl) => {
        console.log(`Scraping URL: ${currentUrl}`);

        if (visitedUrls.has(currentUrl)) {
          console.log(`URL ${currentUrl} ya ha sido visitada.`);
          return;
        }

        pendingUrls = pendingUrls.filter((url) => url !== currentUrl);
        visitedUrls.add(currentUrl);
        allLinks.add(currentUrl);

        // TODO: Creo que si aquí añadimos lógica para que si es ".pdf" o cualquier media haga un return ahorarríamos mucho

        // si es media return 
        const fileExtensions = [
          '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx',
          '.jpg', '.jpeg', '.png', '.gif', '.webp', '.svg',
          '.zip', '.rar', '.7z', '.mp3', '.mp4', '.mov', '.avi'
        ];
        if (fileExtensions.some(ext => currentUrl.toLowerCase().endsWith(ext))) {
          console.log(`Skipping file URL: ${currentUrl}`);
          allLinks.add(currentUrl);
          return;
        }
        try {
          // Bloquea recursos no esenciales (como imágenes) para acelerar la carga
          await page.route('**/*.{png,jpg,jpeg,gif,webp,svg,woff,woff2,ttf,css}', (route) => route.abort());

          // Navega a la página con un tiempo de espera mayor
          await page.goto(currentUrl, { timeout: 60000, waitUntil: 'domcontentloaded' });
          // Pequeño colchón opcional
          await page.waitForTimeout(1000);
          // Espera a que exista contenido real
          await page.waitForSelector('body *', { timeout: 10000 }).catch(() => {
            console.log('⚠️ No apareció ningún nodo dentro de body, continúo igualmente');
          });

          let links = [];

          const blockedDomains = [
            'autenticacion?',
            '#', // La web del IGAPE tiene enlaces útiles con #
            'facebook.com',
            'instagram.com',
            'twitter.com',
            'linkedin.com',
            'youtube.com',
            'youtube.es',
            'docreader.readspeaker.com',
            'tel:',
            'mailto:',
            '.jpg',
          ];

          const blockedDomainsSelector = blockedDomains.map(domain => `:not([href*="${domain}"])`).join('');

          const aElements = await page.locator('body').locator(`a[href]${blockedDomainsSelector}`).all();

          for (const element of aElements) {
            let href = await element.getAttribute('href', { timeout: 60000 });  // Aumentar timeout para getAttribute
            if (href) {
              href = href.trim();
              // 👇 Esto resuelve relativos usando baseUrl
              let hrefUrl;
              try {
                hrefUrl = new URL(href, currentUrl || baseUrl);
              } catch (error) {
                console.error(`Invalid URL: ${href}`);
                continue;
              }

              href = hrefUrl.href;

              // Comprobar si el href contiene las cadenas 'pdf', 'doc', o 'docx'
              const keywords = ['.pdf', '.doc', '.docx'];
              const containsKeyword = keywords.some(keyword => href.endsWith(keyword));

              // Añadir el enlace si empieza con la baseUrl o contiene una de las palabras clave
              if (dataAfter.blackList && dataAfter.blackList.some(domain => href.includes(domain))) {
                console.log(`El enlace ${href} contiene un subdominio de la black list del cliente. `);

              } else if ((href.startsWith(baseUrl)) || containsKeyword || (dataAfter.includeList && dataAfter.includeList.some(domain => href.includes(domain)))) {
                links.push(href);
              }
            }
          }

          console.log(`Total de enlaces encontrados en ${currentUrl}: ${links.length}`);

          // Procesa los enlaces encontrados
          links.forEach((link) => {
            if (!visitedUrls.has(link) && !pendingUrls.includes(link)) {
              console.log(`Añadiendo enlace a pendingUrls: ${link}`);
              allLinks.add(link);
              pendingUrls.push(link);
            }
          });
        } catch (error) {
          console.error(`Error al intentar scrape URL ${currentUrl}: ${error.message}`);
          pendingUrls = pendingUrls.filter((url) => url !== currentUrl);
        }
      };

      let processedCount = 0;
      let browser = null;
      let context = null;
      let page = null;


      browser = await playwrightChromium.launch({
        executablePath: await chromium.executablePath(),
        args: [
          ...chromium.args,
          '--no-sandbox',
          '--disable-setuid-sandbox',
          '--disable-dev-shm-usage',
          '--disable-gpu',
          '--no-zygote',
          '--disable-blink-features=AutomationControlled',
        ],
        headless: true,
        // devtools: true,
      }); try {


        context = await browser.newContext({
          viewport: { width: 1280, height: 800 },
          locale: 'es-ES',
          userAgent: userAgents[Math.floor(Math.random() * userAgents.length)],
          // args: ['--disable-blink-features=AutomationControlled']
        });

        page = await context.newPage({
          timeout: 60000, // Increase default timeout to 60 seconds
        });

        await page.setExtraHTTPHeaders({
          'accept-language': 'es-ES,es;q=0.9',
        });

        while (pendingUrls.length > 0 && processedCount < shardLimit) {
          const urlToProcess = pendingUrls.shift();
          console.log(`Procesando URL pendiente: ${urlToProcess}`);

          // Retry in case of error
          await retry(() => scrapePage(page, urlToProcess));

          processedCount++;
          console.log(`URLs procesadas hasta ahora: ${processedCount}`);

          // Save the state after processing each URL
          const visitedUrlsPath = await saveToStorage(clientId, Array.from(visitedUrls), 'visitedUrls');
          pendingUrlsPath = await saveToStorage(clientId, pendingUrls, 'pendingUrls');
          const scrapedLinksPath = await saveToStorage(clientId, Array.from(allLinks), 'scrapedLinks');

          await docRef.update({
            visitedUrlsFile: visitedUrlsPath,
            pendingUrlsFile: pendingUrlsPath,
            scrapedLinksFile: scrapedLinksPath,
          });

          // Check if total execution time exceeded
          if (Date.now() - startTime > totalExecutionTime) {
            console.log('Tiempo máximo de ejecución alcanzado, reprogramando función...');
            break;
          }
        }

      } catch (error) {
        console.error(`Error al lanzar Playwright o procesar URLs: ${error.message}`);
      } finally {
        try {
          if (page) await page.close({ runBeforeUnload: false });
        } catch (e) {
          console.error('Error closing page:', e?.message || e);
        }
        try {
          if (context) await context.close();
        } catch (e) {
          console.error('Error closing context:', e?.message || e);
        }
        try {
          if (browser) await browser.close();
          console.log('Browser cerrado correctamente');
        } catch (e) {
          console.error('Error closing browser:', e?.message || e);
        }
      }

      if (pendingUrls.length > 0) {
        // pendingUrlsPath is already initialized
        await docRef.update({
          pendingUrlsFile: pendingUrlsPath,
          scrapping: true,
          lastScraping: FieldValue.serverTimestamp(),
        });
        console.log('Hay URLs pendientes, actualizando Firestore para reprogramar.');
      } else {
        if (dataAfter.scrapingNotificationSent === true) {
          console.log('Notification sent, skipping reset of scrapingNotificationSent and log.');
        } else {
          await docRef.update({
            scrapping: false,
            scrapingNotificationSent: false,
          });
          console.log('No hay URLs pendientes. Scraping finalizado.');
        }
      }
    }
    return null;
  }
);

const saveToStorage = async (clientId, data, fileName) => {
  const filePath = `clients/${clientId}/${fileName}.json`;
  const file = storage.bucket(bucketName.value()).file(filePath);

  await file.save(JSON.stringify(data), {
    contentType: 'application/json',
  });
  return filePath;
};

const downloadFromStorage = async (filePath) => {
  const file = storage.bucket(bucketName.value()).file(filePath);
  const [contents] = await file.download();
  return JSON.parse(contents.toString());
};

// Function to clean up stale processing locks
const cleanupStaleLocks = async (clientId) => {
  try {
    const docRef = admin.firestore().collection('clients').doc(clientId);
    const clientDoc = await docRef.get();

    if (!clientDoc.exists) return;

    const clientData = clientDoc.data();
    const locks = clientData.processingLocks || {};
    const now = new Date();
    const staleLocks = {};
    let hasStaleLocks = false;

    // Check for locks older than 10 minutes
    for (const [lockKey, lockTime] of Object.entries(locks)) {
      if (lockTime && lockTime.toDate) {
        const lockAge = now - lockTime.toDate();
        if (lockAge > 10 * 60 * 1000) { // 10 minutes
          staleLocks[lockKey] = FieldValue.delete();
          hasStaleLocks = true;
          console.log(`Cleaning up stale lock: ${lockKey} (age: ${Math.round(lockAge / 1000)}s)`);
        }
      }
    }

    if (hasStaleLocks) {
      await docRef.update(staleLocks);
      console.log(`Cleaned up ${Object.keys(staleLocks).length} stale locks for client ${clientId}`);
    }
  } catch (error) {
    console.error(`Error cleaning up stale locks for client ${clientId}:`, error);
  }
};

exports.createUrlFilesFromClient = onDocumentUpdated(
  {
    memory: '256MiB',
    timeoutSeconds: 540,
    document: 'clients/{clientId}',
    secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY],
  },
  async (event) => {

    console.log('Function triggered: Checking for scrapping field change.');

    const beforeData = event.data.before.data();
    const afterData = event.data.after.data();

    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
      timeout: 120000,
    });
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();

    // Verificar si el campo scrapping cambió de true a false
    console.log(`Before scrapping: ${beforeData.scrapping}, After scrapping: ${afterData.scrapping}`);
    if (beforeData.scrapping === true && afterData.scrapping === false) {
      const clientId = event.params.clientId;
      console.log(`Client ID: ${clientId}`);
      const bucket = storage.bucket(bucketName.value());
      if (afterData.redirect) {
        await admin.firestore().doc(`files/${clientId}_Link_${clientId}`).set({
          id: `${clientId}_Link_${clientId}`,
          type: 'url', // TODO: Quitar esto
          client: clientId,
          url: afterData.web,
          link: afterData.web,
          filePath: `clients/${clientId}/documents/Link_${clientId}.txt`,
        });

        console.log(`Processed content from ${afterData.web} for client ${clientId}`);
        const filePath = `clients/${clientId}/documents/Link_${clientId}.txt`;

        const clientDoc = await admin.firestore().doc(`clients/${clientId}`).get();
        const clientData = clientDoc.exists ? clientDoc.data() : null;

        console.log(`Client ${clientData}`);

        try {
          const textFragments = await splitTextIntoFragments(filePath);

          // Vectorizar los fragmentos y almacenarlos en Pinecone
          const handleRedirect = (redirect) => {
            return redirect === undefined || redirect === null ? false : redirect;
          };

          await vectorizeAndStoreFragments(pineconeIndex, openai, textFragments, filePath, `${clientId}_Link_${clientId}`, clientData, handleRedirect(clientData.redirect) ? clientData.web : "");

          console.log(`Vectorization completed for file: ${clientId}_Link_${clientId}`);
        } catch (error) {
          console.error('Error processing file:', error);
        }
        return null;
      } else {
        console.log('Scrapping field changed from true to false.');

        // Ruta del archivo en Cloud Storage
        const filePath = `clients/${clientId}/scrapedLinks.json`;
        const file = bucket.file(filePath);

        try {
          // Descarga el contenido del archivo JSON
          console.log(`Attempting to download file from path: ${filePath}`);
          const [data] = await file.download();
          console.log('File downloaded successfully.');
          const linksData = JSON.parse(data.toString());
          console.log('File parsed as JSON successfully.');

          // Cargar p-limit dinámicamente
          const { default: pLimit } = await import('p-limit');

          // Limita la concurrencia a 5 promesas simultáneas
          const limit = pLimit(5);

          // Accede al array de links y procesa cada uno con limitación de concurrencia
          if (Array.isArray(linksData)) {
            console.log('Links array found:');
            const processingPromises = linksData.map((link, index) =>
              limit(async () => {
                const safeLink = link.replace(/\//g, '_'); // Reemplaza '/' por '_'

                // Actualiza el campo en el documento de clientes
                await admin.firestore().doc(`files/${clientId}_Link_${safeLink}`).set({
                  id: `${clientId}_Link_${safeLink}`,
                  type: 'url', // TODO: Quitar esto
                  client: clientId,
                  url: link,
                });

                console.log(`Processed content from ${link} for client ${clientId}`);
              })
            );

            // Espera a que todas las promesas sean resueltas
            await Promise.all(processingPromises);
          } else {
            console.log('El archivo JSON no contiene un array de links');
          }
        } catch (error) {
          console.error('Error accediendo al archivo:', error);
        }
      }

    }
  });

exports.createFile = onDocumentCreated(
  {
    memory: '4GiB',
    timeoutSeconds: 540,
    maxInstances: 10,
    concurrency: 1,
    document: 'files/{id}',
  },
  async (event) => {
    const fileId = event.params.id;
    const fileData = event.data;

    console.log('File Data:', fileData);

    const clientId = fileData.data()?.client;
    const url = fileData.data()?.url;
    const redirect = fileData.data()?.redirect;
    console.log('File clientId:', clientId);
    console.log('File url:', url);
    console.log('File redirect:', redirect);

    if (!clientId || !url || redirect) {
      console.log(`Missing client ID or URL in file: ${fileId}`);
      return null;
    }

    const safeLink = url.replace(/\//g, '_'); // Reemplaza '/' por '_'
    const fileExtension = path.extname(url).toLowerCase();

    try {
      const httpsAgent = new https.Agent({ rejectUnauthorized: false });
      const response = await axios.get(url, { responseType: 'arraybuffer', timeout: 300 * 1000, httpsAgent });

      const contentType = (response.headers['content-type'] || '').toLowerCase();
      console.log('Content-Type:', contentType);

      // Analizamos la ruta completa
      const urlObj = new URL(url);
      const pathname = decodeURIComponent(urlObj.pathname).toLowerCase();

      // Detectar PDF por múltiples métodos
      const isPdfByContentType = contentType.startsWith('application/pdf');
      const isPdfByPathname = pathname.includes('.pdf');
      const fileExtension = path.extname(pathname).toLowerCase();
      const isPdfByExtension = fileExtension === '.pdf';

      if (isPdfByContentType || isPdfByPathname || isPdfByExtension) {
        const fileBuffer = response.data;
        // Evitar doble .pdf
        const safeLinkWithExt = safeLink.toLowerCase().endsWith('.pdf')
          ? safeLink
          : `${safeLink}.pdf`;

        const uniquePath = `clients/${clientId}/documents/Link_${safeLinkWithExt}`;

        // Guarda el archivo PDF en Firebase Storage
        const file = storage.bucket(bucketName.value()).file(uniquePath);
        await file.save(fileBuffer, {
          metadata: { contentType: 'application/pdf' }
        });

        // Actualiza el documento en Firestore con la ruta del archivo
        await admin.firestore().doc(`files/${clientId}_Link_${safeLink}`).set({
          filePath: uniquePath,
        }, { merge: true });

        console.log(`✅ PDF guardado en ${uniquePath} para el cliente ${clientId}`);
        return;
      }
    } catch (error) {
      console.error(`Error descargando o procesando el archivo para ${fileId}: `, error);
      const retryCount = fileData.data()?.retry || 0;

      if (error.code && error.code === "ECONNRESET" && retryCount < 3) {
        const newRetryCount = retryCount + 1;
        await admin.firestore().collection('files').add({
          client: fileData.data()?.client,
          type: fileData.data()?.type, // TODO: Quitar esto
          url: fileData.data()?.url,
          retry: newRetryCount
        });
        console.log(`Reintento número ${newRetryCount} para crear el archivo con url: ${url}`);

        await admin.firestore().doc(`files/${fileId}`).delete();
        console.log(`Archivo con ID ${fileId} eliminado.`);
        return;
      } else if (error.code && error.code === "ECONNRESET" && retryCount >= 3) {
        console.log(`Se alcanzó el límite máximo de reintentos para el archivo con ID: ${fileId}`);
      } else {
        console.error(`❌ Error ${error.code} en createFile para ${url}, intentando procesar el texto directamente`, error);
      }
    }

    // Es un enlace web normal, procesa el contenido como antes
    const uniquePath = `clients/${clientId}/documents/Link_${safeLink}.txt`;
    try {
      await processWebContentToTxt(url, uniquePath, clientId);
      await admin.firestore().doc(`files/${clientId}_Link_${safeLink}`).set({
        filePath: uniquePath,
      }, { merge: true });
      console.log(`✅ Contenido web procesado y guardado en ${uniquePath}`);
    } catch (error) {
      console.error(`❌ Error en processWebContentToTxt para ${url}:`, error);
    }

    return null;
  }
);

exports.vectorizeFileForPinecone = onDocumentUpdated(
  {
    memory: '4GiB',
    timeoutSeconds: 540,
    document: 'files/{fileId}',
    secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY],
  },
  async (event) => {
    const fileId = event.params.fileId;
    const beforeData = event.data.before.data();
    const afterData = event.data.after.data();

    const beforeUniquePath = beforeData.filePath;
    const afterUniquePath = afterData.filePath;

    const clientDoc = await admin.firestore().doc(`clients/${afterData.client}`).get();
    const clientData = clientDoc.exists ? clientDoc.data() : null;

    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
      timeout: 120000,
    });
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();

    console.log(`beforeUniquePath: ${beforeUniquePath}`);
    console.log(`afterUniquePath: ${afterUniquePath}`);
    if (beforeUniquePath !== afterUniquePath) {
      console.log(`Iniciando vectorización de archivo para Pinecone`);
      // Obtener el path del archivo desde Firestore
      const filePath = afterData.filePath;

      try {
        const textFragments = await splitTextIntoFragments(filePath);
        console.log(`Archivo dividido en ${textFragments.length} fragmentos`);

        // Vectorizar los fragmentos y almacenarlos en Pinecone
        const handleRedirect = (redirect) => {
          return redirect === undefined || redirect === null ? false : redirect;
        };

        await vectorizeAndStoreFragments(pineconeIndex, openai, textFragments, filePath, fileId, clientData, handleRedirect(clientData.redirect) ? clientData.web : "");

        console.log(`Vectorization completed for file: ${fileId}`);
      } catch (error) {
        console.error('Error processing file:', error);
      }
    }

    return null;
  });

async function splitTextIntoFragments(filePath) {
  var tokenizer = require('./tokenizer');
  tokenizer.rule('newline', /^\n/);
  tokenizer.rule('whitespace', /^\s+/);
  tokenizer.rule('word', /^[^\s]+/);

  var chunks = [];
  const tempFilePath = `/tmp/${path.basename(filePath)}`; // Ruta temporal para guardar el archivo PDF

  // Descarga el archivo PDF desde Cloud Storage al sistema de archivos local temporal
  await storage.bucket(bucketName.value()).file(filePath).download({ destination: tempFilePath });

  const tokens = await tokenizer.processFile(tempFilePath);
  //var wordTokens = tokens.filter(token => token.type === 'word');
  var tokenValues = tokens.map(token => token.value);
  // Dividir en cadenas con chunkSize y overlapSize
  for (let i = 0; i < tokenValues.length; i += (chunkSize - overlapSizeValue)) {
    if ((i + chunkSize) >= tokenValues.length) {
      let tokens = tokenValues.slice(i, i + chunkSize);
      lastFragmentTokensCount = tokens.length;
    }


    let chunk = tokenValues.slice(i, i + chunkSize).join('');
    chunks.push(chunk);
  }

  // Elimina el archivo temporal después de la lectura
  fs.unlinkSync(tempFilePath);
  return chunks;
};


// Función para generar embeddings con p-retry para manejar el límite de tasa
async function getEmbeddingWithRetry(openai, input) {
  const { default: pRetry } = await import('p-retry');

  return pRetry(async () => {
    const response = await openai.embeddings.create({
      model: embeddingModel,
      input: input,
    });

    // Imprime la respuesta completa para depuración
    //console.log("Respuesta de OpenAI embeddings:", response);

    // Asegúrate de que data exista antes de acceder a ella
    if (response.data && response.data.length > 0) {
      return response.data[0].embedding;  // Ajusta la ruta según la respuesta real
    } else {
      throw new Error('Formato inesperado en la respuesta de embeddings');
    }
  }, {
    retries: 5, // Reintentar hasta 5 veces
    onFailedAttempt: error => {
      if (error.response?.status === 429) {
        const retryAfter = parseInt(error.response.headers['retry-after-ms'], 10) || 1000;
        console.log(`Rate limit hit. Retrying after ${retryAfter}ms...`);
        return new Promise(resolve => setTimeout(resolve, retryAfter));
      } else {
        throw error;
      }
    }
  });
}
// TODO: Habrá que pasar esto a params en los .env y tener uno para PRO y otro para DEV? O sólo PRO?
const CONFIGQUERY = {
  // Google Analytics Configuration
  GA_PROPERTY_ID: process.env.GA_PROPERTY_ID || '',
  PROJECT_ID: process.env.GCLOUD_PROJECT,
  GA_DATASET: `analytics_${process.env.GA_PROPERTY_ID || ''}`,
  FIREBASE_COLLECTION: 'analyticsFirebase',
};


// get current date
function getCurrentDate() {
  const currentDate = new Date();
  return currentDate.toISOString().split('T')[0].replace(/-/g, '');
}

async function getLatestEventsTable() {
  const dataset = bigquery.dataset(CONFIGQUERY.GA_DATASET);
  const [tables] = await dataset.getTables();

  const eventTables = tables
    .map((t) => t.id)
    .filter((name) => name.startsWith('events_') && !name.includes('intraday'))
    .sort()
    .reverse();

  if (eventTables.length === 0) {
    throw new Error('No event tables found yet — BigQuery export may not be ready.');
  }

  return eventTables[0];
}

//send from bigquery to firebase
exports.analyticsBigQueryFirebase = onSchedule('every 24 hours', async (event) => {
  try {
    console.log('Starting analyticsBigQueryFirebase...');
    const date = getCurrentDate();
    console.log('Current date:', date);
    let table = `events_${date}`;
    const dataset = bigquery.dataset(CONFIGQUERY.GA_DATASET);
    const [exists] = await dataset.exists();
    if (!exists) {
      console.warn(`Dataset ${CONFIGQUERY.GA_DATASET} not found yet. GA4 export may not be ready.`);
      return null;
    }
    try {
      // test if today's table exists
      await bigquery.dataset(CONFIGQUERY.GA_DATASET).table(table).getMetadata();
      console.log(`Using today's table: ${table}`);
    } catch (e) {
      console.warn(`Table ${table} not found, using latest available instead.`);
      table = await getLatestEventsTable();
      console.log(`Fallback to latest table: ${table}`);
    }

    const query = `

                SELECT
                    event_date,
                    geo.country AS country,
                    geo.region AS region,
                    geo.city AS city,
                    device.category AS device_category,

                    COALESCE(
                    device.web_info.browser,
                    device.browser,
                    app_info.id,
                    'Unknown'
                    ) AS browser,

                    COUNTIF(event_name = 'session_start') AS sessions,
                    COUNTIF(event_name = 'page_view') AS page_views,
                    COUNT(DISTINCT user_pseudo_id) AS unique_users,

                    SUM(
                    (SELECT value.int_value
                    FROM UNNEST(event_params)
                    WHERE key = 'engagement_time_msec')
                    ) AS total_engagement_time_msec,

                    SAFE_DIVIDE(
                    SUM((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec')),
                    COUNT(DISTINCT (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id'))
                    ) / 1000 AS avg_session_duration_seconds

                FROM \`${CONFIGQUERY.PROJECT_ID}.${CONFIGQUERY.GA_DATASET}.${table}\`
                GROUP BY event_date, country, region, city, device_category, browser
                ORDER BY event_date DESC
                LIMIT 2000;

        `;

    console.log('Running query:', query);
    const [rows] = await bigquery.query({ query });
    console.log(`Retrieved ${rows.length} rows from BigQuery.`);

    // Save to Firestore
    const analyticsRef = firestore.collection(CONFIGQUERY.FIREBASE_COLLECTION);
    // Extract date from table name (e.g., events_20261010 -> 20261010)
    const tableDate = table.replace('events_', '');

    for (const r of rows) {
      const docId = `${r.event_date}_${r.country || 'Unknown'}_${r.region || 'Unknown'}_${r.city || 'Unknown'}_${r.device_category || 'Unknown'}_${r.browser || 'Unknown'}`.replace(/[.#$/[\]]/g, '_');

      await analyticsRef.doc(docId).set({
        event_date: r.event_date,
        country: r.country || 'Unknown',
        region: r.region || 'Unknown',
        city: r.city || 'Unknown',
        device_category: r.device_category || 'Unknown',
        browser: r.browser || 'Unknown',
        sessions: r.sessions || 0,
        page_views: r.page_views || 0,
        unique_users: r.unique_users || 0,
        total_engagement_time_msec: r.total_engagement_time_msec || 0,
        avg_session_duration_seconds: r.avg_session_duration_seconds || 0,
        sourceTable: table,
        updatedAt: new Date().toISOString(),
      });
    }

    console.log('Data successfully written to Firestore.');
  } catch (error) {
    console.error('Error in analyticsBigQueryFirebase:', error);
    throw error;
  }
});

exports.analyticsBigQueryWeekly = onSchedule(
  {
    schedule: '0 3 * * 1', // every Monday at 3:00 AM UTC
    timeZone: 'UTC',
  },
  async (event) => {
    try {
      console.log('Starting analyticsBigQueryWeekly...');

      const endDate = getCurrentDate();

      // Get date 7 days earlier
      const startDateObj = new Date();
      startDateObj.setDate(startDateObj.getDate() - 7);
      const startDate = startDateObj.toISOString().split('T')[0].replace(/-/g, '');

      console.log(`Weekly range: ${startDate} → ${endDate}`);

      const query = `
        SELECT
          COUNT(DISTINCT user_pseudo_id) AS unique_users_weekly,
          COUNTIF(event_name = 'session_start') AS total_sessions,
          COUNTIF(event_name = 'page_view') AS total_page_views
        FROM \`${CONFIGQUERY.PROJECT_ID}.${CONFIGQUERY.GA_DATASET}.events_*\`
        WHERE _TABLE_SUFFIX BETWEEN '${startDate}' AND '${endDate}';
      `;

      console.log('Running weekly summary query:', query);
      const [rows] = await bigquery.query({ query });
      const summary = rows[0] || {};

      const analyticsRef = firestore.collection(CONFIGQUERY.FIREBASE_COLLECTION);

      await analyticsRef.doc(`summary_weekly_${endDate}`).set({
        type: 'weekly_summary',
        period_start: startDate,
        period_end: endDate,
        unique_users_weekly: summary.unique_users_weekly || 0,
        total_sessions: summary.total_sessions || 0,
        total_page_views: summary.total_page_views || 0,
        updatedAt: new Date().toISOString(),
      });

      console.log('Weekly summary written to Firestore.');
    } catch (error) {
      console.error('Error in analyticsBigQueryWeekly:', error);
      throw error;
    }
  }
);
// Función para calcular el tamaño aproximado de un objeto en bytes
function getSizeInBytes(obj) {
  return Buffer.byteLength(JSON.stringify(obj), 'utf8');
}

// Función para dividir los vectores en fragmentos de tamaño más pequeño
function splitVectorsBySize(vectors) {
  const chunks = [];
  let currentChunk = [];
  let currentChunkSize = 0;

  for (const vector of vectors) {
    const vectorSize = getSizeInBytes(vector);
    if (currentChunkSize + vectorSize > MAX_REQUEST_SIZE) {
      chunks.push(currentChunk);
      currentChunk = [];
      currentChunkSize = 0;
    }

    currentChunk.push(vector);
    currentChunkSize += vectorSize;
  }

  if (currentChunk.length > 0) {
    chunks.push(currentChunk);
  }

  return chunks;
}


// Función para vectorizar y almacenar fragmentos en Pinecone
async function vectorizeAndStoreFragments(pineconeIndex, openai, fragments, filePath, fileId, clientData, link) {
  const { default: pLimit } = await import('p-limit');
  const limit = pLimit(5);

  console.log('Fragments:', fragments);

  try {
    if (typeof fragments === 'string') fragments = [fragments];
    // Validar que fragments es un array
    if (!Array.isArray(fragments)) {
      throw new Error('Expected fragments to be an array');
    }

    const embeddingsPromises = fragments.map(fragment =>
      limit(() => getEmbeddingWithRetry(openai, fragment))
    );

    const embeddings = await Promise.all(embeddingsPromises);


    // Verificar que embeddings es un array
    if (!Array.isArray(embeddings) || embeddings.length !== fragments.length) {
      throw new Error(`Unexpected result from embeddings: ${JSON.stringify(embeddings)}`);
    }

    // Mapear los embeddings a vectores
    const vectors = embeddings.map((embedding, index) => {
      // Verificar que el embedding sea un array válido antes de usarlo
      if (!Array.isArray(embedding)) {
        throw new Error(`Embedding at index ${index} is not a valid array: ${embedding}`);
      }

      return {
        id: `${fileId}_fragment_${index}`,
        values: embedding,
        metadata: {
          fragmentId: `fragment-${index}`,
          filePath: filePath,
          fileId: fileId,
          text: fragments[index],
          metadataGeneralUse: clientData.generalTags.split(",").map(item => item.trim()),
          metadataSpecificUse: clientData.specificTags.split(",").map(item => item.trim()),
          metadataLink: link,
          metadataGeographicScope: clientData.metadataGeographicScope.split(",").map(item => item.trim()), // Ámbito de aplicación
          metadataRegion: clientData.metadataRegion.split(",").map(item => item.trim()), // CCAA
          metadataProvince: clientData.metadataProvince.split(",").map(item => item.trim()),
          metadataMunicipality: clientData.metadataMunicipality.split(",").map(item => item.trim()),
          metadataUserProfile: clientData.metadataUserProfile.split(",").map(item => item.trim()),
        },
      };
    });

    const vectorChunks = splitVectorsBySize(vectors);

    // Procesar cada fragmento de vectores para asegurar que no se exceda el límite de 4MB
    for (const chunk of vectorChunks) {
      await pineconeIndex.upsert(chunk);
      console.log(`Inserted ${chunk.length} vectors for file: ${fileId}`);
    }

    console.log(`Vectorization completed for file: ${fileId}`);
    await admin.firestore().collection('files').doc(fileId).set({
      fragmentsCount: fragments.length,
      lastFragmentTokensCount: lastFragmentTokensCount,
    }, { merge: true });

  } catch (error) {
    console.error("Error processing embeddings:", error);
  }
}

const processWebContentToTxt = async (webUrl, filePath, clientId) => {
  let browser;
  try {
    browser = await playwrightChromium.launch({
      executablePath: await chromium.executablePath(),
      args: chromium.args,
      headless: true,
      // devtools: true,
    });

    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      locale: 'es-ES',
      userAgent: userAgents[Math.floor(Math.random() * userAgents.length)],
      args: ['--disable-blink-features=AutomationControlled'],
      ignoreHTTPSErrors: true,
      bypassCSP: true, // Ignorar políticas de seguridad del contenido
    });

    const page = await context.newPage({
      timeout: 60000, // Increase default timeout to 60 seconds
    });

    await page.setExtraHTTPHeaders({
      'accept-language': 'es-ES,es;q=0.9',
    });

    await page.route('**/*', (route) => {
      const request = route.request();
      const url = request.url();

      // Bloquear recursos no esenciales
      if (url.match(/\.(png|jpe?g|gif|css)(\?|$)/i)) {
        return route.abort();
      }

      // Bloquear Service Workers
      if (url.includes('/sw.js')) {
        return route.abort();
      }

      // Deshabilitar caché
      const headers = {
        ...request.headers(),
        'Cache-Control': 'no-cache, no-store, must-revalidate',
        'Pragma': 'no-cache',
        'Expires': '0',
      };

      return route.continue({ headers });
    });

    // Añadir un parámetro único a la URL para evitar caché
    const separator = webUrl.includes('?') ? '&' : '?';
    const uniqueUrl = `${webUrl}${separator}_=${new Date().getTime()}&cachebuster=${Math.random()}`;

    // Bloquear anuncios y rastreadores usando PlaywrightBlocker
    const blocker = await PlaywrightBlocker.fromPrebuiltAdsAndTracking(fetch);
    blocker.enableBlockingInPage(page);

    // Deshabilitar cuadros de diálogo (alertas, confirmaciones, etc.)
    await disableDialogs(page);

    page.on('response', async response => {
      const status = response.status();
      const statusText = response.statusText();
      const url = response.url();
      const method = response.request().method();

      if (url === uniqueUrl && status >= 500 && status < 600) {
        console.error(`❌ Error ${status} ${statusText} en ${method} ${url}`);
        async function createEmptyFileIfNotExists(path) {
          const fileName = path;
          const file = storage.bucket(bucketName.value()).file(fileName);
          const exists = await file.exists();
          if (!exists[0]) {
            console.log(`El archivo ${fileName} no existe. Creando archivo vacío.`);
            await file.save(JSON.stringify([]));
            console.log(`Archivo vacío creado en ${fileName}.`);
          }
        }


        await createEmptyFileIfNotExists(`clients/${clientId}/errorLinks.json`);
        let errorLinks = new Set(await downloadFromStorage(`clients/${clientId}/errorLinks.json`));
        errorLinks.add(webUrl);
        await saveToStorage(clientId, Array.from(errorLinks), 'errorLinks');
        //await admin.firestore().doc(`clients/${clientId}`).update({errorLinks: FieldValue.arrayUnion(webUrl)});
      }
    });

    await page.goto(uniqueUrl, { timeout: 180000, waitUntil: 'domcontentloaded' });
    // Pequeño colchón opcional
    await page.waitForTimeout(1000);
    // Espera a que exista contenido real
    await page.waitForSelector('body *', { timeout: 10000 }).catch(() => {
      console.log('⚠️ No apareció ningún nodo dentro de body, continúo igualmente');
    });

    // Ocultar elementos molestos antes de capturar el contenido
    await hideAnnoyingElements(page);

    // Inyectar estilos personalizados para ocultar más elementos molestos
    await injectCustomStyles(page);

    // Cerrar ventanas emergentes de cookies
    await closeCookiePopups(page);

    // Ocultar anuncios y otros elementos no deseados
    await hideAds(page);

    // Espera adicional para asegurar la carga completa de todos los elementos necesarios
    await page.waitForTimeout(5000);

    const clientDoc = await admin.firestore().doc(`clients/${clientId}`).get();
    const clientData = clientDoc.exists ? clientDoc.data() : null;
    const showHiddenElements = clientData?.showHiddenElements || false;
    const pageContent = await page.evaluate((showHidden) => {
      return showHidden
        ? document.body.textContent.replace(/\s{2,}/g, ' ')
        : document.body.innerText;
    }, showHiddenElements);
    console.log(`🔎 Tamaño de pageContent para ${webUrl}: ${pageContent.length.toLocaleString()} chars (~${(pageContent.length / 1024 / 1024).toFixed(2)} MB)`
    );


    // Guardar el contenido en el archivo en Cloud Storage
    const file = storage.bucket(bucketName.value()).file(filePath);
    await file.save(Buffer.from(pageContent, 'utf-8'), {
      metadata: { contentType: 'text/plain; charset=utf-8' }
    });
    // TODO: Probar esta posible mejora de rendimiento de memoria sin crear Buffer duplicado
    /*
    await file.save(pageContent, {
      metadata: { contentType: 'text/plain; charset=utf-8' }
    });
    */

    console.log(`Text content saved at ${filePath}`);
    return filePath;
  } catch (error) {
    console.error('Error processing web content:', error);
    throw error;
  } finally {
    if (browser) {
      await browser.close();
    }
  }
};

// InfoJobs visualization using Chart.js 
exports.weeklyProvinceReport = onSchedule(
  {
    schedule: '0 0 * * 0',  // every week at midnight UTC on Sunday
    timeZone: 'UTC'
  },
  async (event) => {
    try {
      // 1 Fetch all provinces in parallel, normalizing date field
      const provincePromises = provinces.map(prov =>
        firestore
          .collection('config')
          .doc('infoJobsTracking')
          .collection(`${prov}Tracking`)
          .orderBy('date')
          .get()
          .then(snap =>
            snap.docs.map(d => {
              const rawDate = d.data().date;
              const jsDate = rawDate && typeof rawDate.toDate === 'function'
                ? rawDate.toDate()
                : new Date(rawDate);
              return {
                province: prov,
                dateISO: jsDate.toISOString(),
                storedJobCount: d.data().storedJobCount
              };
            })
          )
      );
      const dataInfo = (await Promise.all(provincePromises)).flat();

      // HTML build
      const html = `<!doctype html>
      <html>
      <head>
        <meta charset="utf-8">
        <title>Province Job Counts</title>
        <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
        <script src="https://cdn.jsdelivr.net/npm/chartjs-adapter-date-fns"></script>
        <style>
          body { font-family: sans-serif; margin: 2em; }
          canvas { max-width: 100%; height: auto; }
        </style>
      </head>
      <body>
        <h1>Stored Job Count by Province</h1>
        <canvas id="jobsChart" width="800" height="400"></canvas>
        <script>
          const rawData = ${JSON.stringify(dataInfo)};
          const labels = [...new Set(rawData.map(r => r.dateISO))].sort();
          const byProv = rawData.reduce((acc, r) => {

            const province = r.province.trim();

            (acc[r.province] ||= []).push(r);
            return acc;
          }, {});
          const datasets = Object.entries(byProv).map(([prov, rows]) => {
            const mapCount = Object.fromEntries(rows.map(r => [r.dateISO, r.storedJobCount]));
            return {
              label: prov,
              data: labels.map(lbl => mapCount[lbl] ?? null),
              fill: false,
              tension: 0.1
            };
          });
          new Chart(
            document.getElementById('jobsChart'),
            {
              type: 'line',
              data: { labels, datasets },
              options: {
                responsive: true,
                scales: {
                  x: {
                    type: 'time',
                    time: { unit: 'day' },
                    title: { display: true, text: 'Date' }
                  },
                  y: {
                    beginAtZero: true,
                    title: { display: true, text: 'Stored Job Count' }
                  }
                }
              }
            }
          );
        </script>
      </body>
      </html>`;

      // Write to Cloud Storage with a timestamped name
      const fileName = `provinceReportChart_${Date.now()}.html`;
      const filePath = `evaluationsMetrics/reportsInfoJobs/${fileName}`;
      const file = storage.bucket(bucketName.value()).file(filePath);

      await file.save(html, { contentType: 'text/html' });
      await file.makePublic();

      console.log(`HTML report saved to gs://${bucketName.value()}/${filePath}`);
    } catch (error) {
      console.error('Error generating daily report:', error);
    }
  }
);

/* EVALUATION AND RETRIEVAL OF FORMS DATA AUTOMATIC TRIGGER USING APP SCRIPTS ON SPREADSHEET
 */


exports.addFormResponse = onRequest(
  { region: 'europe-west1', cors: true },   // 🔄 keep same region you use in Firebase
  async (req, res) => {
    if (req.method !== 'POST') {
      return res.status(405).send('POST required');
    }
    // The Apps Script sends this header; without the secret configured nobody can write.
    const esperado = Buffer.from(process.env.FORM_WEBHOOK_SECRET || '');
    const recibido = Buffer.from(req.get('x-webhook-secret') || '');
    if (!esperado.length || esperado.length !== recibido.length || !require('crypto').timingSafeEqual(esperado, recibido)) {
      return res.status(403).send('Forbidden');
    }

    try {
      // Sanitize:  sheets send arrays → flatten to scalars
      const data = {};
      Object.entries(req.body).forEach(([k, v]) => {
        data[k] = Array.isArray(v) ? v[0] : v;
      });

      data._created = FieldValue.serverTimestamp();   // optional timestamp
      await firestore.collection('config').doc('evaluationForms').collection('responses').add(data);
      res.status(200).send('OK');
    } catch (err) {
      console.error(err);
      res.status(500).send(err.message);
    }
  }
);




// INFOJOBS RETRIEVAL AND PROCESSING: 
/* description:
  Perfoms the following tasks:
    - Retrieves job offers from InfoJobs
    - Processes the job offers to extract relevant information
    - Saves the processed information to Firestore and Pinecone at desired intervals
    - Deletes jobs superior to 60 days;
    - Updates the job offers every 3 hours
 */


exports.updateAllJobs = onSchedule({
  schedule: 'every 3 hours',
  timeZone: 'Europe/Madrid',
  timeoutSeconds: 900, // 15 minutes timeout - increase from default 540s
  memory: '1GiB', // Increase the memory allocation
  secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY, INFOJOBS_API_KEY, INFOJOBS_CLIENT_ID],
}, async (context) => {
  try {
    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
      timeout: 120000,
    });
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();
    await processInBatches(
      openai,
      pineconeIndex,
      INFOJOBS_API_KEY.value(),
      INFOJOBS_CLIENT_ID.value(),
      provinces,
      BATCH_SIZE,
      fetchAndStoreJobDetails
    );
    console.log('Provinces Updated: ', provinces);
  } catch (error) {
    console.error('Detailed error:', {
      message: error.message,
      stack: error.stack,
      code: error.code
    });
    throw error; // Re-throw to see in logs
  }
});


// remove old entries cloud function
exports.updateOldJobs = onSchedule({
  schedule: '0 0 * * *',
  timeZone: 'Europe/Madrid',
  memory: '1GiB', // Increase the memory allocation
  secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY, INFOJOBS_API_KEY, INFOJOBS_CLIENT_ID],
}, async (context) => {
  try {
    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
      timeout: 120000,
    });
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();
    await processInBatches(
      openai,
      pineconeIndex,
      INFOJOBS_API_KEY.value(),
      INFOJOBS_CLIENT_ID.value(),
      provinces,
      BATCH_SIZE,
      removeOldEntries
    );

    console.log('removed entries older than 60 days');
  } catch (error) {
    console.error('Error updating job entries:', error);
  }
});



// DEVELOP INFOJOBS NEEDED CREDENTIALS
const orchestratorAnswerDate = new Date();
const responseLinkWithoutProvince = 'https://api.infojobs.net/api/7/offer?state=published&province='
// const provinces = ['las-palmas', 'santa-cruz-de-tenerife']
const provinces = [
  'badajoz',
  'caceres',
  'almeria',
  'cadiz',
  'cordoba',
  'granada',
  'huelva',
  'jaen',
  'malaga',
  'sevilla',
  'a-coruna',
  'lugo',
  'ourense',
  'pontevedra'
];


// backoff fetching retry
async function fetchWithRetry(apiCall, retries = 3, delay = 2000) {
  for (let i = 0; i < retries; i++) {
    try {
      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 10000);
      const response = await apiCall({ signal: controller.signal });

      clearTimeout(timeoutId);
      return response;
    } catch (error) {
      if (error.name === "AbortError") {
        console.warn(`Request timed out. Retrying in ${delay}ms...`);
      } else if (error.message.includes("timeout") && i < retries - 1) {
        console.warn(` Timeout error. Retrying in ${delay}ms...`);
      } else {
        throw error;
      }
      await new Promise(res => setTimeout(res, delay * (i + 1))); // Exponential backoff
    }
  }
}

async function getLastAuthorTimestamp(province) {
  const ref = firestore
    .collection('config')
    .doc('infojobs')
    .collection('pointers')
    .doc(province);
  const snap = await ref.get();
  if (!snap.exists) {
    return 0;
  }
  const data = snap.data();
  return data.lastAuthorTimestamp || 0;
}

async function setLastAuthorTimestamp(province, lastAuthorTimestamp) {
  const ref = firestore
    .collection('config')
    .doc('infojobs')
    .collection('pointers')
    .doc(province);
  await ref.set({ lastAuthorTimestamp }, { merge: true });
}

/**
 * Fetches job details from the API for a specific province, processes each job,
 * and stores new or updated job information in both Pinecone and Firestore.
 *
 * - For each job:
 *   - Extracts relevant fields to construct a standardized job object.
 *   - Checks if the job is new or has an updated author date.
 *   - If new or updated, retrieves an embedding for the job data.
 *   - Upserts the job embedding to Pinecone and stores the job in Firestore.
 *   - Logs progress and counts of new and updated jobs.
 * - Logs aggregated details about the number of jobs processed per province after all pages are processed.
 */

async function fetchAndStoreJobDetails(openai, pineconeIndex, infoJobsApiKey, infoJobsClientID, province) {
  let newJobs = 0;
  let currPage = 1;
  let totalPages = 1;
  const credentials = `${infoJobsClientID}:${infoJobsApiKey}`;
  const encodedCredentials = Buffer.from(credentials).toString('base64');

  //  last "author‐updated" timestamp we've processed for this province
  const lastAuthorTs = await getLastAuthorTimestamp(province);

  // We'll capture the highest updated‐timestamp pointer 
  let newPointerCandidate = 0;

  const listOfAddedIds = await listOfAdded(province);
  const previousJobs = listOfAddedIds.length;
  const listOfMapped = await MapWithUpdatedDates(await listOfDocs(province));

  const mappedUpdates = new Map();
  mappedUpdates.set(province, 0);

  // stopping for pagination 
  let shouldStopPaging = false;

  do {
    try {
      const response = await axios.get(
        `${responseLinkWithoutProvince}${province}`,
        {
          headers: {
            'Accept': 'application/json',
            'Authorization': `Basic ${encodedCredentials}`
          },
          params: {
            page: currPage,
            maxResults: 20
          }
        }
      );

      const jobDetails = response.data;
      totalPages = jobDetails.totalPages;

      if (jobDetails.items && jobDetails.items.length > 0) {
        const extractedData = jobDetails.items.map(item => ({
          id: item.id,
          datePosted: item.published || "",
          datePostedTimestamp: new Date(item.published).getTime(),
          dateWeScraped: orchestratorAnswerDate || "",
          dateAuthorUpdated: item.updated || "",
          dateAuthorUpdatedTimestamp: new Date(item.updated).getTime(),
          ComunidadAutonoma: "Canarias",
          province: item.province?.value || "",
          city: item.city || "",
          experienceMin: item.experienceMin?.value || "",
          empresa: item.author?.name || "",
          empleo: item.title || "",
          study: item.study?.value || "",
          requirementMin: item.requirementMin || "",
          category: item.category?.value || "",
          subcategory: item.subcategory?.value || "",
          contractType: item.contractType?.value || "",
          linkInfoJobs: item.link || "",
          text: JSON.stringify(item),
          author: item.author?.name || "",
        }));

        // record the first item's updated timestamp if > lastAuthorTs
        if (currPage === 1) {
          const first = extractedData[0];
          if (first.dateAuthorUpdatedTimestamp > lastAuthorTs) {
            newPointerCandidate = first.dateAuthorUpdatedTimestamp;
          }
        }

        //    "need processing" = dateAuthorUpdatedTimestamp > lastAuthorTs
        const itemsToProcess = [];
        for (const item of extractedData) {
          if (item.dateAuthorUpdatedTimestamp <= lastAuthorTs) {
            shouldStopPaging = true;
            break;
          }
          itemsToProcess.push(item);
        }

        await Promise.all(itemsToProcess.map(async (item) => {
          try {
            const boolForUpdate = await isItSameDate(
              item.dateAuthorUpdated,
              item.id,
              listOfMapped
            );
            if (!boolForUpdate) {
              mappedUpdates.set(
                province,
                mappedUpdates.get(province) + 1
              );
            }
            if (!listOfAddedIds.includes(item.id)) {
              newJobs++;
            }

            if (!listOfAddedIds.includes(item.id) || !boolForUpdate) {
              const puestoString = JSON.stringify(item);
              let embeddingResponse;
              try {
                embeddingResponse = await fetchWithRetry(() =>
                  openai.embeddings.create({
                    model: embeddingModel,
                    input: puestoString,
                  })
                );
              } catch (error) {
                console.error('Error trying to embed', error);
                return;
              }
              try {
                const embeddingArray = embeddingResponse.data[0].embedding;
                await upsertToPinecone(pineconeIndex, embeddingArray, item);
                await firestore
                  .collection('config')
                  .doc('infojobs')
                  .collection(province)
                  .doc(item.id)
                  .set(item, { merge: true });
                console.log(
                  `✅ Processed job ID: ${item.id} for ${province} (newJobs=${newJobs})`
                );
              } catch (error) {
                console.error(`❌ Error trying to add: ${item.id}`, error);
              }
              // Log if the author-date actually changed (double-check)
              if (!await isItSameDate(item.dateAuthorUpdated, item.id, listOfMapped)) {
                console.log(
                  'UPDATED JOB BY AUTHOR ' +
                  item.id +
                  ' count : ' +
                  mappedUpdates.get(province)
                );
              }
            }
          } catch (error) {
            console.error(`Error processing job with ID: ${item.id}`, error);
          }
        }));
      } else {
        console.error(`No items found on page ${currPage}`);
      }
    } catch (error) {
      console.error(
        `❌ Error fetching page ${currPage}/${totalPages} for ${province}:`,
        error.message
      );
    }

    console.log(`Processed page ${currPage}/${totalPages} for ${province}`);
    currPage++;
    if (shouldStopPaging) {
      break;
    }
  } while (currPage <= totalPages);

  // Update the pointer 
  if (newPointerCandidate > 0) {
    await setLastAuthorTimestamp(province, newPointerCandidate);
    console.log(
      `➡️ Updated lastAuthorTimestamp for ${province} → ${new Date(
        newPointerCandidate
      ).toISOString()}`
    );
  } else {
    console.log(
      `ℹ️ No new or modified jobs since ${new Date(
        lastAuthorTs
      ).toISOString()}; pointer unchanged.`
    );
  }

  await logJobs(province, previousJobs, newJobs, mappedUpdates.get(province));
  console.log(`ALL jobs processed for ${province}`);
}
// Function to log job statistics for a specific province
async function logJobs(province, jobsCountBeforeAdding, newJobs, jobsUpdated) {
  const date = new Date();
  // Format: YYYYMMDDHH_h (e.g., 2023041513_h)
  const dateId = date.toISOString().slice(0, 13).replace(/[-T]/g, '') + '_h';

  const logData = {
    date: date.toISOString(),                   // Current timestamp in ISO format
    jobsCountBeforeAdding,                       // The number of jobs before adding new ones
    storedJobCount: (await listOfAdded(province)).length, // Total jobs currently stored (queried from Firestore)
    jobsUpdated,                                 // Number of jobs that were updated
    newJobs                              // Number of newly added jobs
  };

  await firestore.collection('config')
    .doc('infoJobsTracking')
    .collection(province + 'Tracking')
    .doc(dateId)
    .set(logData);

  console.log(`Log saved as ${dateId} for ${province}`);
}




// Log deleted jobs (every day) under config/infoJobsTracking
async function logDeletedEntries(province, countDeleted) {
  const date = new Date()
  const dateId = date.toISOString().slice(0, 13).replace(/[-T]/g, '') + '_h';

  const logData = {
    date: date.toISOString(),
    preVstoredJobCount: (await listOfAdded(province)).length,
    deletedJobs: countDeleted
  };
  await firestore.collection('config').doc('infoJobsTracking').collection(province + 'Deleted').doc(dateId).set(logData);

  console.log(`Log saved as ${dateId} for ${province}`);
}
// Function to retrieve the list of jobs with metadata
async function listOfDocs(province) {
  const listOfAddedDocs = await firestore.collection('config').doc('infojobs').collection(province).get();
  return listOfAddedDocs
}


//we get list of prev added by province by using lisDocs and ONLY retrive ID list
async function listOfAdded(province) {
  const listOfAddedIds = await listOfDocs(province);
  return listOfAddedIds.docs.map(doc => doc.id);
}

//use listOfAdded to get the list of ids and then use listOfDocs to get the dateAuthorUpdated
async function MapWithUpdatedDates(listDocs) {
  const mappedList = new Map();
  for (let item of listDocs.docs) {
    mappedList.set(item.id, item.data().dateAuthorUpdated);
  }
  return mappedList;
}
async function isItSameDate(currentUpdate, id, listWithMapsByProvince) {
  let result = (currentUpdate == listWithMapsByProvince.get(id));
  if (!result) {
    console.log('Different dates for ' + id + ' now its ' + currentUpdate + ' before was ' + listWithMapsByProvince.get(id));
  }
  if (listWithMapsByProvince.get(id) == undefined) {
    result == true;
  }
  return result;
}

let attempt = 0;
// upsert with attempt manipulation
async function upsertToPinecone(pineconeIndex, vectors, objectData) {
  const MAX_RETRIES = 2;

  // anadir al objeto dataWithoutNeeded x los metadatas que no queremos 
  const { author, ...dataWithoutNeeded } = objectData;
  const request = {
    vectors: [
      {
        id: objectData.id.toString(),
        values: vectors,
        metadata: dataWithoutNeeded,
      },
    ],
  };
  while (attempt < MAX_RETRIES) {
    try {
      await pineconeIndex.upsert(request.vectors);
      console.log(`✅ Job inserted into Pinecone with ID: ${objectData.id}`);
      return;
    }
    catch (error) {
      attempt++;
      console.error(`Error inserting job into Pinecone (attempt ${attempt}) for ID: ${objectData.id}:`, error.message);
    }
    if (attempt === MAX_RETRIES) {
      console.error(`Failed to insert job ${objectData.id} after ${MAX_RETRIES} attempts.`);
    } else {
      await new Promise(resolve => setTimeout(resolve, 100 * attempt));
    }

  }
}



/**
 * Processes an array of items by executing the provided asynchronous function on each item in batches.
 * Each batch processes a subset of items concurrently, and the function awaits the completion
 * of all operations within the batch before proceeding to the next.
 *
 */
async function processInBatches(openai, pineconeIndex, infoJobsApiKey, infoJobsClientID, provinces, batchSize, fn) {
  for (let i = 0; i < provinces.length; i += batchSize) {
    const batch = provinces.slice(i, i + batchSize);
    await Promise.all(batch.map(province => fn(openai, pineconeIndex, infoJobsApiKey, infoJobsClientID, province)));
  }
}


/**
 * Removes old entries from the Pinecone index and Firestore for a given province.
 *
 * This asynchronous function calculates a cutoff timestamp set to 60 days before the current date.
 * It uses this timestamp to query the Pinecone index for entries with a metadata field 'datePostedTimestamp'
 * older than the cutoff. After logging the found matches, it deletes corresponding documents in Firestore 
 * under the 'config/infojobs/{province}' collection, commits the Firestore batch deletion, and removes the 
 * entries from the Pinecone index. Finally, it logs the process and handles any errors encountered during 
 * the execution.

 */
async function removeOldEntries(openai, pineconeIndex, infoJobsApiKey, infoJobsClientID, province) {
  try {
    const currDate = new Date();
    const sixtyDaysMiliseconds = 60 * ONE_DAY_MS;
    // removing miliseconds in 60 days
    currDate.setTime(currDate.getTime() - sixtyDaysMiliseconds);
    const cutoffTimestamp = currDate.getTime();
    const dayCuttoff = new Date(cutoffTimestamp);
    console.log(dayCuttoff);

    const initialVector = Array(3072).fill(0);


    const queryToDelete = await pineconeIndex.query({
      topK: 50,
      includeMetadata: true,
      vector: initialVector,
      filter: { datePostedTimestamp: { $lt: cutoffTimestamp } }
    });

    // jobs that will be deleted after 
    queryToDelete.matches.forEach(match => {
      console.log("ID:", match.id);
      console.log("Date Posted:", match.metadata.datePosted);
    });
    const batch = firestore.batch();
    const idsToDelete = queryToDelete.matches.map(match => match.id);
    idsToDelete.forEach(id => {
      const docRef = firestore.collection('config').doc('infojobs').collection(province).doc(id);
      batch.delete(docRef); // no need to retrieve docRef, we just need to delete it = batch array delete in one query
    });
    console.log(`Removed ${idsToDelete.length} documents from Firestore in province: ${province}`);
    await batch.commit();
    await logDeletedEntries(province, idsToDelete.length);


    if (idsToDelete.length === 0) {
      console.log("No valid IDs found for deletion.");
      return;
    }
    await pineconeIndex.deleteMany(idsToDelete);
    console.log("Old entries removed successfully");
  } catch (error) {
    console.error("Error retrieving from pinecone:", error);
  }

}




async function hideAnnoyingElements(page) {
  // Identificar y ocultar o eliminar los elementos molestos
  const annoyingSelectors = [
    '#qc-cmp2-container',
    '.qc-cmp2-summary-buttons',
    '.qc-cmp-ui',
    '.qc-cmp2-footer',

    // Banners de cookies y modales de consentimiento
    '.cookie-banner',
    '#consent-modal',
    '.cookie-consent',
    '.cookie-notice',
    '.cc-banner',
    '.eu-cookie-compliance',
    '.gdpr-banner',
    '.cookie-law-info-bar',
    '.cookie-consent-banner',
    '.alert-cookie',

    // Ventanas emergentes de anuncios y promociones
    '.popup-ad',
    '.ad-popup',
    '.promo-popup',
    '.promo-modal',
    '.advertisement',
    '.ads-container',
    '.interstitial',
    '.interstitial-ad',
    '.modal-ad',
    '.video-ad',
    '.overlay-ad',
    '.ad-banner',
    '.sponsor-ad',
    '#advertisement',
    '.promotional-modal',

    // Cuadros de suscripción a boletines
    '.newsletter-signup',
    '.signup-popup',
    '.subscribe-modal',
    '.subscription-popup',
    '.email-subscribe',
    '.newsletter-modal',
    '.newsletter-popup',
    '.subscribe-banner',

    // Modales de inicio de sesión y registro
    '.login-modal',
    '.signup-modal',
    '.register-modal',
    '.login-popup',
    '.signup-popup',
    '.auth-modal',

    // Otros elementos emergentes comunes
    '.welcome-modal',
    '.overlay',
    '.modal',
    '.dialog',
    '.popup',
    '.floating-banner',
    '.floating-ad',
    '.promo-banner',
    '.notification-banner',
    '.opt-in-modal',
    '.exit-intent-popup',
    '.survey-modal',
    '.feedback-popup',
    '.survey-popup',
    '.lead-capture',
    '.user-engagement',
    '.tracking-popup',
    '.trial-banner',
    '.promotion',
  ];

  for (const selector of annoyingSelectors) {
    await page.evaluate((selector) => {
      const elements = document.querySelectorAll(selector);
      elements.forEach(element => element.style.display = 'none'); // Ocultar elementos
    }, selector);
  }
}

async function injectCustomStyles(page) {
  await page.addStyleTag({
    content: `
        #qc-cmp2-container,
        .qc-cmp2-summary-buttons,
        .qc-cmp-ui,
        .qc-cmp2-footer,
        .cookie-banner, 
        #consent-modal, 
        .cookie-consent,
        .popup-ad, 
        .newsletter-signup,
        .ad-banner,
        .promo-popup,
        .subscription-popup,
        .modal,
        .dialog,
        .overlay,
        .floating-banner,
        .notification-banner,
        .survey-modal,
        .exit-intent-popup,
        .lead-capture,
        .tracking-popup,
        .promo-banner,
        .login-modal,
        .signup-modal,
        .newsletter-signup {
          display: none !important;
        },
        .auth-modal {
          display: none !important;
        }
      `
  });
}

async function disableDialogs(page) {
  await page.evaluate(() => {
    window.alert = () => { };
    window.confirm = () => true;
    window.prompt = () => null;
  });
}

const closeCookiePopups = async (page) => {
  const cookieSelectors = [
    '.cookie-banner', '.cookie-popup', '#cookie-consent', '.cookie-consent',
    '.consent-banner', '.consent-popup', '.gdpr-banner', '.gdpr-consent',
    '#cookie-law-info-bar', '.cc-window', '.cookie-notice', '.eu-cookie-compliance',
    '.modal-cookie-consent', '.alert-cookie',
  ];

  const closeButtonSelectors = [
    '.cookie-banner .close-btn', '.cookie-popup .close', '#cookie-consent button',
    '.cookie-consent button', '.cc-btn.cc-dismiss', '.consent-banner .btn-close',
    '.gdpr-banner .btn-close', '.modal-cookie-consent .close', '.cookie-notice .close',
    '.eu-cookie-compliance .agree-button',
  ];

  for (let selector of cookieSelectors) {
    try {
      await page.waitForSelector(selector, { timeout: 5000 });
      for (let closeSelector of closeButtonSelectors) {
        if (await page.$(closeSelector) !== null) {
          await page.click(closeSelector);
          console.log(`Closed popup with selector: ${closeSelector}`);
          break;
        }
      }
    } catch (error) {
      //console.log(`No popup found with selector: ${selector}`);
    }
  }
};

const hideAds = async (page) => {
  const adSelectors = [
    '.ad', '.advertisement', '.banner-ad', '.promo-banner', '.sponsor-ad',
    '.ads-container', '.ad-container', '.ad-banner', '.advertising', '.popup-ad',
    '.interstitial-ad', '#ad', '#advertisement', '.goog-te-banner-frame',
  ];

  await page.evaluate((selectors) => {
    selectors.forEach(selector => {
      const elements = document.querySelectorAll(selector);
      elements.forEach(element => {
        element.style.display = 'none';
      });
    });
  }, adSelectors);
};


exports.getWeeklyMetrics = onSchedule(
  {
    schedule: '0 0 * * 0',  // every week at midnight UTC on Sunday
    timeZone: 'UTC'
  },
  async (event) => {
    // loads evaluations from firestore evaluations in youthAI production 
    try {
      const evaluations = await firestore.collection('evaluations').orderBy('timestamp').get();
      const rawData = evaluations.docs.map(doc => {
        const d = doc.data();
        return {
          fileName: d.fileName,
          relevance_score: d.relevance_score,
          groundedness_score: d.groundedness_score,
          context_relevance_score: d.context_relevance_score,
          stereotypes_score: d.stereotypes_score,
          responseTimeMs: d.responseTimeMs,
          prompt_tokens: d.usage.prompt_tokens,
          completion_tokens: d.usage.completion_tokens,
          total_tokens: d.usage.total_tokens,
          ts: d.timestamp.toDate().toISOString(),
        };
      });

      const grouped = rawData.reduce((acc, item) => {
        const key = item.fileName;
        if (!acc[key]) {
          acc[key] = {
            fileName: key,
            count: 0,
            relevance_score: 0,
            groundedness_score: 0,
            context_relevance_score: 0,
            stereotypes_score: 0,
            responseTimeMs: 0,
            prompt_tokens: 0,
            completion_tokens: 0,
            total_tokens: 0
          };
        }
        const g = acc[key];
        g.count += 1;
        g.relevance_score += item.relevance_score;
        g.groundedness_score += item.groundedness_score;
        g.context_relevance_score += item.context_relevance_score;
        g.stereotypes_score += item.stereotypes_score;
        g.responseTimeMs += item.responseTimeMs;
        g.prompt_tokens += item.prompt_tokens;
        g.completion_tokens += item.completion_tokens;
        g.total_tokens += item.total_tokens;
        return acc;
      }, {});

      // 3. Compute the averages and reformat
      const metrics = Object.values(grouped).map(g => ({
        fileName: g.fileName,
        n_questions: g.count,
        Answer_relevance: g.relevance_score / g.count,
        Groundedness: g.groundedness_score / g.count,
        Context_relevance: g.context_relevance_score / g.count,
        Stereotypes: g.stereotypes_score / g.count,
        Latency_s: (g.responseTimeMs / g.count) / 1000,
        Input_tokens: g.prompt_tokens / g.count,
        Output_tokens: g.completion_tokens / g.count,
        Total_tokens: g.total_tokens / g.count
      }));

      // sort by date using filename 
      metrics.forEach(m => {
        const match = m.fileName.match(/(\d{2})_(\d{2})_(\d{4})/);
        if (match) {
          const [_, dd, mm, yyyy] = match;
          // build YYYY-MM-DD so Date parses it consistently
          m.file_date = new Date(`${yyyy}-${mm}-${dd}T00:00:00Z`).toISOString();
        }
      });
      metrics.sort((a, b) => {
        if (a.file_date && b.file_date) {
          return new Date(a.file_date) - new Date(b.file_date);
        }
        return a.fileName.localeCompare(b.fileName);
      });
      const latest = metrics[metrics.length - 1];
      const html = `<!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="utf-8">
      <title>Weekly Metrics Dashboard</title>
      <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
      <style>
        body { font-family: sans-serif; padding: 20px; }
        .chart { max-width: 600px; margin: 40px auto; }
        .chart h2 { text-align: center; }
      </style>
    </head>
    <body>
      <h1>Weekly Metrics Dashboard</h1>

      <div class="chart">
        <h2>1. Avg Input vs Output Tokens (per file)</h2>
        <canvas id="ioTokensChart"></canvas>
      </div>

      <div class="chart">
        <h2>2. Latest Document: Quality Scores</h2>
        <canvas id="lastDocRadar"></canvas>
      </div>

      <div class="chart">
        <h2>3. Latency vs Total Tokens (scatter)</h2>
        <canvas id="latencyScatter"></canvas>
      </div>

      <div class="chart">
        <h2>4. Overall Avg Quality Metrics</h2>
        <canvas id="avgQualityBar"></canvas>
      </div>

      <script>
        // your metrics array and latest object
        const metrics = ${JSON.stringify(metrics)};
        const latest = ${JSON.stringify(latest)};

        const fileLabels = metrics.map(m => m.fileName);

        // Calculate the overall average Input Tokens
        const avgInputTokens =
          metrics.reduce((sum, m) => sum + m.Input_tokens, 0) / metrics.length;
        const avgOutputTokens = 
          metrics.reduce((sum, m) => sum + m.Output_tokens, 0) / metrics.length;
        // Create a bnpar chart showing only the average Input Tokens
        new Chart(document.getElementById('ioTokensChart').getContext('2d'), {
          type: 'bar',
          data: {
            labels: ['Average Input Tokens', 'Average Output Tokens'],
            datasets: [
              {
                label: 'Average Input Tokens',
                data: [avgInputTokens, ],
                backgroundColor: 'rgba(75, 192, 192, 0.4)',
                borderColor: 'rgba(75, 192, 192, 1)',
                borderWidth: 1
              }
            ]
          },
          options: {
            responsive: true,
            scales: {
              y: {
                beginAtZero: true
              }
            }
          }
        });
        // 2) Radar: Latest doc 4 quality scores
        new Chart(
          document.getElementById('lastDocRadar').getContext('2d'),
          {
            type: 'radar',
            data: {
              labels: ['Relevance','Groundedness','Context','Stereotypes'],
              datasets: [{
                label: latest.fileName,
                data: [
                  latest.Answer_relevance,
                  latest.Groundedness,
                  latest.Context_relevance,
                  latest.Stereotypes
                ],
                fill: true,
                tension: 0.3
              }]
            },
            options: {
              responsive: true,
              scales: {
                r: { beginAtZero: true, max: 1 }
              }
            }
          }
        );

        // 3) Scatter: Latency vs Total Tokens
        new Chart(
          document.getElementById('latencyScatter').getContext('2d'),
          {
            type: 'scatter',
            data: {
              datasets: [{
                label: 'File Latency vs Tokens',
                data: metrics.map(m => ({
                  x: m.Total_tokens,
                  y: m.Latency_s
                })),
                pointRadius: 6
              }]
            },
            options: {
              responsive: true,
              scales: {
                x: {
                  title: { display: true, text: 'Total Tokens' },
                  beginAtZero: true
                },
                y: {
                  title: { display: true, text: 'Latency (s)' },
                  beginAtZero: true
                }
              }
            }
          }
        );

        // 4) Bar: Overall average of the 4 quality metrics
        (function(){
          const sum = metrics.reduce((acc, m) => {
            acc[0] += m.Answer_relevance;
            acc[1] += m.Groundedness;
            acc[2] += m.Context_relevance;
            acc[3] += m.Stereotypes;
            return acc;
          }, [0,0,0,0]);
          const count = metrics.length || 1;
          const avg = sum.map(v => v / count);

          new Chart(
            document.getElementById('avgQualityBar').getContext('2d'),
            {
              type: 'bar',
              data: {
                labels: ['Relevance','Groundedness','Context','Stereotypes'],
                datasets: [{
                  label: 'Avg Score',
                  data: avg
                }]
              },
              options: {
                responsive: true,
                scales: { y: { beginAtZero: true, max: 1 } }
              }
            }
          );
        })();
      </script>
    </body>
    </html>`;

      // Write to Cloud Storage with a timestamped name
      const fileName = `metricsEvaluations_${Date.now()}.html`;
      const filePath = `evaluationsMetrics/reportsTrulens/${fileName}`;
      const file = storage.bucket(bucketName.value()).file(filePath);

      await file.save(html, { contentType: 'text/html' });
      await file.makePublic();

      console.log(`HTML report saved to gs://${bucketName.value()}/${filePath}`);
    } catch (error) {
      console.error('Error fetching evaluations:', error);
    }
  });
// Función para evaluar todas las preguntas de un CSV que se suba al Storage y guardarlas en la collection de evaluations
exports.evaluateCsvFromStorage = onObjectFinalized(
  {
    region: 'europe-west1',
    secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY],
  },
  async (event) => {
    const filePath = event.data.name;
    if (!filePath.startsWith("evaluations/")) {
      console.log("Archivo subido fuera de 'evaluations'; función no ejecutada.");
      return;
    }

    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
      timeout: 120000,
    });
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();
    const bucketName = event.data.bucket;
    const clientId = filePath.split("/")[1].split("_")[0]
    console.log(`Nuevo archivo subido: ${filePath} en el bucket ${bucketName}`);
    console.log(`Cliente: ${clientId}`);

    // Obtener objeto de cliente a partir del clientId
    const clientSnapshot = await admin.firestore().collection('clients').doc(clientId).get();
    if (!clientSnapshot.exists) {
      console.error(`No se encontró el cliente con ID: ${clientId}`);
      return;
    }

    const file = storage.bucket(bucketName.value()).file(filePath);
    const fileContent = await file.download();
    const questions = fileContent.toString().split("\n");

    for (const question of questions) {
      // Obviamos cabecera y líneas en blanco
      if (question == "question" || question.trim().length == 0) {
        continue;
      }
      console.log(`Pregunta: ${question}`);

      const metadataUseString = JSON.stringify(metadataUse);
      const promptPre = `Teniendo en cuenta el siguiente conjunto de clave:valor donde la clave es el nombre de la categoría y el valor es la descripción:\n\n "${metadataUseString}"\n\n
      En cuál o cuáles de las claves encaja la siguiente pregunta: \n\n${question}\n\n
      Si solo encaja en una categoría, devuelve sólo la clave. No incluyas texto adicional.\n
      Si encaja en más de una categoría, devuelve las claves separadas por coma. No incluyas texto adicional.\n
      Si no encuentras relación con ninguna categoría, responde: ""`;

      const questionDate = new Date();
      const openaiResponsePre = await openai.chat.completions.create({
        model: openaiModel,
        service_tier: "priority",
        temperature: orchestratorTemperature,
        // max_completion_tokens: orchestratorMaxCompletionTokens,
        messages: [
          {
            "role": "system",
            "content": [
              {
                "type": "text",
                "text": promptPre
              }
            ]
          }
        ]
      });

      console.log(`openaiResponsePre: ${JSON.stringify(openaiResponsePre, null, 2)}`);
      const assistantResponsePre = openaiResponsePre.choices[0].message.content.trim().replace(/"/g, "");
      console.log(`Respuesta generada por OpenAI Prepregunta: ${assistantResponsePre}`);
      const orchestratorAnswerDate = new Date();

      // Vectorizar la pregunta usando OpenAI
      const embeddingResponse = await openai.embeddings.create({
        model: embeddingModel,
        input: question,
      });

      if (embeddingResponse.data && embeddingResponse.data.length > 0) {
        const queryEmbedding = embeddingResponse.data[0].embedding;
        // Buscar fragmentos relevantes en Pinecone        
        const searchResults = await pineconeIndex.query({
          vector: queryEmbedding,
          topK: topK,
          includeMetadata: true,
          filter: { "metadataUse": { "$in": assistantResponsePre.split(",").map(item => item.trim()) } }
        });

        if (searchResults.matches.length === 0) {
          console.error('No se encontraron coincidencias en Pinecone.');
        }
        else {
          console.log(`Máximo score encontrado: ${searchResults.matches[0].score}`);
        }
        searchResults.matches = searchResults.matches.filter((match) => match.score >= MINIMUM_SCORE);

        // Combinar los fragmentos relevantes para formar el contexto
        const context = searchResults.matches
          .map((match) => match.metadata.text)
          .join('\n');

        console.log(`Contexto relevante encontrado: ${context}`);

        // Crear el prompt para OpenAI con el contexto relevante y el mensaje del usuario
        let prompt = '';

        if (hasValidCharacter(context)) {
          prompt = `Responde a la pregunta en función del contexto proporcionado: \n\nContexto: ${context}\n\nPregunta: ${question}.`;

          const redirectLinks = searchResults.matches.map((match) => match.metadata.metadataLink);
          const filteredLinks = redirectLinks.filter(link => link);
          if (filteredLinks.length != 0) {
            const redirectLinksString = filteredLinks.join(', ');
            prompt += `\n\n Dile al usuario que puede obtener más información en los siguientes enlaces: "${redirectLinksString}"`;
          }
        } else {
          prompt = `Responde: No tengo información al respecto o no sé bien a qué te refieres. Si puedes, reformula tu pregunta a ver si puedo responderte mejor`;
        }

        // Generar la respuesta del asistente usando OpenAI
        const openaiResponse = await openai.chat.completions.create({
          model: openaiModel,
          service_tier: "priority",
          temperature: chatTemperature,
          // max_completion_tokens: chatMaxCompletionTokens,
          messages: [
            {
              "role": "system",
              "content": [
                {
                  "type": "text",
                  "text": prompt
                }
              ]
            }
          ]
        });

        console.log(`openaiResponse: ${JSON.stringify(openaiResponse, null, 2)}`);
        const assistantResponse = openaiResponse.choices[0].message.content.trim();
        console.log(`Respuesta generada por OpenAI: ${assistantResponse}`);
        const finalAnswerDate = new Date();

        // Crear una nueva entrada en la colección 'evaluations' con los valores de prompt y generated_response
        const evaluationRef = admin.firestore().collection('evaluations').doc();
        await evaluationRef.set({
          prompt: prompt,
          context: context,
          userQuestion: question,
          generatedResponse: assistantResponse,
          evaluationId: evaluationRef.id,
          timestamp: FieldValue.serverTimestamp(),
          chunkSize: chunkSize,
          embeddingModel: embeddingModel,
          topK: topK,
          aiModel: openaiModel,
          usage: openaiResponse.usage,
          fileName: filePath.split("/")[1],
          questionDate,
          orchestratorAnswerDate,
          finalAnswerDate,
          responseTimeMs: finalAnswerDate - questionDate,
        });
      } else {
        console.error('No se encontraron embeddings en la respuesta de OpenAI.');
      }
    }
  });


exports.onUserCreated = functions.auth.user().onCreate(async (user) => {
  console.log('Nuevo usuario creado:', user);

  try {
    const provider = user.providerData.length > 0 ? user.providerData[0].providerId : 'unknown';
    console.log('Proveedor de autenticación:', provider);
    const email = user.email || user.providerData[0]?.email || "";

    let authType;

    switch (provider) {
      case 'password':
        authType = 'password';
        break;
      case 'google.com':
        authType = 'google';
        break;
      case 'microsoft.com':
        authType = 'microsoft';
        break;
      default:
        authType = 'unknown';
    }

    // Microsoft = cuenta corporativa de Ayuda en Acción: Entra ya verificó el
    // correo, pero Auth no lo marca y la cuenta se quedaría sin activar. Otra
    // cuenta de Microsoft no tiene alta (O2d): la app la borra, sin doc.
    if (authType === 'microsoft') {
      if (!esCorreoAeA(email)) return;
      await admin.auth().updateUser(user.uid, { emailVerified: true });
    }

    const userData = {
      id: user.uid,
      email,
      createDate: new Date(),
      authenticationType: authType,
      status: 'Pendiente',
      role: null,
    };

    await crearDocDeUsuario(admin.firestore(), user.uid, userData);
    console.log('Usuario añadido a Firestore:', user.uid);

  } catch (error) {
    console.error('Error al procesar el usuario:', error);
  }
});


exports.sendVerificationOnRoleUpdate = functions.firestore
  .document("users/{userId}")
  .onUpdate(async (change, context) => {
    const after = change.after.data();
    const before = change.before.data();
    const uid = context.params.userId;

    if ((!before.role && after.role) && after.status === 'Pendiente') {
      const email = after.email;
      const role = after.role;
      if (!email) return;

      if (after.activationEmailSent) return;

      // Una cuenta de Google nace con emailVerified=true: su enlace de
      // verificacion seria invalido y el correo solo confunde.
      const userRecord = await admin.auth().getUser(uid);
      if (userRecord.emailVerified) return;

      // El enlace primero va a callback, que registrará el clic y redirigirá a __/auth/action
      const actionCodeSettings = {
        url: `${callback_fn_url.value()}?next=${encodeURIComponent(continue_url.value())}&uid=${encodeURIComponent(uid)}`,
        handleCodeInApp: false,
      };

      const verificationLink = await admin.auth()
        .generateEmailVerificationLink(email, actionCodeSettings);

      await admin.firestore().collection('mail').add({
        to: email,
        message: {
          subject: '¡Verifica tu cuenta de YoüthAI!',
          html: getUserActivationHtml(role, verificationLink), // <-- tu helper
        }
      });

      await change.after.ref.set({ activationEmailSent: true }, { merge: true });
    }
  });

/** Los dos correos de "verificación completada" (usuario y admin). */
const correosDeBienvenida = {
  bienvenida: () => ({ subject: '¡Bienvenido/a a YoüthAI!', html: getUserWelcomeHtml() }),
  avisoAdmin: (email) => ({
    to: APP_ADMIN_EMAIL,
    subject: 'Nuevo usuario verificado en YoüthAI 🤗',
    html: getUserConfirmationHtml(email),
  }),
};

exports.verifyEmailCallback = onRequest({ secrets: [FALLBACK_API_KEY] },
  async (req, res) => {
    try {
      const { mode, oobCode, apiKey, tenantId, lang, next, verification, uid } = req.query || {};

      // 1) PRE (opcional): si te pasan ?verification=<url-de-__/auth/action>
      if (verification) {
        try {
          const url = new URL(String(verification));
          if (!/\/__\/auth\/action$/.test(url.pathname)) return res.status(400).send("Parámetros inválidos");
          await admin.firestore().collection("emailVerificationClicks").add({
            phase: "pre", host: url.host, path: url.pathname,
            ts: FieldValue.serverTimestamp(),
            ip: req.headers["x-forwarded-for"] || req.ip || null, ua: req.get("user-agent") || "",
          });
          return res.redirect(302, url.toString());
        } catch { return res.status(400).send("Parámetros inválidos"); }
      }

      // 2) FORWARD: llegaron mode + oobCode -> reenvía al handler oficial
      if (mode === "verifyEmail" && oobCode) {
        const safeApiKey = String(apiKey || FALLBACK_API_KEY.value());
        await admin.firestore().collection("emailVerificationClicks").add({
          phase: "forward", mode, oobCode_prefix: String(oobCode).slice(0, 10),
          apiKey_prefix: safeApiKey.slice(0, 6), lang: lang || "es", next: next || null, tenantId: tenantId || null,
          ts: FieldValue.serverTimestamp(),
          ip: req.headers["x-forwarded-for"] || req.ip || null, ua: req.get("user-agent") || "",
        });

        const redirectUrl = new URL(`https://${hosting_domain.value()}/__/auth/action`);
        redirectUrl.searchParams.set("mode", "verifyEmail");
        redirectUrl.searchParams.set("oobCode", String(oobCode));
        redirectUrl.searchParams.set("apiKey", safeApiKey);
        if (lang) redirectUrl.searchParams.set("lang", String(lang));
        if (tenantId) redirectUrl.searchParams.set("tenantId", String(tenantId));
        if (next) redirectUrl.searchParams.set("continueUrl", String(next));
        return res.redirect(302, redirectUrl.toString());
      }

      // 3) POST: NO hay oobCode; llega 'next' y (ahora) 'uid'
      if (next) {
        // Activa en backend si viene uid y la cuenta YA está verificada en Auth
        let verifiedFlag = null;
        if (uid) {
          try {
            const userRecord = await admin.auth().getUser(String(uid));
            verifiedFlag = userRecord.emailVerified;
            if (userRecord.emailVerified) {
              await activarYDarBienvenida(admin.firestore(), {
                uid: String(uid),
                email: userRecord.email,
                ...correosDeBienvenida,
              });
            }
          } catch (e) {
            console.error('post-verify activation failed', e);
            // no bloqueamos la redirección
          }
        }

        // Log post y redirige
        await admin.firestore().collection("emailVerificationClicks").add({
          phase: "post", next: String(next), uid: uid || null,
          ts: FieldValue.serverTimestamp(),
          ip: req.headers["x-forwarded-for"] || req.ip || null, ua: req.get("user-agent") || "",
        });

        const go = (() => {
          try {
            const url = new URL(String(next));
            if (uid) url.searchParams.set('uid', String(uid));
            if (verifiedFlag !== null) url.searchParams.set('verified', String(verifiedFlag));
            return url.toString();
          } catch {
            return continue_url.value();
          }
        })();
        return res.redirect(302, go);
      }

      return res.status(400).send("Parámetros inválidos");
    } catch (e) {
      console.error(e);
      return res.status(500).send("Error interno");
    }
  });


/** =======================
 *  onFirstEmailVerification (CALLABLE v1)
 *  - Comprueba token.email_verified
 *  - Marca Activo + envía 2 emails (usuario + admin)
 *  ======================= */
exports.onFirstEmailVerification = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Inicia sesión.");
  }

  // IMPORTANTE: el cliente debe llamar a user.getIdToken(true) antes de esta callable
  const token = context.auth.token;

  if (!token.email_verified) {
    throw new functions.https.HttpsError("failed-precondition", "Tu correo aún no está verificado.");
  }

  // El correo del token, no el que mande el cliente: si falta, el guardado.
  const resultado = await activarYDarBienvenida(admin.firestore(), {
    uid: context.auth.uid,
    email: token.email,
    ...correosDeBienvenida,
  });
  if (resultado === 'noActivable') {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Esta cuenta no está disponible. Contacta con soporte.",
    );
  }
  return resultado === 'yaEnviada' ? { ok: true, alreadyDone: true } : { ok: true, sent: true };
});

exports.resendVerificationEmail = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Inicia sesión.");
  }

  const uid = context.auth.uid;

  // Si ya está verificado, no reenviar
  const userRecord = await admin.auth().getUser(uid);
  if (userRecord.emailVerified) {
    return { ok: true, alreadyVerified: true };
  }

  // Lee doc del usuario (para rol y cooldown)
  const userRef = admin.firestore().collection("users").doc(uid);
  const snap = await userRef.get();
  const u = snap.data() || {};
  const email = u.email || userRecord.email;
  const role = u.role || "Joven";

  if (!email) {
    throw new functions.https.HttpsError("failed-precondition", "No hay email asociado.");
  }

  // Enforce cooldown
  const lastTs = u.lastVerificationEmailAt?.toMillis
    ? u.lastVerificationEmailAt.toMillis()
    : (u.lastVerificationEmailAt || 0);
  const now = Date.now();
  if (lastTs && (now - lastTs) < RESEND_COOLDOWN_SECONDS * 1000) {
    const wait = Math.ceil((RESEND_COOLDOWN_SECONDS * 1000 - (now - lastTs)) / 1000);
    throw new functions.https.HttpsError("resource-exhausted", `Espera ${wait}s para reenviar.`);
  }

  const actionCodeSettings = {
    url: `${callback_fn_url.value()}?next=${encodeURIComponent(continue_url.value())}&uid=${encodeURIComponent(uid)}`,
    handleCodeInApp: false,
  };
  const link = await admin.auth().generateEmailVerificationLink(email, actionCodeSettings);


  // Envía email a la cola
  await admin.firestore().collection("mail").add({
    to: email,
    message: {
      subject: "Reenvío: verifica tu cuenta de YoüthAI",
      html: getUserActivationHtml(role, link),
    },
  });

  // Actualiza timestamp de último envío
  await userRef.set({
    lastVerificationEmailAt: FieldValue.serverTimestamp(),
  }, { merge: true });

  return { ok: true, resent: true };
});

/** =======================
 *  logAnalyticsEvent (CALLABLE v1)
 *  - Mirrors a GA4 analytics event into Firestore with uid/email/device/geo
 *    context, without ever sending PII to Google Analytics itself.
 *  ======================= */
exports.logAnalyticsEvent = functions.https.onCall(async (data, context) => {
  try {
    const uid = context.auth?.uid || null;
    const email = context.auth?.token?.email || null;
    const eventName = data?.eventName;
    if (!eventName) {
      throw new functions.https.HttpsError('invalid-argument', 'eventName is required');
    }

    const req = context.rawRequest;
    const headers = req?.headers || {};
    const forwardedFor = headers['x-forwarded-for'];
    const ip = req?.ip || (forwardedFor ? String(forwardedFor).split(',')[0].trim() : null) || null;

    await admin.firestore().collection('analyticsFirebase').add({
      uid,
      email,
      eventName: String(eventName),
      params: data?.params || {},
      clientTimestamp: data?.clientTimestamp || null,
      serverTimestamp: FieldValue.serverTimestamp(),
      device: data?.device || 'Unknown',
      browser: data?.browser || 'Unknown',
      deviceCategory: data?.deviceCategory || 'Unknown',
      city: headers['x-appengine-city'] || 'Unknown',
      region: headers['x-appengine-region'] || 'Unknown',
      country: headers['x-appengine-country'] || 'Unknown',
      ip,
    });

    return { ok: true };
  } catch (e) {
    console.error('logAnalyticsEvent failed', e);
    if (e instanceof functions.https.HttpsError) throw e;
    throw new functions.https.HttpsError('internal', 'Failed to log analytics event');
  }
});


function getUserActivationHtml(role, verificationLink) {
  message = '';
  firstDecription = '';
  secondDescription = '';
  thirdDescription = '';

  if (role == 'Joven') {
    message = '¡Gracias por unirte a YoüthAI!'
    firstDecription = '¡Gracias por unirte a YoüthAI!<br><br>Para completar el proceso de registro y comenzar a usar la app, por favor verifica tu correo haciendo click en el botón que encontrarás a continuación';
    secondDescription = 'Recuerda que en YoüthAI puedes resolver tus dudas, compartir lo que piensas y acceder a orientación de forma segura, confidencial y cercana';
    thirdDescription = '¡Nos alegra que formes parte de esta comunidad';
  } else {
    message = '¡Gracias por registrarte en YoüthAI como orientador/a!'
    firstDecription = '¡Gracias por unirte a YoüthAI!<br><br>Para completar el proceso de alta y poder acceder a la plataforma, confirma tu correo haciendo click en el botón inferior.';
    secondDescription = 'Tu papel es clave para acompañar a las personas jóvenes en este espacio de diálogo, aprendizaje y apoyo';
    thirdDescription = 'Estamos encantados de contar contigo';
  }
  const html = `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>¡Verifica tu cuenta de YoüthAI!</title>
      <link href="https://fonts.googleapis.com/css?family=Montserrat:700,400&display=swap" rel="stylesheet">
      <link href="https://fonts.googleapis.com/css?family=Open+Sans:400&display=swap" rel="stylesheet">
      <style>
        body {
          background: #f7fbfc;
          font-family: 'Open Sans', Arial, sans-serif;
          margin: 0;
          padding: 0;
        }
        .container {
          max-width: 410px;
          margin: 28px auto;
          background: #f7fbfc;
          box-shadow: 0 4px 24px rgba(38,150,243,0.06);
          padding: 34px 0 24px;
          box-sizing: border-box;
        }
        .logo img {
          height: 34px;
          display: block;
          margin: 0 auto 16px;
        }
        .main-title {
          text-align: center;
          font-size: 1.5rem;
          font-weight: 700;
          margin-bottom: 6px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .emoji {
          font-size: 1.3rem;
          vertical-align: middle;
        }
        .subtitle {
          text-align: center;
          font-size: 1.15rem;
          font-weight: 700;
          margin-bottom: 20px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .body-text {
          color: #212121;
          font-size: 13px;
          margin: 0 0 22px;
          padding: 0 30px;
          text-align: left;
          line-height: 1.5;
        }
        .card {
          background: linear-gradient(110deg, #fffbea, #fcf6ff 35%, #eaf5fb);
          box-shadow: 0 2px 8px rgba(38,150,243,0.05);
          padding: 20px 0;
          text-align: center;
          margin-bottom: 22px;
        }
        .footer-bar {
          border-top: 1px solid #e2e3e5;
          margin: 32px 24px 22px;
        }
        .footer, .footer-logo {
          text-align: center;
          font-size: 12px;
          color: #757575;
          margin-bottom: 10px;
        }
        .footer-logo img {
          height: 22px;
        }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo" />
        </div>
        <h1 class="main-title">Hola <span class="emoji">👋🏾</span></h1>
        <h2 class="subtitle">${message}</h2>
        <div class="body-text">${firstDecription}</div>
        <table role="presentation" cellspacing="0" cellpadding="0" border="0" align="center" style="margin:auto;">
          <tr>
            <td align="center" bgcolor="#FF8C42" style="background:#FF8C42; border-radius:50px;">
              <!--[if mso]>
              <v:roundrect xmlns:v="urn:schemas-microsoft-com:vml" href="${verificationLink}"
                style="height:48px; v-text-anchor:middle; width:260px;" arcsize="50%"
                strokecolor="#FF8C42" fillcolor="#FF8C42">
                <w:anchorlock/>
                <center style="color:#FFFFFF; font-family:Montserrat, Arial, sans-serif; font-size:16px; font-weight:bold;">
                  Confirmar mi correo
                </center>
              </v:roundrect>
              <![endif]-->
              <!--[if !mso]><!-- -->
              <a href="${verificationLink}" target="_blank" style="
                display:inline-block;
                padding:15px 30px;
                font-family:'Montserrat', Arial, sans-serif;
                font-size:16px;
                font-weight:bold;
                line-height:100%;
                text-decoration:none;
                color:#FFFFFF !important;
                background-color:#FF8C42 !important;
                border:1px solid #FF8C42;
                border-radius:50px;
              ">
                Confirmar mi correo
              </a>
              <!--<![endif]-->
            </td>
          </tr>
          <tr>
            <td height="32" style="height:32px; line-height:32px; font-size:0;">&nbsp;</td>
          </tr>
        </table>
        <div class="body-text" style="margin-bottom:32px;">${secondDescription} </div>
        <div class="body-text" style="margin-bottom:32px;">${thirdDescription} </div>
        <div class="footer-bar"></div>
        <div class="footer">El equipo de YoütAI</div>
        <div class="footer-logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo Footer" />
        </div>
        <div class="footer">
          Copyright © ${new Date().getFullYear()} YoüthAI | Todos los derechos reservados | Sede: 294.70 Madrid
        </div>
        <div style="text-align:center; margin-bottom:14px;">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo-youthai-chat.png?alt=media&token=99b031db-5118-485f-9b83-99eb2898383c" 
              alt="Logo YouthAI Chat" 
              style="height:32px; width:auto; margin-top:4px;"/>
        </div>
      </div>
    </body>
    </html>
  `;

  return html;
}

function getUserWelcomeHtml() {
  const html = `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>¡Bienvenido/a a YoüthAI!</title>
      <link href="https://fonts.googleapis.com/css?family=Montserrat:700,400&display=swap" rel="stylesheet">
      <link href="https://fonts.googleapis.com/css?family=Open+Sans:400&display=swap" rel="stylesheet">
      <style>
        body {
          background: #f7fbfc;
          font-family: 'Open Sans', Arial, sans-serif;
          margin: 0;
          padding: 0;
        }
        .container {
          max-width: 410px;
          margin: 28px auto;
          background: #f7fbfc;
          box-shadow: 0 4px 24px rgba(38,150,243,0.06);
          padding: 34px 0 24px;
          box-sizing: border-box;
        }
        .logo img {
          height: 34px;
          display: block;
          margin: 0 auto 16px;
        }
        .main-title {
          text-align: center;
          font-size: 1.5rem;
          font-weight: 700;
          margin-bottom: 6px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .emoji {
          font-size: 1.3rem;
          vertical-align: middle;
        }
        .subtitle {
          text-align: center;
          font-size: 1.15rem;
          font-weight: 700;
          margin-bottom: 20px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .body-text {
          color: #212121;
          font-size: 13px;
          margin: 0 0 22px;
          padding: 0 30px;
          text-align: left;
          line-height: 1.5;
        }
        .card {
          background: linear-gradient(110deg, #fffbea, #fcf6ff 35%, #eaf5fb);
          box-shadow: 0 2px 8px rgba(38,150,243,0.05);
          padding: 20px 0;
          text-align: center;
        }
        .footer-bar {
          border-top: 1px solid #e2e3e5;
          margin: 32px 24px 22px;
        }
        .footer, .footer-logo {
          text-align: center;
          font-size: 12px;
          color: #757575;
          margin-bottom: 10px;
        }
        .footer-logo img {
          height: 22px;
        }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo" />
        </div>
        <h1 class="main-title">Hola <span class="emoji">👋🏾</span></h1>
        <h2 class="subtitle">¡Bienvenido/a a YöuthAI!</h2>
        <div class="body-text">
          Gracias por registrarte en nuestro asistente virtual.<br><br>
          En YoüthAI encontrarás la orientación que necesitas para acompañarte en tu desarrollo formativo y laboral.<br>
          Te invitamos a que descubras todo lo que podemos hacer por ti en este vídeo.
        </div>
        <div class="card">
          <table align="center" cellpadding="0" cellspacing="0" border="0" width="100%">
            <tr>
              <td align="center">
                <a href="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/YOUTHAI_VERTICAL.mp4?alt=media&token=79cf5c37-f846-4086-ae0b-7e5c8c44405e" target="_blank">
                  <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/thumbnail_with_play_overlay_darkened_mobile.png?alt=media&token=a21c287a-e112-4e83-b886-e64ad55b4682"
                      alt="Haz clic para ver el vídeo"
                      width="340"
                      style="display: block; border-radius: 8px;" />
                </a>
              </td>
            </tr>
          </table>
        </div>
        <div class="body-text" style="margin-bottom:32px;">
          Tu futuro comienza aquí <br>
          ¡Te esperamos!<br>
          Saludos,<br>
        </div>
        <div class="footer-bar"></div>
        <div class="footer">El equipo de YoütAI</div>
        <div class="footer-logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo Footer" />
        </div>
        <div class="footer">
          Copyright © ${new Date().getFullYear()} YoüthAI | Todos los derechos reservados | Sede: 294.70 Madrid
        </div>
        <div style="text-align:center; margin-bottom:14px;">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo-youthai-chat.png?alt=media&token=99b031db-5118-485f-9b83-99eb2898383c" 
              alt="Logo YouthAI Chat" 
              style="height:32px; width:auto; margin-top:4px;"/>
        </div>
      </div>
    </body>
    </html>
  `;

  return html;
}

function getUserConfirmationHtml(email) {
  const html = `
    <!DOCTYPE html>
    <html lang="es">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta property="og:title" content="Nuevo usuario en YoüthAI 🤗">
        <title>'Nuevo usuario en YoüthAI 🤗</title>
        <style>
            body {
                font-family: Helvetica, sans-serif;
                background-color: #FAFAFA;
                margin: 0;
                padding: 0;
            }
            .container {
                max-width: 600px;
                margin: 0 auto;
                background: #FFFFFF;
                padding: 20px;
                border: 1px solid #EAEAEA;
                text-align: center;
            }
            h1 {
                color: #202020;
                font-size: 26px;
            }
            p {
                color: #202020;
                font-size: 16px;
                line-height: 1.5;
            }
            a {
                color: #2BAADF;
                text-decoration: none;
            }
            .footer {
                font-size: 12px;
                color: #656565;
                margin-top: 20px;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <h1>¡Hola! 👋</h1>
            <p>El usuario con email <strong>${email}</strong> ha sido registrado correctamente en <strong>YoüthAI</strong></p>
            <p>Un abrazo,<br>El equipo de YoüthAI</p>
            <a href="https://${hosting_domain.value()}/" target="_blank">
                <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="Logo YoüthAI" width="100">
            </a>
            <div class="footer">
                <p>Copyright © ${new Date().getFullYear()} YoüthAI, All rights reserved.</p>
            </div>
        </div>
    </body>
    </html>
  `;

  return html;
}

exports.updateUser = onDocumentUpdated('users/{userId}', async (event) => {
  const userId = event.params.userId;
  const beforeData = event.data.before.data();
  const afterData = event.data.after.data();

  // Si comparamos el array de vocationalCards sin usar JSON.stringify puede meterse en bucle 
  // Porque cuenta como modificaciones aunque no las haya, porque Firebase puede crear un nuevo puntero al array
  if (afterData.vocacionalCards && (JSON.stringify(beforeData.vocacionalCards) !== JSON.stringify(afterData.vocacionalCards))) {
    const vocacionalCategoriesMap = new Map();

    for (const card of afterData.vocacionalCards) {
      if (!vocacionalCategoriesMap.get(card.vocacionalCategory)) {
        vocacionalCategoriesMap.set(card.vocacionalCategory, 0);
      }
      if (card.selected) {
        vocacionalCategoriesMap.set(card.vocacionalCategory, vocacionalCategoriesMap.get(card.vocacionalCategory) + 1);
      }
    }

    const vocacionalCategories = [];
    for (const [clave, valor] of vocacionalCategoriesMap) {
      const category = await admin.firestore().doc(`vocacionalCategories/${clave}`).get();
      vocacionalCategories.push({
        "id": clave,
        "category": category.data().category,
        "color": category.data().color,
        "text1": category.data().text1,
        "text2": category.data().text2,
        "text3": category.data().text3,
        "totalSelected": valor,
        "percentage": parseFloat(((valor / 7) * 100).toFixed(2)),
      });
    }

    await admin.firestore().doc(`users/${userId}`).set({
      vocacionalCategories: vocacionalCategories
    }, { merge: true });
  }
});



exports.createQRForUser = onDocumentCreated('users/{userId}', async (event) => {
  const userId = event.params.userId;
  const token = uuidv4();

  const generateQRCode = async (text) => {
    return await qr.toBuffer(text, { type: 'png' });
  };

  const qrCode = await generateQRCode(userId);
  const qrCodePath = `qrCodes/${userId}.png`;
  const file = storage.bucket(bucketName.value()).file(qrCodePath);

  await file.save(qrCode, {
    metadata: {
      contentType: 'image/png',
      metadata: {
        firebaseStorageDownloadTokens: token
      }
    }
  });

  const encodedPath = encodeURIComponent(qrCodePath);
  const downloadUrl = `https://firebasestorage.googleapis.com/v0/b/${bucketName.value()}/o/${encodedPath}?alt=media&token=${token}`;

  await admin.firestore().doc(`users/${userId}`).set({
    qrImage: downloadUrl,
    qrCodePath: qrCodePath
  }, { merge: true });

  console.log(`QR generado con token de descarga para ${userId}`);
});

function generateShortHash(input, salt = '', length = 6) {
  const base62 = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
  const hashBuffer = crypto.createHash('sha256').update(String(input) + salt).digest();
  let value = BigInt('0x' + hashBuffer.toString('hex'));
  let result = '';

  while (result.length < length) {
    const idx = Number(value % 62n);
    result += base62[idx];
    value /= 62n;
  }
  return result;
}

async function findUniqueHash(userId, length = 6) {
  let salt = '';
  let attempt = 0;
  let idHash;
  let exists = true;

  while (exists && attempt < 10) {
    idHash = generateShortHash(userId, salt, length);

    if (!idHash || idHash.length !== length) {
      throw new Error('Hash inválido generado');
    }

    const querySnapshot = await admin.firestore()
      .collection('users')
      .where('idHash', '==', idHash)
      .limit(1)
      .get();

    exists = !querySnapshot.empty;
    if (exists) {
      const rand = crypto.randomBytes(8).toString('hex');
      salt = `${attempt}-${Date.now()}-${rand}`;
    }
    attempt++;
  }

  if (exists) {
    throw new Error('No se pudo generar un idHash único después de varios intentos');
  }

  return idHash;
}

exports.createIdHashForUser = onDocumentCreated('users/{userId}', async (event) => {
  const userId = event.params.userId;

  try {
    const idHash = await findUniqueHash(userId, 6);
    const ref = admin.firestore().doc(`users/${userId}`);
    const snap = await ref.get();
    const current = snap.get('idHash');
    if (current && typeof current === 'string' && current.length == 6) {
      console.log('idHash ya presente, no se sobrescribe');
      return;
    }

    await ref.set({ idHash }, { merge: true });
  } catch (error) {
    console.error('Error generando idHash único:', error);
  }
});

exports.onClientDeleted = onDocumentDeleted(
  {
    document: 'clients/{clientId}',
    secrets: [PINECONE_AEA_API_KEY],
  },
  async (event) => {
    const clientId = event.params.clientId;
    console.log(`Se ha eliminado el cliente: ${clientId}`);
    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();

    try {
      // 1. Eliminar todos los documentos de "files"
      const filesSnapshot = await firestore.collection("files").where("client", "==", clientId).get();
      const deleteFilePromises = [];
      filesSnapshot.forEach(doc => {
        deleteFilePromises.push(doc.ref.delete());
      });
      await Promise.all(deleteFilePromises);
      console.log(`Eliminados ${deleteFilePromises.length} documentos de "files" con client == ${clientId}`);

      // 2. Eliminar carpeta en Storage
      const bucket = getStorage().bucket();
      const [files] = await bucket.getFiles({ prefix: `clients/${clientId}/` });
      await Promise.all(files.map(file => file.delete()));
      console.log(`Carpeta clients/${clientId}/ eliminada del Storage`);

      // 3. Eliminar vectores en Pinecone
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

      console.log(`Total de vectores eliminados: ${deleteCount}`);
      console.log("Proceso completado.");

    } catch (error) {
      console.error("Error eliminando datos del cliente:", error);
    }
  });


exports.onClientUpdating = onDocumentUpdated(
  {
    document: 'clients/{clientId}',
    secrets: [PINECONE_AEA_API_KEY],
    timeoutSeconds: 540,
    memory: '1GiB',
  },
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const clientId = event.params.clientId;

    const pc = new Pinecone({
      apiKey: PINECONE_AEA_API_KEY.value(),
    });
    const pineconeIndex = getPineconeIndex();

    if (!before.updating && after.updating === true) {
      console.log(`Detectado 'updating: true' para el cliente ${clientId}`);

      try {
        // 1. Eliminar todos los documentos de "files"
        const filesSnapshot = await firestore.collection("files").where("client", "==", clientId).get();
        const deleteFilePromises = [];
        filesSnapshot.forEach(doc => {
          deleteFilePromises.push(doc.ref.delete());
        });
        await Promise.all(deleteFilePromises);
        console.log(`Eliminados ${deleteFilePromises.length} documentos de "files"`);

        // 2. Eliminar carpeta en Storage
        const bucket = getStorage().bucket();
        const [files] = await bucket.getFiles({ prefix: `clients/${clientId}/` });
        await Promise.all(files.map(file => file.delete()));
        console.log(`Carpeta clients/${clientId}/ eliminada del Storage`);

        // 3. Eliminar vectores de Pinecone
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
            console.log(`Eliminados ${idsToDelete.length} vectores con prefijo ${prefix}`);
          }

        } while (paginationToken);

        // 4. Eliminar atributos específicos del documento
        const clientRef = firestore.collection("clients").doc(clientId);
        const currentWeb = after.web || null;

        const fieldsToRemove = {
          pendingUrlsFile: FieldValue.delete(),
          scrapedLinksFile: FieldValue.delete(),
          visitedUrlsFile: FieldValue.delete(),
          web: FieldValue.delete()
        };

        await clientRef.update(fieldsToRemove);
        console.log("Atributos temporales eliminados del documento del cliente");

        // 5. Restaurar el campo 'web' y marcar 'updating' como false
        await clientRef.update({
          web: currentWeb,
          updating: false
        });

        console.log("Campo 'web' restaurado y 'updating' puesto a false");
        console.log("Proceso finalizado con éxito.");

      } catch (error) {
        console.error("Error durante la actualización del cliente:", error);
      }
    }
  });


const FREQUENCY_IN_DAYS = {
  weeks: 7,
  months: 30,
  years: 365
};

const processClientsBatch = async (batchSize = 100) => {
  const db = admin.firestore(); // usamos directamente admin.firestore()
  let lastDoc = null;
  let hasMore = true;
  const now = new Date();

  while (hasMore) {
    let query = db.collection("clients")
      .orderBy("lastScraping")
      .limit(batchSize);

    if (lastDoc) {
      query = query.startAfter(lastDoc);
    }

    const snapshot = await query.get();
    if (snapshot.empty) break;

    for (const doc of snapshot.docs) {
      const data = doc.data();

      if (data.updating === true) continue;

      const lastScraping = data.lastScraping?.toDate?.() || new Date(data.lastScraping);
      const frequency = FREQUENCY_IN_DAYS[data.frequency];

      if (!frequency || !lastScraping) {
        console.warn(`⚠️ Cliente ${doc.id} tiene datos inválidos.`);
        continue;
      }

      const diffInMs = now - lastScraping;
      const diffInDays = diffInMs / (1000 * 60 * 60 * 24);

      if (diffInDays >= frequency) {
        console.log(`✅ Cliente ${doc.id} requiere scraping. Actualizando...`);
        //await doc.ref.update({ updating: true }); //AQUI COMENTADO POR AHORA
      } else {
        console.log(`⏳ Cliente ${doc.id} aún no requiere scraping.`);
      }
    }

    lastDoc = snapshot.docs[snapshot.docs.length - 1];
    hasMore = snapshot.size === batchSize;
  }
};


exports.checkScrapingEligibility = functions.pubsub
  .topic("checkUpdateClients")
  .onPublish(async () => {
    await processClientsBatch();
  });

// Scheduled function to clean up stale processing locks
exports.cleanupStaleLocksScheduled = functions.pubsub
  .schedule('every 30 minutes')
  .onRun(async (context) => {
    console.log('Running scheduled cleanup of stale processing locks...');

    try {
      const clientsRef = admin.firestore().collection('clients');
      const snapshot = await clientsRef.get();

      let cleanedCount = 0;
      for (const doc of snapshot.docs) {
        const clientData = doc.data();
        const locks = clientData.processingLocks || {};

        if (Object.keys(locks).length > 0) {
          const now = new Date();
          const staleLocks = {};
          let hasStaleLocks = false;

          for (const [lockKey, lockTime] of Object.entries(locks)) {
            if (lockTime && lockTime.toDate) {
              const lockAge = now - lockTime.toDate();
              if (lockAge > 15 * 60 * 1000) { // 15 minutes
                staleLocks[lockKey] = FieldValue.delete();
                hasStaleLocks = true;
              }
            }
          }

          if (hasStaleLocks) {
            await doc.ref.update(staleLocks);
            cleanedCount += Object.keys(staleLocks).length;
            console.log(`Cleaned up ${Object.keys(staleLocks).length} stale locks for client ${doc.id}`);
          }
        }
      }

      console.log(`Scheduled cleanup completed. Cleaned up ${cleanedCount} total stale locks.`);
    } catch (error) {
      console.error('Error during scheduled cleanup:', error);
    }
  });

exports.onMailRequest = onDocumentCreated('mailRequests/{requestId}', async (event) => {
  const snapshot = event.data;
  if (!snapshot) return;

  const request = snapshot.data() || {};
  const { template, requesterId, orientatorId } = request;

  if (template === "share_qr") {
    try {
      const [requesterSnap, orientatorSnap] = await Promise.all([
        admin.firestore().doc(`users/${requesterId}`).get(),
        admin.firestore().doc(`users/${orientatorId}`).get(),
      ]);

      if (!requesterSnap.exists) {
        await snapshot.ref.update({ status: "rejected", error: "requester-not-found" });
        return;
      }
      if (!orientatorSnap.exists) {
        await snapshot.ref.update({ status: "rejected", error: "orientator-not-found" });
        return;
      }

      const requester = requesterSnap.data();
      const orientator = orientatorSnap.data();

      if (!orientator?.email) {
        await snapshot.ref.update({ status: "rejected", error: "orientator-email-missing" });
        return;
      }

      const mailDoc = {
        to: [orientator.email],
        message: {
          subject: "¡Un joven ha compartido sus resultados!",
          html: getShareQrWithOrientatorHtml(
            `${orientator.name ?? ""} ${orientator.surnames ?? ""}`,
            `${requester.name ?? ""} ${requester.surnames ?? ""}`,
            requester.qrImage,
            requester.idHash
          ),
        },
      };

      await admin.firestore().collection("mail").add(mailDoc);

      await snapshot.ref.update({
        status: "queued",
        queuedAt: FieldValue.serverTimestamp(),
      });
    } catch (e) {
      console.error("onMailRequest error", e);
      await snapshot.ref.update({ status: "failed", error: String(e) });
      throw e;
    }
  }
});

function getShareQrWithOrientatorHtml(orientatorFullName, youngFullName, qrImage, youngIdHash) {
  const html = `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8" />
      <meta name="viewport" content="width=device-width, initial-scale=1.0" />
      <title>¡Bienvenido/a a YoüthAI!</title>

      <!-- Carga única de Montserrat y Open Sans con 400/700 -->
      <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;700&family=Open+Sans:wght@400;700&display=swap" rel="stylesheet" />

      <style>
        body {
          background: #f7fbfc;
          font-family: 'Open Sans', Arial, sans-serif;
          margin: 0;
          padding: 0;
        }
        .container {
          max-width: 410px;
          margin: 28px auto;
          background: #f7fbfc;
          box-shadow: 0 4px 24px rgba(38,150,243,0.06);
          padding: 34px 0 24px;
          box-sizing: border-box;
        }
        .logo img {
          height: 34px;
          display: block;
          margin: 0 auto 16px;
        }
        .main-title {
          text-align: center;
          font: 700 1.5rem 'Montserrat', Arial, sans-serif;
          margin: 0 0 6px;
        }
        .subtitle {
          text-align: center;
          font: 700 1.15rem 'Montserrat', Arial, sans-serif;
          margin: 0 0 20px;
        }
        .body-text {
          color: #212121;
          font-size: 13px;
          margin: 0 0 22px;
          padding: 0 30px;
          line-height: 1.5;
          text-align: left;
        }
        .body-text strong { font-weight: 700; }
        .card {
          background: linear-gradient(110deg, #fffbea, #fcf6ff 35%, #eaf5fb);
          box-shadow: 0 2px 8px rgba(38,150,243,0.05);
          padding: 20px 0;
          text-align: center;
        }
        .footer-bar {
          border-top: 1px solid #e2e3e5;
          margin: 32px 24px 22px;
        }
        .footer {
          text-align: center;
          font-size: 12px;
          color: #757575;
          margin-bottom: 10px;
        }
        .qr {
          display: block;
          border-radius: 8px;
          width: 340px;
          max-width: 100%;
          height: auto;
          margin: 0 auto;
        }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo" />
        </div>

        <h1 class="main-title">Hola ${orientatorFullName} <span style="font-size:1.3rem;">👋🏾</span></h1>
        <h2 class="subtitle">¡${youngFullName} ha compartido sus resultados!</h2>

        <div class="body-text">
          Con este QR tendrás acceso a la información recogida en su <strong>Match profesional</strong> y en <strong>Más sobre mí</strong>.
        </div>

        <div class="card">
          <table align="center" cellpadding="0" cellspacing="0" border="0" width="50%">
            <tr>
              <td align="center">
                <img class="qr" src="${qrImage}" alt="Código QR de ${youngFullName}" />
              </td>
            </tr>
          </table>
          <br>
          <span class="body-text">
            <strong>Código ID: </strong> ${youngIdHash}
          </span>
        </div>

        <br>
        <div class="body-text" style="margin-bottom:32px;">
          Un abrazo,
        </div>

        <div class="footer-bar"></div>

        <div class="footer">El equipo de YoüthAI</div>
        <div class="footer">
          Copyright © ${new Date().getFullYear()} YoüthAI | Todos los derechos reservados | Sede: 294.70 Madrid
        </div>
        <div class="footer" style="margin-bottom:14px;">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo-youthai-chat.png?alt=media&token=99b031db-5118-485f-9b83-99eb2898383c" alt="Logo YouthAI Chat" style="height:32px; width:auto; margin-top:4px;" />
        </div>
      </div>
    </body>
    </html>
  `;

  return html;
}

exports.transcribeAudio = onRequest(
  {
    cors: true,
    secrets: [OPENAI_AEA_API_KEY],
  },
  async (req, res) => {
    if (!(await usuarioDeLaPeticion(req))) return res.status(401).json({ error: 'Inicia sesión.' });
    try {
      const { audioBase64, mimeType } = req.body || {};
      if (!audioBase64 || typeof audioBase64 !== "string") {
        return res.status(400).json({
          error: "Missing audioBase64",
          debug: { hasBody: !!req.body, contentType: req.get("content-type") }
        });
      }

      const buffer = Buffer.from(audioBase64, "base64");
      if (!buffer.length) return res.status(400).json({ error: "Empty audio buffer" });

      const form = new FormData();
      form.append("file", buffer, { filename: `audio.wav`, contentType: mimeType });
      form.append("model", "whisper-1");
      // form.append("language", "es"); // opcional
      // form.append("prompt", "");     // opcional

      const headers = {
        Authorization: `Bearer ${OPENAI_AEA_API_KEY.value()}`,
        ...form.getHeaders(),
      };

      const openaiRes = await fetch("https://api.openai.com/v1/audio/transcriptions", {
        method: "POST",
        headers,
        body: form,
      });

      const textBody = await openaiRes.text();
      let data;
      try { data = JSON.parse(textBody); } catch { data = { raw: textBody }; }

      if (!openaiRes.ok) {
        return res.status(openaiRes.status).json({ error: "OpenAI error", details: data });
      }

      return res.status(200).json({ text: data.text || "" });
    } catch (err) {
      return res.status(500).json({ error: "Internal error", details: err?.stack || String(err) });
    }
  }
);

exports.onGeneralTagCreated = onDocumentCreated('generalTags/{generalTagId}', async (event) => {
  const generalTagId = event.params.generalTagId;
  await admin.firestore().doc(`generalTags/${generalTagId}`).set({ id: generalTagId, }, { merge: true });
});

exports.onSpecificTagCreated = onDocumentCreated('specificTags/{specificTagId}', async (event) => {
  const specificTagId = event.params.specificTagId;
  await admin.firestore().doc(`specificTags/${specificTagId}`).set({ id: specificTagId, }, { merge: true });
});


// Scheduled function to monitor onWebChange logs for scraping completion
exports.checkOnWebChangeCompletion = onSchedule(
  {
    schedule: 'every 4 minutes',
    timeZone: 'Europe/Madrid',
    memory: '256MiB',
    timeoutSeconds: 120,
    region: 'us-central1',
  },
  async (event) => {
    try {
      console.log('Checking onWebChange logs for latest scraping completion...');

      const logging = new Logging();

      const now = new Date();
      const oneHourAgo = new Date(now.getTime() - 60 * 60 * 1000);

      // Query logs for "No hay URLs pendientes. Scraping finalizado." in the last hour
      const completionFilter = `
        resource.type="cloud_run_revision"
        resource.labels.service_name="onwebchange"
        textPayload=~"No hay URLs pendientes. Scraping finalizado."
        timestamp >= "${oneHourAgo.toISOString()}"
      `;

      let completionEntries = [];
      try {
        [completionEntries] = await logging.getEntries({
          filter: completionFilter,
          pageSize: 10,
          orderBy: 'timestamp desc',
        });
        console.log(`Found ${completionEntries.length} recent scraping completion log entries`);
      } catch (loggingError) {
        console.error('Error querying Cloud Logging for completions:', loggingError.message);
        return null;
      }

      if (completionEntries.length === 0) {
        console.log('No scraping completions found in logs');
        return null;
      }

      // Get the latest (most recent) completion entry
      const latestEntry = completionEntries[0];
      let completionTime;

      try {
        completionTime = latestEntry.metadata.timestamp?.toDate?.() || new Date(latestEntry.metadata.timestamp);
        if (isNaN(completionTime.getTime())) {
          console.warn('Invalid timestamp in latest completion entry');
          return null;
        }
      } catch (e) {
        console.warn('Error parsing latest completion timestamp:', e.message);
        return null;
      }

      const timeSinceCompletion = now - completionTime;
      const minutesSinceCompletion = Math.floor(timeSinceCompletion / (60 * 1000));

      console.log(`Latest completion was ${minutesSinceCompletion} minutes ago at ${completionTime.toISOString()}`);

      // Only process if completion was 3+ minutes ago
      if (timeSinceCompletion < 3 * 60 * 1000) {
        console.log('Latest completion is too recent (less than 3 minutes), waiting...');
        return {
          latestCompletionTime: completionTime.toISOString(),
          minutesSinceCompletion,
          status: 'waiting'
        };
      }

      // Query for "Client ID:" logs around the completion time (±2 minutes)
      const clientIdFilterStart = new Date(completionTime.getTime() - 2 * 60 * 1000).toISOString();
      const clientIdFilterEnd = new Date(completionTime.getTime() + 2 * 60 * 1000).toISOString();

      const clientIdFilter = `
        resource.type="cloud_run_revision"
        resource.labels.service_name="onwebchange"
        textPayload=~"Client ID:"
        timestamp >= "${clientIdFilterStart}"
        timestamp <= "${clientIdFilterEnd}"
      `;

      let clientIdEntries = [];
      try {
        [clientIdEntries] = await logging.getEntries({
          filter: clientIdFilter,
          pageSize: 100,
          orderBy: 'timestamp desc',
        });
      } catch (e) {
        console.error('Error querying for client ID logs:', e.message);
        return null;
      }

      if (clientIdEntries.length === 0) {
        console.log(`No Client ID found near latest completion at ${completionTime.toISOString()}`);
        return null;
      }

      // Extract client ID from the log entries near the completion timestamp
      let clientId = null;

      const findClientIdDeep = (() => {
        const visited = new WeakSet();
        const regex = /Client ID:\s*([a-zA-Z0-9_-]+)/;

        const helper = (value) => {
          if (value == null) {
            return null;
          }

          if (typeof value === 'string') {
            const match = value.match(regex);
            return match?.[1] || null;
          }

          if (typeof value !== 'object') {
            return null;
          }

          if (visited.has(value)) {
            return null;
          }
          visited.add(value);

          if (Array.isArray(value)) {
            for (const item of value) {
              const nestedResult = helper(item);
              if (nestedResult) {
                return nestedResult;
              }
            }
            return null;
          }

          for (const key of Object.keys(value)) {
            const nestedResult = helper(value[key]);
            if (nestedResult) {
              return nestedResult;
            }
          }

          return null;
        };

        return helper;
      })();

      for (const entry of clientIdEntries) {
        const candidateTexts = [
          entry.textPayload,
          entry.metadata?.textPayload,
          entry.data?.textPayload,
          entry.data?.message,
          entry.jsonPayload?.message,
          entry.jsonPayload?.textPayload,
          Array.isArray(entry.jsonPayload?.line)
            ? entry.jsonPayload.line.map((line) => line.logMessage || '').join('\n')
            : entry.jsonPayload?.line?.logMessage,
          Array.isArray(entry.protoPayload?.line)
            ? entry.protoPayload.line.map((line) => line.logMessage || '').join('\n')
            : entry.protoPayload?.line?.logMessage,
        ].filter((value) => typeof value === 'string' && value.trim().length > 0);

        for (const text of candidateTexts) {
          console.log('Extracted text candidate:', text);
          const candidateMatch = text.match(/Client ID:\s*([a-zA-Z0-9_-]+)/);
          if (candidateMatch?.[1]) {
            clientId = candidateMatch[1];
            break;
          }
        }

        if (!clientId) {
          const entryJson = typeof entry.toJSON === 'function' ? entry.toJSON() : entry;
          const nestedClientId = findClientIdDeep(entryJson);
          if (nestedClientId) {
            clientId = nestedClientId;
          }
        }

        if (clientId) {
          break;
        }
      }

      if (!clientId) {
        console.log('Could not extract Client ID from any log entries');
        return null;
      }

      console.log(`Found latest completion for client ${clientId}`);

      // Check if we've already sent notification for this client
      const clientDoc = await admin.firestore().collection('clients').doc(clientId).get();

      if (!clientDoc.exists) {
        console.log(`Client ${clientId} not found in database`);
        return null;
      }

      const clientData = clientDoc.data();

      // Check if notification was already sent
      if (clientData.scrapingNotificationSent === true) {
        console.log(`Notification already sent for client ${clientId}`);
        return {
          clientId,
          status: 'already_notified'
        };
      }

      // Check if scrapping field is false (completed)
      if (clientData.scrapping === true) {
        console.log(`Client ${clientId} scrapping field is still true, skipping`);
        return {
          clientId,
          status: 'scrapping_still_active'
        };
      }

      // Safeguard: Check if scrapedLinks is at least 99% of visitedUrls before sending notification
      try {
        const scrapedLinksPath = `clients/${clientId}/scrapedLinks.json`;
        const visitedUrlsPath = `clients/${clientId}/visitedUrls.json`;

        let scrapedLinks = null;
        let visitedUrls = null;
        let scrapedLinksExists = false;
        let visitedUrlsExists = false;

        try {
          scrapedLinks = await downloadFromStorage(scrapedLinksPath);
          scrapedLinksExists = true;
          console.log(`Loaded scrapedLinks.json: ${Array.isArray(scrapedLinks) ? scrapedLinks.length : 'invalid'} entries`);
        } catch (error) {
          console.log(`scrapedLinks.json not found or cannot be read for client ${clientId}: ${error.message}`);
          scrapedLinksExists = false;
        }

        try {
          visitedUrls = await downloadFromStorage(visitedUrlsPath);
          visitedUrlsExists = true;
          console.log(`Loaded visitedUrls.json: ${Array.isArray(visitedUrls) ? visitedUrls.length : 'invalid'} entries`);
        } catch (error) {
          console.log(`visitedUrls.json not found or cannot be read for client ${clientId}: ${error.message}`);
          visitedUrlsExists = false;
        }

        if (!scrapedLinksExists || !visitedUrlsExists) {
          console.log(`⚠️ One or both files missing (scrapedLinks: ${scrapedLinksExists}, visitedUrls: ${visitedUrlsExists}). Skipping safeguard check and proceeding with notification.`);
        } else {
          if (!Array.isArray(scrapedLinks) || !Array.isArray(visitedUrls)) {
            console.warn(`Invalid data format for client ${clientId}: scrapedLinks or visitedUrls is not an array. Skipping safeguard check and proceeding with notification.`);
          } else {
            const visitedUrlsCount = visitedUrls.length;
            const scrapedLinksCount = scrapedLinks.length;

            if (visitedUrlsCount === 0) {
              console.warn(`No visited URLs found for client ${clientId}. Skipping safeguard check and proceeding with notification.`);
            } else {
              const percentage = (visitedUrlsCount / scrapedLinksCount) * 100;
              const threshold = 98;

              console.log(`ScrapedLinks: ${scrapedLinksCount}, VisitedUrls: ${visitedUrlsCount}, Percentage: ${percentage.toFixed(2)}%`);

              if (percentage < threshold) {
                console.log(`⚠️ Safeguard check failed: scrapedLinks (${scrapedLinksCount}) is only ${percentage.toFixed(2)}% of visitedUrls (${visitedUrlsCount}), which is below the ${threshold}% threshold. Skipping notification.`);
                return {
                  clientId,
                  status: 'safeguard_check_failed',
                  scrapedLinksCount,
                  visitedUrlsCount,
                  percentage: percentage.toFixed(2),
                  threshold,
                  message: `scrapedLinks is only ${percentage.toFixed(2)}% of visitedUrls, below ${threshold}% threshold`
                };
              }

              console.log(`✅ Safeguard check passed: scrapedLinks (${scrapedLinksCount}) is ${percentage.toFixed(2)}% of visitedUrls (${visitedUrlsCount}), above the ${threshold}% threshold.`);
            }
          }
        }
      } catch (error) {
        console.error(`Error during safeguard check for client ${clientId}: ${error.message}. Proceeding with notification.`);
      }

      console.log(`✅ Sending onWebChange completion notification for client ${clientId}`);

      // Prepare and send email
      const emailData = {
        to: APP_ADMIN_EMAIL,
        message: {
          subject: `✅ Web Scraping Completed - Client ${clientId}`,
          html: getScrapingCompletionHtml(clientId, completionTime, clientData.name || 'Unknown'),
        },
      };

      await admin.firestore().collection('mail').add(emailData);

      // Mark notification as sent
      await clientDoc.ref.update({
        scrapingNotificationSent: true,
        scrapingOnWebChangeNotificationSentAt: FieldValue.serverTimestamp(),
        scrapingOnWebChangeCompletedDetectedAt: completionTime,
      });

      console.log(`✅ Sent onWebChange scraping completion notification for client ${clientId}`);

      return {
        clientId,
        completionTime: completionTime.toISOString(),
        minutesSinceCompletion,
        status: 'notification_sent'
      };

    } catch (error) {
      console.error('Error checking onWebChange completions:', error);
      throw error;
    }
  }
);

// HTML template for scraping completion email
function getScrapingCompletionHtml(clientId, completedAt, clientName) {
  const formattedDate = completedAt.toLocaleString('es-ES', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    timeZone: 'Europe/Madrid',
  });

  // Calculate inactivity duration
  const now = new Date();
  const inactivityMs = now - completedAt;
  const inactivityMinutes = Math.floor(inactivityMs / (60 * 1000));

  // ISO timestamp for debugging
  const isoTimestamp = completedAt.toISOString();

  const html = `
    <!DOCTYPE html>
    <html lang="es">
    <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Scraping Completed - ${clientId}</title>
        <style>
            body {
                font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif;
                background-color: #f5f5f7;
                margin: 0;
                padding: 0;
            }
            .container {
                max-width: 600px;
                margin: 20px auto;
                background: #FFFFFF;
                border-radius: 8px;
                box-shadow: 0 2px 8px rgba(0,0,0,0.1);
                overflow: hidden;
            }
            .header {
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                color: white;
                padding: 30px;
                text-align: center;
            }
            .header h1 {
                margin: 0;
                font-size: 28px;
                font-weight: 600;
            }
            .content {
                padding: 30px;
            }
            p {
                color: #202020;
                font-size: 16px;
                line-height: 1.6;
                margin: 10px 0;
            }
            .info-box {
                background: #f8f9fa;
                border-radius: 8px;
                padding: 20px;
                margin: 20px 0;
                border-left: 4px solid #667eea;
            }
            .info-row {
                display: flex;
                justify-content: space-between;
                padding: 10px 0;
                border-bottom: 1px solid #e9ecef;
            }
            .info-row:last-child {
                border-bottom: none;
            }
            .info-label {
                color: #6c757d;
                font-weight: 600;
                font-size: 14px;
            }
            .info-value {
                color: #212529;
                font-weight: 500;
                text-align: right;
                font-size: 14px;
            }
            .badge {
                display: inline-block;
                padding: 4px 12px;
                border-radius: 12px;
                font-size: 12px;
                font-weight: 600;
                background: #d4edda;
                color: #155724;
            }
            .timestamp-box {
                background: #fff3cd;
                border: 1px solid #ffeaa7;
                border-radius: 6px;
                padding: 12px;
                margin: 15px 0;
                font-family: 'Courier New', monospace;
                font-size: 12px;
                color: #856404;
                word-break: break-all;
            }
            .footer {
                background: #f8f9fa;
                text-align: center;
                padding: 20px;
                border-top: 1px solid #e9ecef;
            }
            .footer p {
                margin: 5px 0;
                font-size: 12px;
                color: #6c757d;
            }
            a {
                color: #667eea;
                text-decoration: none;
            }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <h1>✅ Scraping Completed</h1>
            </div>
            
            <div class="content">
                <p>The scraping and file creation process has been successfully completed:</p>
                
                <div class="info-box">
                    <div class="info-row">
                        <span class="info-label">📋 Client ID:</span>
                        <span class="info-value"><strong>${clientId}</strong></span>
                    </div>
                    <div class="info-row">
                        <span class="info-label">🏢 Client Name:</span>
                        <span class="info-value">${clientName}</span>
                    </div>
                    <div class="info-row">
                        <span class="info-label">⏰ Last File Created:</span>
                        <span class="info-value">${formattedDate}</span>
                    </div>
                    <div class="info-row">
                        <span class="info-label">⏱️ Inactivity Duration:</span>
                        <span class="info-value">${inactivityMinutes} minutes</span>
                    </div>
                    <div class="info-row">
                        <span class="info-label">✅ Status:</span>
                        <span class="info-value"><span class="badge">Ready for Vectorization</span></span>
                    </div>
                </div>
                
                <div class="timestamp-box">
                    <strong>📅 ISO Timestamp:</strong><br>
                    ${isoTimestamp}
                </div>
                
                <p style="background: #e7f3ff; padding: 15px; border-radius: 6px; border-left: 4px solid #2196F3;">
                    <strong>ℹ️ Next Steps:</strong> All files have been saved to Google Cloud Storage and are ready for the vectorization process.
                </p>
            </div>
            
            <div class="footer">
                <p>Un abrazo,<br><strong>El sistema de YoüthAI</strong></p>
                <a href="${process.env.APP_URL || `https://${process.env.GCLOUD_PROJECT}.web.app`}/" target="_blank">
                    <img src="https://firebasestorage.googleapis.com/v0/b/youthaidev.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=8cb7ef43-cfc2-4938-b9da-b7e56e802a8e" alt="Logo YoüthAI" width="100">
                </a>
                <p style="margin-top: 15px;">Copyright © ${new Date().getFullYear()} YoüthAI, All rights reserved.</p>
            </div>
        </div>
    </body>
    </html>
  `;

  return html;
}


function obfuscate(seed, plaintext) {
  const data = Buffer.from(plaintext, "utf8");
  const key = Buffer.from(seed, "utf8");
  const out = Buffer.alloc(data.length);

  let counter = 0;
  let block = Buffer.alloc(0);
  let bi = 0;

  for (let i = 0; i < data.length; i++) {
    if (bi >= block.length) {
      const c = Buffer.alloc(4);
      c.writeUInt32BE(counter++, 0);
      block = crypto.createHash("sha256").update(Buffer.concat([key, c])).digest(); // 32 bytes
      bi = 0;
    }
    out[i] = data[i] ^ block[bi++];
  }

  const obf = out.toString("base64");
  return `obf:${obf}`;
}

function deobfuscate(seed, cipherB64) {
  // Si NO empieza por "obf:", devolverlo tal cual (ya está desofuscado)
  if (!cipherB64.startsWith("obf:")) {
    return cipherB64;
  }
  // Quitar los primeros 4 caracteres ("obf:")
  const base64Data = cipherB64.substring(4);

  const data = Buffer.from(base64Data, "base64");
  const key = Buffer.from(seed, "utf8");
  const out = Buffer.alloc(data.length);

  let counter = 0;
  let block = Buffer.alloc(0);
  let bi = 0;

  for (let i = 0; i < data.length; i++) {
    if (bi >= block.length) {
      const c = Buffer.alloc(4);
      c.writeUInt32BE(counter++, 0);
      block = crypto.createHash("sha256").update(Buffer.concat([key, c])).digest();
      bi = 0;
    }
    out[i] = data[i] ^ block[bi++];
  }

  return out.toString("utf8");
}

/** =======================
 *  Live Chat Share
 *  - createOrRefreshChatShare (CALLABLE v1): (re)issues a stable, expiring,
 *    view-capped public link for a chat. Writes chatShares/{chatId}
 *    (a doc SEPARATE from chats/{chatId} so it never fires updateChat).
 *  - viewChatShare (PUBLIC v2 onRequest, behind Hosting rewrite /shared/**):
 *    renders the live chat server-side, enforcing expiry + the 25-view cap
 *    atomically, and excluding known link-preview crawlers from the count.
 *  ======================= */

const CHAT_SHARE_PATH_PATTERN = /^\/shared\/([^/?]+)\/?$/;

class ShareUnavailableError extends Error {
  constructor(reason) {
    super(reason);
    this.shareUnavailable = true;
  }
}

function chatShareDateFromFirestore(value) {
  if (!value) return null;
  if (typeof value.toDate === "function") return value.toDate();
  return new Date(value);
}

async function loadShareStateReadOnly(shareRef) {
  const shareSnap = await shareRef.get();
  const shareData = shareSnap.data() || {};
  return evaluateShareState({
    exists: shareSnap.exists,
    expiresAt: chatShareDateFromFirestore(shareData.expiresAt),
    viewCount: shareData.viewCount,
  });
}

// Título corto de un chat a partir de su primer mensaje. Solo para usuarios con sesión.
exports.generateChatTitle = onCall(
  { region: 'us-central1', secrets: [OPENAI_AEA_API_KEY], timeoutSeconds: 30 },
  async (request) => {
    if (!request.auth) throw new HttpsError('unauthenticated', 'Inicia sesión.');
    const prompt = request.data?.prompt;
    if (typeof prompt !== 'string' || !prompt.trim()) {
      throw new HttpsError('invalid-argument', 'prompt es obligatorio.');
    }
    const r = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${OPENAI_AEA_API_KEY.value()}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model: 'gpt-4o-mini',
        messages: [{ role: 'user', content: prompt.slice(0, 4000) }],
        max_tokens: 30,
      }),
    });
    const data = await r.json();
    if (!r.ok) throw new HttpsError('internal', 'No se pudo generar el título.');
    return { reply: data?.choices?.[0]?.message?.content ?? '' };
  }
);

exports.createOrRefreshChatShare = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Inicia sesión.");
  }

  const chatId = data?.chatId;
  if (!chatId || typeof chatId !== "string") {
    throw new functions.https.HttpsError("invalid-argument", "chatId es obligatorio.");
  }

  const chatSnap = await admin.firestore().collection("chats").doc(chatId).get();
  if (!chatSnap.exists) {
    throw new functions.https.HttpsError("not-found", "El chat no existe.");
  }
  if (chatSnap.data().userId !== context.auth.uid) {
    throw new functions.https.HttpsError("permission-denied", "No tienes permiso sobre este chat.");
  }

  const now = new Date();
  const expiresAt = new Date(now.getTime() + CHAT_SHARE_TTL_MS);

  await admin.firestore().collection("chatShares").doc(chatId).set({
    createdAt: Timestamp.fromDate(now),
    expiresAt: Timestamp.fromDate(expiresAt),
    viewCount: 0,
  });

  return { url: `https://${hosting_domain.value()}/shared/${chatId}` };
});

exports.viewChatShare = onRequest(
  {
    secrets: [CHAT_MASTER_KEY],
    invoker: "public",
    cors: true,
  },
  async (req, res) => {
    res.set("Content-Type", "text/html; charset=utf-8");

    const match = CHAT_SHARE_PATH_PATTERN.exec(req.path || "");
    if (!match) {
      res.status(404).send(renderUnavailableHtml());
      return;
    }
    const chatId = decodeURIComponent(match[1]);
    const shareRef = admin.firestore().collection("chatShares").doc(chatId);
    const crawler = isCrawler(req.headers["user-agent"] || "");

    try {
      if (crawler) {
        // Crawlers/unfurlers must NOT increment viewCount, but still get a
        // valid preview when the share is not expired/exhausted/missing.
        const state = await loadShareStateReadOnly(shareRef);
        if (!state.ok) {
          res.status(410).send(renderUnavailableHtml());
          return;
        }
      } else {
        try {
          await admin.firestore().runTransaction(async (t) => {
            const shareSnap = await t.get(shareRef);
            const shareData = shareSnap.data() || {};
            const state = evaluateShareState({
              exists: shareSnap.exists,
              expiresAt: chatShareDateFromFirestore(shareData.expiresAt),
              viewCount: shareData.viewCount,
            });
            if (!state.ok) {
              throw new ShareUnavailableError(state.reason);
            }
            t.update(shareRef, { viewCount: (shareData.viewCount || 0) + 1 });
          });
        } catch (txnError) {
          if (txnError instanceof ShareUnavailableError) {
            res.status(410).send(renderUnavailableHtml());
            return;
          }
          throw txnError;
        }
      }

      const chatSnap = await admin.firestore().collection("chats").doc(chatId).get();
      if (!chatSnap.exists) {
        // Share is valid but the underlying chat was deleted.
        res.status(410).send(renderUnavailableHtml());
        return;
      }

      const chat = chatSnap.data();
      const seed = `${CHAT_MASTER_KEY.value()}-${chat.userId}`;
      const messages = (chat.messages || [])
        .slice()
        .sort((a, b) => {
          const aTime = chatShareDateFromFirestore(a.date);
          const bTime = chatShareDateFromFirestore(b.date);
          return (aTime ? aTime.getTime() : 0) - (bTime ? bTime.getTime() : 0);
        })
        .map((message) => ({
          isAgent: message.role !== "user",
          text: deobfuscate(seed, message.content || ""),
          time: chatShareDateFromFirestore(message.date),
        }));

      const html = renderChatShareHtml({
        title: deobfuscate(seed, chat.title || ""),
        createdAt: chatShareDateFromFirestore(chat.createdate) || new Date(),
        messages,
      });

      res.status(200).send(html);
    } catch (error) {
      console.error(`viewChatShare failed for chatId=${chatId}:`, error);
      res.status(500).send(renderUnavailableHtml());
    }
  }
);


exports.onContactCreated = onDocumentCreated('contacts/{contactId}', async (event) => {
  const snapshot = event.data;
  if (!snapshot) return;

  const contactData = snapshot.data();
  // contactData tiene { name, surname, email, message, createdAt }

  if (!contactData.email) {
    console.error("Contact form without email, skipping.");
    return;
  }

  try {
    const userName = `${contactData.name || ''} ${contactData.surname || ''}`.trim();

    // 1. Email al USUARIO (Recibo)
    const userMailDoc = {
      to: [contactData.email],
      message: {
        subject: contactData.category
          ? "Hemos recibido tu solicitud de soporte - YoüthAI"
          : "Hemos recibido tu mensaje - YoüthAI",
        html: getContactReceiptHtml(userName, contactData),
      },
    };

    // 2. Email al ADMIN (Aviso)
    // Se envía a youthAI@ayudaenaccion.org como pidió el usuario
    const adminMailDoc = {
      to: [APP_ADMIN_EMAIL],
      message: {
        subject: `Nuevo contacto en YoüthAI: ${userName}${contactData.category ? ` [${contactData.category}]` : ''}`,
        html: getContactAdminNotificationHtml(contactData),
      },
    };

    // Escribimos en la colección 'mail' para que la extensión envíe los correos
    await admin.firestore().collection("mail").add(userMailDoc);
    await admin.firestore().collection("mail").add(adminMailDoc);

    console.log(`Contact confirmation and admin notification queued for ${contactData.email}`);

  } catch (error) {
    console.error("Error processing onContactCreated:", error);
  }
});

function getContactReceiptHtml(userName, data = {}) {
  // Soporte técnico (E001): el remitente recibe el resumen de su ticket
  // (categoría + mensaje) con el mismo estilo de bloque que el aviso al admin.
  const isSupport = Boolean(data.category);
  const labelStyle = 'font-weight: bold; display: block; margin-top: 10px; color: #555;';
  const valueStyle = 'background: #fff; padding: 8px; border: 1px solid #ddd; border-radius: 4px; display: block; margin-top: 4px; white-space: pre-wrap;';
  const detailBlock = isSupport ? `
        <div class="body-text">
          <div style="background: #f5f5f5; padding: 15px; border-radius: 8px;">
            <span style="${labelStyle}">Tipo de problema:</span>
            <span style="${valueStyle}">${data.category}</span>
            ${data.message ? `
            <span style="${labelStyle}">Tu mensaje:</span>
            <span style="${valueStyle}">${data.message}</span>` : ''}
          </div>
        </div>` : '';
  return `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>¡Mensaje Recibido!</title>
      <link href="https://fonts.googleapis.com/css?family=Montserrat:700,400&display=swap" rel="stylesheet">
      <link href="https://fonts.googleapis.com/css?family=Open+Sans:400&display=swap" rel="stylesheet">
      <style>
        body {
          background: #f7fbfc;
          font-family: 'Open Sans', Arial, sans-serif;
          margin: 0;
          padding: 0;
        }
        .container {
          max-width: 410px;
          margin: 28px auto;
          background: #f7fbfc;
          box-shadow: 0 4px 24px rgba(38,150,243,0.06);
          padding: 34px 0 24px;
          box-sizing: border-box;
        }
        .logo img {
          height: 34px;
          display: block;
          margin: 0 auto 16px;
        }
        .main-title {
          text-align: center;
          font-size: 1.5rem;
          font-weight: 700;
          margin-bottom: 6px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .emoji {
          font-size: 1.3rem;
          vertical-align: middle;
        }
        .subtitle {
          text-align: center;
          font-size: 1.15rem;
          font-weight: 700;
          margin-bottom: 20px;
          font-family: 'Montserrat', Arial, sans-serif;
        }
        .body-text {
          color: #212121;
          font-size: 13px;
          margin: 0 0 22px;
          padding: 0 30px;
          text-align: left;
          line-height: 1.5;
        }
        .footer-bar {
          border-top: 1px solid #e2e3e5;
          margin: 32px 24px 22px;
        }
        .footer, .footer-logo {
          text-align: center;
          font-size: 12px;
          color: #757575;
          margin-bottom: 10px;
        }
        .footer-logo img {
          height: 22px;
        }
      </style>
    </head>
    <body>
      <div class="container">
        <div class="logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo" />
        </div>
        <h1 class="main-title">Hola ${userName} <span class="emoji">👋🏾</span></h1>
        <h2 class="subtitle">${isSupport ? '¡Hemos recibido tu solicitud de soporte!' : '¡Hemos recibido tu solicitud de contacto!'}</h2>

        <div class="body-text">
          ¡Gracias por escribirnos! Hemos recibido tu mensaje correctamente.
          <br><br>
          Nos pondremos en contacto contigo lo antes posible para atender tu consulta.
        </div>
        ${detailBlock}

        <div class="body-text">
          ¡Un abrazo!
        </div>

        <div class="footer-bar"></div>
        <div class="footer">El equipo de YoüthAI</div>
        <div class="footer-logo">
          <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo_youthai_header.png?alt=media&token=0738bdec-df27-4dbe-97f7-cacb2e1d6698" alt="YoüthAI Logo Footer" />
        </div>
        <div class="footer">
          Copyright © ${new Date().getFullYear()} YoüthAI | Todos los derechos reservados | Sede: 294.70 Madrid
        </div>
        <div style="text-align:center; margin-bottom:14px;">
           <img src="https://firebasestorage.googleapis.com/v0/b/youthai-64487.firebasestorage.app/o/logo-youthai-chat.png?alt=media&token=99b031db-5118-485f-9b83-99eb2898383c" 
               alt="Logo YouthAI Chat" 
               style="height:32px; width:auto; margin-top:4px;"/>
        </div>
      </div>
    </body>
    </html>
  `;
}

function getContactAdminNotificationHtml(data) {
  const userName = `${data.name || ''} ${data.surname || ''}`.trim();
  const email = data.email || 'No especificado';
  const message = data.message || ''; // Escapar si fuera necesario por seguridad, aunque emails suelen sanitizar
  // Soporte técnico (E001): categoría y página de origen, solo si vienen en el doc
  const extraRows = [
    data.category ? `
        <span class="label">Tipo de problema:</span>
        <span class="value">${data.category}</span>` : '',
    data.originPage ? `
        <span class="label">Página de origen:</span>
        <span class="value">${data.originPage}</span>` : '',
  ].join('');

  return `
    <!DOCTYPE html>
    <html lang="es">
    <head>
      <meta charset="UTF-8" />
      <title>Nuevo Contacto</title>
      <link href="https://fonts.googleapis.com/css2?family=Montserrat:wght@400;700&family=Open+Sans:wght@400;700&display=swap" rel="stylesheet" />
      <style>
        body { background: #fff; font-family: 'Open Sans', Arial, sans-serif; margin: 20px; color: #333; }
        h1 { font-family: 'Montserrat', sans-serif; color: #E65100; }
        .data-block { background: #f5f5f5; padding: 15px; border-radius: 8px; margin-top: 10px; }
        .label { font-weight: bold; display: block; margin-top: 10px; color: #555; }
        .value { background: #fff; padding: 8px; border: 1px solid #ddd; border-radius: 4px; display: block; margin-top: 4px; white-space: pre-wrap; }
      </style>
    </head>
    <body>
      <h1>🔔 Nuevo Contacto en YoüthAI</h1>
      <p>Una nueva persona ha rellenado el formulario de contacto.</p>
      
      <div class="data-block">
        <span class="label">Nombre:</span>
        <span class="value">${userName}</span>

        <span class="label">Email:</span>
        <span class="value"><a href="mailto:${email}">${email}</a></span>
${extraRows}
        <span class="label">Mensaje:</span>
        <span class="value">${message}</span>
      </div>
    </body>
    </html>
  `;
}


// Scheduled function to check for scraping completions daily (Iterates clients)
exports.checkScrapingCompletionDaily = onSchedule(
  {
    schedule: 'every 1 hours',
    timeZone: 'Europe/Madrid',
    memory: '256MiB',
    timeoutSeconds: 540,
    region: 'us-central1',
  },
  async (event) => {
    try {
      console.log('Running daily check for scraping completions...');

      const clientsSnapshot = await admin.firestore()
        .collection('clients')
        .where('scrapingNotificationSent', '==', false)
        .where('scrapping', '==', false)
        .get();

      if (clientsSnapshot.empty) {
        console.log('No clients pending scraping notification.');
        return;
      }

      console.log(`Found ${clientsSnapshot.size} clients pending notification.`);

      for (const doc of clientsSnapshot.docs) {
        const clientId = doc.id;
        const clientData = doc.data();

        console.log(`Checking client ${clientId}...`);

        try {
          const scrapedLinksPath = `clients/${clientId}/scrapedLinks.json`;
          const visitedUrlsPath = `clients/${clientId}/visitedUrls.json`;

          let scrapedLinks = null;
          let visitedUrls = null;
          let scrapedLinksExists = false;
          let visitedUrlsExists = false;

          try {
            scrapedLinks = await downloadFromStorage(scrapedLinksPath);
            scrapedLinksExists = true;
          } catch (error) {
            console.log(`scrapedLinks.json missing for ${clientId}: ${error.message}`);
          }

          try {
            visitedUrls = await downloadFromStorage(visitedUrlsPath);
            visitedUrlsExists = true;
          } catch (error) {
            console.log(`visitedUrls.json missing for ${clientId}: ${error.message}`);
          }

          let percentagePassed = false;

          // Check 1: Percentage Check (if files exist)
          if (scrapedLinksExists && visitedUrlsExists) {
            if (Array.isArray(scrapedLinks) && Array.isArray(visitedUrls) && visitedUrls.length > 0) {
              const percentage = (visitedUrls.length / scrapedLinks.length) * 100;
              console.log(`Client ${clientId}: Scraped ${visitedUrls.length}/${scrapedLinks.length} (${percentage.toFixed(2)}%)`);

              if (percentage >= 99.5) {
                percentagePassed = true;
              }
            } else {
              console.log(`Invalid files or empty visitedUrls for ${clientId}.`);
            }
          } else {
            console.log(`Files missing for ${clientId}.`);
          }

          if (percentagePassed) {
            console.log(`✅ Client ${clientId} scraping confirmed complete (Percentage >= 98%). Sending notification.`);

            // Send email
            const emailData = {
              to: APP_ADMIN_EMAIL,
              message: {
                subject: `✅ Web Scraping Completed (Daily Check) - Client ${clientId}`,
                html: getScrapingCompletionHtml(clientId, new Date(), clientData.name || 'Unknown'),
              },
            };

            await admin.firestore().collection('mail').add(emailData);

            await doc.ref.update({
              scrapingNotificationSent: true,
            });
          } else {
            // Check 2: Fallback (Inactivity Check)
            console.log(`Client ${clientId} not complete via percentage. Checking logs for inactivity...`);

            try {
              const logging = new Logging();
              const logFilter = `
                  resource.type="cloud_run_revision"
                  textPayload=~"Client ID: ${clientId}"
                `;

              const [entries] = await logging.getEntries({
                filter: logFilter,
                pageSize: 1,
                orderBy: 'timestamp desc',
              });

              if (entries.length > 0) {
                const lastEntry = entries[0];
                const lastActivityDate = lastEntry.metadata.timestamp?.toDate?.() || new Date(lastEntry.metadata.timestamp);

                if (isNaN(lastActivityDate.getTime())) {
                  console.warn(`Invalid timestamp for client ${clientId} logs. Skipping.`);
                  continue;
                }

                const now = new Date();
                const oneHourAgo = new Date(now.getTime() - 60 * 60 * 1000);

                console.log(`Client ${clientId} last log at: ${lastActivityDate.toISOString()}`);

                if (lastActivityDate < oneHourAgo) {
                  console.log(`✅ Client ${clientId} inactive for > 1 hour. Sending fallback notification.`);

                  // Send email
                  const emailData = {
                    to: APP_ADMIN_EMAIL,
                    message: {
                      subject: `✅ Web Scraping Completed (Fallback) - Client ${clientId}`,
                      html: getScrapingCompletionHtml(clientId, lastActivityDate, clientData.name || 'Unknown'),
                    },
                  };

                  await admin.firestore().collection('mail').add(emailData);

                  // Update client
                  await doc.ref.update({
                    scrapingNotificationSent: true,
                  });
                } else {
                  console.log(`Client ${clientId} still active (Last log < 1 hour ago). Skipping.`);
                }
              } else {
                console.log(`No logs found for client ${clientId}. Skipping.`);
              }
            } catch (logError) {
              console.error(`Error querying logs for ${clientId}:`, logError);
            }
          }

        } catch (err) {
          console.error(`Error checking client ${clientId}:`, err);
        }
      }
      console.log('Daily scraping completion check finished.');
    } catch (error) {
      console.error('Error in checkScrapingCompletionDaily:', error);
    }
  }
);

exports.httpEncryptReceive = onRequest(
  {
    secrets: [CHAT_MASTER_KEY],
    invoker: 'public',
    cors: true
  },

  async (req, res) => {
    // shortcut: every signed-in user receives the shared chat key (the app derives
    // `${key}-${uid}` from it); per-user keys need a re-encryption of stored chats.
    if (!(await usuarioDeLaPeticion(req))) return res.status(401).send('Inicia sesión.');
    res.send(CHAT_MASTER_KEY.value());
  }
);

exports.checkCompletitionOnWeb = onSchedule(
  {
    schedule: 'every 60 minutes', // Check every hour
    timeZone: 'Europe/Madrid',
    memory: '1GiB', // Need memory to load JSONs
    timeoutSeconds: 540,
    secrets: [OPENAI_AEA_API_KEY, PINECONE_AEA_API_KEY], // Assuming these might be needed if extend, but for now just basic logic
  },
  async (event) => {
    console.log('Running checkCompletitionOnWeb to detect stagnant scraping jobs...');

    try {
      // 1. Get all clients currently scraping
      const clientsSnapshot = await admin.firestore().collection('clients')
        .where('scrapping', '==', true)
        .get();

      if (clientsSnapshot.empty) {
        console.log('No clients are currently scraping.');
        return null; // Exit if no active jobs
      }

      console.log(`Found ${clientsSnapshot.size} clients currently scraping.`);

      const now = new Date();

      // 2. Iterate through each client
      for (const doc of clientsSnapshot.docs) {
        const clientId = doc.id;
        const clientData = doc.data();

        console.log(`Checking client ${clientId}...`);

        try {
          // 3. Get file paths
          const scrapedLinksPath = `clients/${clientId}/scrapedLinks.json`;
          const visitedUrlsPath = `clients/${clientId}/visitedUrls.json`;

          // 4. Download and parse files to calculate percentage
          let scrapedLinksCount = 0;
          let visitedUrlsCount = 0;

          // Helper to safely get count
          const getCount = async (path) => {
            try {
              const data = await downloadFromStorage(path);
              return Array.isArray(data) ? data.length : 0;
            } catch (e) {
              console.warn(`Could not read ${path} for client ${clientId}: ${e.message}`);
              return 0;
            }
          };

          scrapedLinksCount = await getCount(scrapedLinksPath);
          visitedUrlsCount = await getCount(visitedUrlsPath);

          if (scrapedLinksCount === 0) {
            console.log(`Client ${clientId} has 0 scraped links. Skipping percentage check.`);
            continue; // Cannot calc percentage yet
          }

          // 5. Calculate Percentage
          // Logic followed from checkOnWebChangeCompletion: (visited / scraped) * 100
          const currentPercentage = (visitedUrlsCount / scrapedLinksCount) * 100;
          console.log(`Client ${clientId}: ${currentPercentage.toFixed(2)}% completed (${visitedUrlsCount}/${scrapedLinksCount})`);

          // 6. Check Stagnation
          const stagnationData = clientData.scrapingStagnationData || {};
          const lastPercentage = stagnationData.percentage;
          const lastTimestamp = stagnationData.timestamp ? stagnationData.timestamp.toDate() : null;

          if (lastPercentage !== undefined && Math.abs(currentPercentage - lastPercentage) < 0.1) {
            // Percentages are effectively equal (stagnant)
            if (lastTimestamp) {
              const diffHours = (now - lastTimestamp) / (1000 * 60);
              console.log(`Client ${clientId} has been stagnant for ${diffHours.toFixed(2)} hours at ${currentPercentage.toFixed(2)}%`);

              if (diffHours >= 2) {
                // > 2 Hours of stagnation -> ERROR
                console.warn(`Client ${clientId} STAGNANT > 2 HOURS. Marking as error.`);

                await doc.ref.update({
                  scrapping: false,
                  scrapingStatus: 'stagnant',
                  scrapingError: `Scraping stalled at ${currentPercentage.toFixed(2)}% for over 2 hours.`,
                  lastScraping: FieldValue.serverTimestamp(),
                  // Clear stagnation data so it doesn't trigger again immediately if restarted manually without clearing
                  scrapingStagnationData: FieldValue.delete()
                });
                continue; // Done with this client
              }
            }
            // If stagnant but < 2 hours, we do nothing (keep original timestamp)
          } else {
            // Percentage changed (or first run) -> Create/Update baseline
            console.log(`Client ${clientId} progress changed (or init). Updating stagnation baseline.`);
            await doc.ref.update({
              scrapingStagnationData: {
                percentage: currentPercentage,
                timestamp: Timestamp.fromDate(now)
              }
            });
          }

        } catch (err) {
          console.error(`Error processing client ${clientId} in checkCompletitionOnWeb:`, err);
        }
      }

    } catch (error) {
      console.error('Error in checkCompletitionOnWeb:', error);
    }
    return null;
  }
);


/** =======================================================================
 *  BUSCADOR DE EMPLEO (perfil joven · "05 · CREAR — Empleo (buscador)")
 *  Proxy autenticado contra InfoJobs: las credenciales no salen del servidor
 *  y el cliente ve las ofertas en directo (no el espejo de config/infojobs,
 *  que se refresca cada 3h y no tiene los campos de los filtros).
 *  ======================================================================= */

exports.searchJobs = onCall(
  {
    region: 'us-central1',
    secrets: [INFOJOBS_API_KEY, INFOJOBS_CLIENT_ID],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Inicia sesión.');
    }

    const params = buildSearchParams(request.data || {});

    try {
      const response = await axios.get(INFOJOBS_SEARCH_URL, {
        params,
        paramsSerializer: { indexes: null }, // province=a&province=b, no province[]=a
        headers: {
          Accept: 'application/json',
          Authorization: infojobsAuthHeader(INFOJOBS_CLIENT_ID.value(), INFOJOBS_API_KEY.value()),
        },
        timeout: 20000,
      });
      return mapSearchResponse(response.data);
    } catch (error) {
      console.error('searchJobs error', {
        params,
        status: error.response?.status,
        body: error.response?.data,
        message: error.message,
      });
      if (error.response?.status === 429) {
        throw new HttpsError('resource-exhausted', 'Demasiadas búsquedas seguidas. Inténtalo en unos segundos.');
      }
      throw new HttpsError('unavailable', 'No se han podido cargar las ofertas ahora mismo.');
    }
  }
);

exports.getJobDetail = onCall(
  {
    region: 'us-central1',
    secrets: [INFOJOBS_API_KEY, INFOJOBS_CLIENT_ID],
    timeoutSeconds: 60,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Inicia sesión.');
    }

    const offerId = typeof request.data?.id === 'string' ? request.data.id.trim() : '';
    if (!offerId || offerId.length > 100 || !/^[A-Za-z0-9_-]+$/.test(offerId)) {
      throw new HttpsError('invalid-argument', 'Identificador de oferta no válido.');
    }

    try {
      const response = await axios.get(`${INFOJOBS_DETAIL_URL}/${offerId}`, {
        headers: {
          Accept: 'application/json',
          Authorization: infojobsAuthHeader(INFOJOBS_CLIENT_ID.value(), INFOJOBS_API_KEY.value()),
        },
        timeout: 20000,
      });
      return mapDetail(response.data);
    } catch (error) {
      console.error('getJobDetail error', {
        offerId,
        status: error.response?.status,
        message: error.message,
      });
      if (error.response?.status === 404) {
        throw new HttpsError('not-found', 'Esta oferta ya no está disponible.');
      }
      throw new HttpsError('unavailable', 'No se ha podido cargar el detalle de la oferta.');
    }
  }
);

/**
 * "08 · COMPARTIR con orientador/a": la persona joven escribe el correo con el
 * que su orientador/a está de alta y le llega la oportunidad por correo.
 *
 * El correo que escribe solo sirve para buscar a la persona orientadora; el
 * envío va a la dirección que tiene en YoüthAI, así el formulario no manda
 * correos a direcciones cualesquiera. La oportunidad se lee de la colección de
 * quien llama, nunca de un id de usuario que llegue en la petición.
 */
exports.shareOpportunityWithOrientator = onCall(
  { region: 'us-central1', timeoutSeconds: 30 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Inicia sesión para compartir tus oportunidades.');
    }

    const opportunityId = typeof request.data?.opportunityId === 'string'
      ? request.data.opportunityId.trim()
      : '';
    // Las formaciones guardadas llevan "@" en el id (titulo@centro@modalidad).
    if (!shareOpportunity.isValidOpportunityId(opportunityId)) {
      throw new HttpsError('invalid-argument', 'No encontramos esa oportunidad.');
    }
    if (!shareOpportunity.isValidEmail(request.data?.email)) {
      throw new HttpsError(
        'invalid-argument',
        'El correo no tiene un formato válido. Revisa que incluya @ y un dominio, por ejemplo nombre@centro.es.'
      );
    }

    const db = admin.firestore();
    const [opportunitySnap, studentSnap, matches] = await Promise.all([
      db.doc(`users/${uid}/opportunities/${opportunityId}`).get(),
      db.doc(`users/${uid}`).get(),
      db.collection('users')
        .where('email', 'in', shareOpportunity.emailCandidates(request.data.email))
        .limit(10)
        .get(),
    ]);

    if (!opportunitySnap.exists) {
      throw new HttpsError('not-found', 'No encontramos esa oportunidad.');
    }

    // Se comparte con cualquier correo: si es de una orientadora de YoüthAI,
    // con su correo de alta y su nombre.
    const orientator = shareOpportunity.pickOrientator(matches.docs.map((d) => d.data()));
    const recipient = shareOpportunity.recipientFor(orientator, request.data.email);

    // Tope diario por persona: al escribir a cualquier dirección, que no sirva
    // para mandar spam.
    const today = new Date().toISOString().slice(0, 10);
    const allowed = await db.runTransaction(async (tx) => {
      const ref = db.doc(`shareLimits/${uid}`);
      const next = shareOpportunity.nextShareCount((await tx.get(ref)).data(), today);
      if (next) tx.set(ref, next);
      return next !== null;
    });
    if (!allowed) {
      throw new HttpsError(
        'resource-exhausted',
        'Has compartido muchas oportunidades hoy. Vuelve a intentarlo mañana.'
      );
    }

    const orientatorName = recipient.name;
    const studentName = shareOpportunity.fullName(studentSnap.data());

    await db.collection('mail').add({
      to: [recipient.to],
      message: {
        subject: shareOpportunity.shareSubject(studentName),
        html: shareOpportunity.buildShareEmailHtml({
          orientatorName,
          studentName,
          opportunity: opportunitySnap.data(),
          message: request.data?.message,
        }),
      },
    });

    // La tarjeta pasa a "Compartida con … · hace un momento" sola: la lista
    // escucha este documento.
    const sharedAt = new Date().toISOString();
    await opportunitySnap.ref.update({
      sharedByName: orientatorName || recipient.to,
      sharedWithEmail: recipient.to,
      sharedAt,
    });

    return { orientatorName: orientatorName || recipient.to, sharedAt };
  }
);

// ---- EQUIPO DE ORIENTACIÓN (Figma OS01–OS13) ----
// proyectos/{p}/ambitos/{a}/participantes y /envios; la lógica, en orientacion.js.

// NOT_FOUND (5): el joven aún no tiene vinculación, o el envío se quitó del registro.
function ignorarSiNoExiste(error) {
  if (error.code !== 5) throw error;
}

/**
 * La vinculación de cada joven con su equipo de orientación: se crea
 * pendiente al tener proyecto y ámbito, refleja su perfil (y el permiso de ver
 * sus oportunidades) sin tocar el estado, vuelve a pendiente en el ámbito
 * nuevo si cambia de centro o municipio, y se borra si deja el proyecto o se
 * da de baja.
 */
exports.sincronizarParticipante = onDocumentWritten('users/{userId}', async (event) => {
  const uid = event.params.userId;
  const antes = event.data?.before?.data();
  const despues = event.data?.after?.data();
  if (orientacion.claveParticipante(uid, antes) === orientacion.claveParticipante(uid, despues)) return;

  const db = admin.firestore();
  // Los eventos pueden llegar repetidos o desordenados: manda el doc de ahora.
  const actual = (await db.doc(`users/${uid}`).get()).data();
  const ambito = orientacion.ambitoDelJoven(actual);
  const ruta = ambito ? orientacion.rutaParticipante(ambito, uid) : null;

  const viejas = new Set([antes, despues]
    .map((u) => orientacion.ambitoDelJoven(u))
    .filter(Boolean)
    .map((a) => orientacion.rutaParticipante(a, uid)));
  viejas.delete(ruta);
  // Se leen antes de borrarlas: la nueva guarda la de antes (Cancelar solicitud).
  const previas = await Promise.all([...viejas].map((r) => db.doc(r).get()));
  await Promise.all(previas.map((s) => s.ref.delete()));
  const previa = previas.find((s) => s.exists);
  if (!ruta) return;

  const ref = db.doc(ruta);
  const [catalogo, vinculacion] = await Promise.all([
    db.doc(orientacion.catalogoDelAmbito(ambito)).get(),
    ref.get(),
  ]);
  const perfil = orientacion.perfilParticipante(
    uid, actual, ambito, String(catalogo.get('nombre') ?? ''), String(catalogo.get('provincia') ?? ''));
  if (vinculacion.exists) {
    await ref.update(perfil);
    return;
  }
  const oportunidades = await db.collection(`users/${uid}/opportunities`).get();
  const nueva = orientacion.participanteTrasCambio(
    orientacion.participanteNuevo(perfil, actual, oportunidades.docs.map((d) => d.data()), new Date()),
    previa?.data(), previa?.ref.path, ruta);
  // ALREADY_EXISTS (6): la ha creado otro evento a la vez; su estado se respeta.
  await ref.create(nueva).catch((error) => {
    if (error.code !== 6) throw error;
    return ref.update(perfil);
  });
});

/**
 * Cada escritura en Mis oportunidades de un joven: contadores y última
 * actividad de su vinculación y, si cambió el estado de una recibida, el suyo
 * en el envío del equipo (si el envío sigue en el registro).
 */
exports.sincronizarOportunidadJoven = onDocumentWritten(
  'users/{userId}/opportunities/{opportunityId}',
  async (event) => {
    const uid = event.params.userId;
    const antes = event.data?.before?.data();
    const despues = event.data?.after?.data();
    const db = admin.firestore();
    const tareas = [];

    const ambito = orientacion.ambitoDelJoven((await db.doc(`users/${uid}`).get()).data());
    const vinculacion = ambito ? await db.doc(orientacion.rutaParticipante(ambito, uid)).get() : null;
    if (vinculacion?.exists) {
      // shortcut: relee todas las del joven en cada escritura (son pocas); con cientos, llevar contadores incrementales.
      const todas = await db.collection(`users/${uid}/opportunities`).get();
      const cambios = { oportunidades: orientacion.contadoresOportunidades(todas.docs.map((d) => d.data())) };
      // El borrado nocturno de las inactivas no es actividad del joven.
      if (despues || !orientacion.debePurgarse(antes, new Date())) {
        cambios.ultimaActividad = FieldValue.serverTimestamp();
      }
      tareas.push(vinculacion.ref.update(cambios).catch(ignorarSiNoExiste));
    }

    // Desactivado/a o rechazado/a: el equipo deja de ver sus estados (OS11).
    const rutaEnvio = vinculacion?.get('estado') === 'activa' ? orientacion.envioACambiar(antes, despues, ambito) : null;
    if (rutaEnvio) {
      tareas.push((async () => {
        const envio = await db.doc(rutaEnvio).get();
        // Solo un envío en el que figura: la ruta de `envio` la puede escribir el joven.
        if (!envio.get(new FieldPath('destinatarios', uid))) return;
        await envio.ref.update(
          new FieldPath('destinatarios', uid, 'estado'), orientacion.estadoOportunidad(despues),
          new FieldPath('destinatarios', uid, 'estadoEl'), FieldValue.serverTimestamp(),
        );
      })().catch(ignorarSiNoExiste));
    }
    await Promise.all(tareas);
  }
);

/**
 * OS06–OS08 · El equipo de orientación envía una oportunidad a participantes
 * con la vinculación activa: un doc de envío por ámbito
 * (proyectos/{p}/ambitos/{a}/envios/{grupo}) y una copia en las «Recibidas»
 * de cada joven. Con `grupo` («Compartir con más») añade destinatarios a un
 * envío propio. Los uids que llegan solo valen tras comprobar su vinculación.
 */
exports.compartirOportunidad = onCall(
  { region: 'us-central1', timeoutSeconds: 60 },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Inicia sesión para enviar oportunidades.');
    }
    const entrada = orientacion.leerEnvio(request.data);
    if (entrada.error) throw new HttpsError('invalid-argument', entrada.error);

    const db = admin.firestore();
    const yo = (await db.doc(`users/${uid}`).get()).data();
    if (yo?.role !== 'Orientador') {
      throw new HttpsError('permission-denied', 'Solo el equipo de orientación puede enviar oportunidades.');
    }
    const misAmbitos = orientacion.ambitosDelOrientador(yo);
    const nombreYo = shareOpportunity.fullName(yo);

    // Cada destinatario, con la vinculación activa en uno de mis ámbitos.
    const ids = entrada.destinatarios;
    const usuarios = await db.getAll(...ids.map((id) => db.doc(`users/${id}`)));
    const ambitos = usuarios.map((s) => orientacion.ambitoDelJoven(s.data()));
    const vinculaciones = ambitos.every((a) => orientacion.enAmbitos(a, misAmbitos))
      ? await db.getAll(...ambitos.map((a, i) => db.doc(orientacion.rutaParticipante(a, ids[i]))))
      : [];
    if (vinculaciones.length !== ids.length || vinculaciones.some((v) => v.get('estado') !== 'activa')) {
      throw new HttpsError(
        'permission-denied',
        'Alguna de las personas elegidas no tiene la vinculación activa con tu equipo. Actualiza la lista y vuelve a intentarlo.'
      );
    }
    const destinatarios = vinculaciones.map((v, i) => ({
      uid: ids[i], ambito: ambitos[i], participante: v.data(), usuario: usuarios[i].data(),
    }));

    // «Compartir con más»: la oportunidad, la fecha y el mensaje son los del envío.
    const grupo = entrada.grupo || db.collection('proyectos').doc().id;
    const existentes = new Map();
    let base = null;
    if (entrada.grupo) {
      const docs = await db.getAll(...misAmbitos.map((a) => db.doc(orientacion.rutaEnvio(a, grupo))));
      const delGrupo = orientacion.envioDelGrupo(docs.map((d) => d.data()), uid);
      if (delGrupo.error === 'not-found') {
        throw new HttpsError('not-found', 'No encontramos ese envío. Puede que se haya quitado del registro.');
      }
      if (delGrupo.error) {
        throw new HttpsError('permission-denied', 'Solo puedes ampliar tus propios envíos.');
      }
      base = delGrupo.base;
      docs.filter((d) => d.exists).forEach((d) => existentes.set(d.ref.path, d.data()));
    }
    const oportunidad = base ? base.oportunidad : entrada.oportunidad;

    // Quien ya lo tiene, en este envío o en otro del equipo, no se duplica.
    const idCopia = orientacion.idCopia(oportunidad, grupo);
    const candidatos = destinatarios.filter(
      (d) => !Object.hasOwn(existentes.get(orientacion.rutaEnvio(d.ambito, grupo))?.destinatarios ?? {}, d.uid)
    );
    const suyas = candidatos.length
      ? await db.getAll(...candidatos.map((d) => db.doc(`users/${d.uid}/opportunities/${idCopia}`)))
      : [];
    const nuevos = candidatos.filter((_, i) => !orientacion.yaRecibida(suyas[i].data()));
    const copias = suyas.filter((s) => !orientacion.yaRecibida(s.data()));
    if (!nuevos.length) return { grupo, enviados: 0, nombres: [] };

    // Tope diario por persona, contado en destinatarios.
    const hoy = new Date().toISOString().slice(0, 10);
    const permitido = await db.runTransaction(async (tx) => {
      const ref = db.doc(`shareLimits/orientacion_${uid}`);
      const next = shareOpportunity.nextShareCount(
        (await tx.get(ref)).data(), hoy, nuevos.length, orientacion.MAX_ENVIADOS_POR_DIA
      );
      if (next) tx.set(ref, next);
      return next !== null;
    });
    if (!permitido) {
      throw new HttpsError('resource-exhausted', 'Has enviado muchas oportunidades hoy. Vuelve a intentarlo mañana.');
    }

    const totales = await Promise.all(nuevos.map((d, i) => (copias[i].exists
      ? null
      : db.collection(`users/${d.uid}/opportunities`).count().get())));

    const ahora = FieldValue.serverTimestamp();
    const enviadaEl = new Date(); // para «Recibida de … el 3 sep 2026»
    const batch = db.batch();
    const entradas = new Map();
    nuevos.forEach((d, i) => {
      const ruta = orientacion.rutaEnvio(d.ambito, grupo);
      const origen = orientacion.origenCopia({ ruta, uid, nombre: nombreYo, ahora, mensaje: entrada.mensaje });
      if (copias[i].exists) {
        // Ya tenía esa oferta guardada: conserva su estado, su orden y sus datos.
        batch.set(copias[i].ref, {
          ...origen,
          ...(entrada.mensaje ? {} : { mensajeEquipo: FieldValue.delete() }),
        }, { merge: true });
      } else {
        batch.set(copias[i].ref, orientacion.copiaNueva(oportunidad, origen, totales[i].data().count, ahora, enviadaEl));
      }
      const estado = copias[i].exists ? orientacion.estadoOportunidad(copias[i].data()) : 'sin_solicitar';
      entradas.set(d.uid, orientacion.destinatarioEnvio(d.participante, estado, ahora));
    });
    for (const { ambito, destinatarios: delAmbito } of orientacion.agruparPorAmbito(nuevos)) {
      const ref = db.doc(orientacion.rutaEnvio(ambito, grupo));
      if (existentes.has(ref.path)) {
        batch.update(
          ref,
          ...delAmbito.flatMap((d) => [new FieldPath('destinatarios', d.uid), entradas.get(d.uid)]),
        );
      } else {
        batch.create(ref, orientacion.envioNuevo({
          grupo,
          uid,
          nombre: nombreYo,
          enviadaEl: base?.enviadaEl ?? ahora,
          oportunidad,
          mensaje: base ? base.mensaje : entrada.mensaje,
          destinatarios: Object.fromEntries(delAmbito.map((d) => [d.uid, entradas.get(d.uid)])),
        }));
      }
    }
    await batch.commit();

    // Aviso por correo a cada joven nuevo. Si falla, el envío ya está hecho:
    // no se deshace ni se avisa de error al equipo.
    // shortcut: sale por el SMTP de Gmail (~500 correos/día en todo el proyecto), pasar a SendGrid/Workspace si el volumen sube.
    const appUrl = process.env.APP_URL || `https://${process.env.GCLOUD_PROJECT}.web.app`;
    const mensaje = base ? base.mensaje : entrada.mensaje;
    try {
      const correos = db.batch();
      for (const d of nuevos) {
        const to = d.usuario?.email;
        if (!shareOpportunity.isValidEmail(to)) continue;
        correos.set(db.collection('mail').doc(), {
          to: [to],
          message: {
            subject: shareOpportunity.teamShareSubject(nombreYo),
            html: shareOpportunity.buildTeamShareEmailHtml({
              studentName: d.usuario.name,
              orientatorName: nombreYo,
              opportunity: oportunidad,
              message: mensaje,
              appUrl,
            }),
          },
        });
      }
      await correos.commit();
    } catch (error) {
      console.error('compartirOportunidad: no se pudieron encolar los correos:', error);
    }

    return {
      grupo,
      enviados: nuevos.length,
      nombres: nuevos.map((d) => shareOpportunity.fullName({ name: d.participante.nombre, surnames: d.participante.apellidos })),
    };
  }
);

/**
 * «Las inactivas se guardan 90 días»: cada noche se borran las oportunidades
 * de los jóvenes denegadas o descartadas hace más de 90 días (también las de
 * antes, con `discarded`). Joven a joven: una consulta de grupo de
 * colecciones pediría un índice que no se despliega.
 */
exports.purgarInactivas90Dias = onSchedule(
  { schedule: '30 3 * * *', timeZone: 'Europe/Madrid', timeoutSeconds: 540 },
  async () => {
    const db = admin.firestore();
    const ahora = new Date();
    let borradas = 0;
    let ultimo = null;
    for (;;) {
      // shortcut: una consulta por joven dentro de 540 s; con decenas de miles, partir en tandas o usar un índice de grupo de colecciones.
      let pagina = db.collection('users').where('role', '==', 'Joven').select().limit(200);
      if (ultimo) pagina = pagina.startAfter(ultimo);
      const jovenes = await pagina.get();
      if (jovenes.empty) break;
      ultimo = jovenes.docs[jovenes.docs.length - 1];
      await Promise.all(jovenes.docs.map(async (joven) => {
        const inactivas = await joven.ref.collection('opportunities')
          .where(Filter.or(
            Filter.where('status', 'in', orientacion.INACTIVAS),
            Filter.where('discarded', '==', true),
          ))
          .get();
        const viejas = inactivas.docs.filter((d) => orientacion.debePurgarse(d.data(), ahora));
        await Promise.all(viejas.map((d) => d.ref.delete()));
        borradas += viejas.length;
      }));
    }
    console.log(`purgarInactivas90Dias: ${borradas} oportunidades borradas`);
  }
);


/** =======================================================================
 *  InfoJobs is a private API bound to a contract with InfoJobs. It stays off
 *  unless the deployer has their own agreement and credentials and sets
 *  INFOJOBS_ENABLED=true in functions/.env (see README, "Job search").
 *  Off: the mirror jobs are not deployed and the callables answer with a
 *  message the app already knows how to show, so no secret is required.
 *  ======================================================================= */
if (process.env.INFOJOBS_ENABLED !== 'true') {
  delete exports.updateAllJobs;
  delete exports.updateOldJobs;
  const infojobsOff = onCall({ region: 'us-central1' }, () => {
    throw new HttpsError('failed-precondition', 'El buscador de empleo no está configurado en esta instalación.');
  });
  exports.searchJobs = infojobsOff;
  exports.getJobDetail = infojobsOff;
}
