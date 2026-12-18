/*
    README: 
    Esto es un script que se hizo para scrapear https://www.educarex.es en LOCAL porque tienen las IPs de Google bloqueadas
    Por ahora primero tenemos que crear el cliente en Firestore y luego ejecutar esto poniendo la ID de ese cliente.
    Estaría bien implementar una lógica que se cree el cliente desde aquí con una variable "localScraping" a true o algo así
    y que onWebChange no haga nada en ese caso

    Recomendable ejecutarlo con "node --max-old-space-size=4096 scrapingLocal.js" para asignarle más memoria que la que JS asigna por defecto, si no puede que se pare en mitad de la función
*/

const fs = require('fs');
const axios = require('axios');
const path = require('path');
const { chromium } = require('playwright');
const admin = require("firebase-admin");
const { getStorage } = require("firebase-admin/storage");
const { OpenAI } = require("openai");
const { Pinecone } = require('@pinecone-database/pinecone');
const axiosRetry = require('axios-retry').default;
axiosRetry(axios, {
  retries: 3,
  retryDelay: retryCount => retryCount * 1000,
  retryCondition: (error) =>
    axiosRetry.isNetworkOrIdempotentRequestError(error) || error.code === 'ECONNABORTED'
});

// --- Configuración Firebase ---
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);
admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
    storageBucket: process.env.STORAGE_BUCKET_NAME
});
const bucket = getStorage().bucket();

const openaiApiKey = process.env.OPENAI_API_KEY;
const openai = new OpenAI({
    apiKey: openaiApiKey,
    timeout: 30000,
});

const pinecone = new Pinecone({
    apiKey: process.env.PINECONE_API_KEY
});
const pineconeIndex = pinecone.Index("youthai");

// --- Variables globales ---
const startUrl = 'https://www.educarex.es/fp/'; // TODO: Cambiar con la que queramos scrapear
let clientId = 'WLjOJ3rFGVQ55vfOqsYd'; // = null; 
const baseUrl = new URL(startUrl).origin;
const visited = new Set();
const fileLinks = new Set();
const errorLinks = [];
const filesTooBig = [];
const blackList = [];
const includeList = [];

// Constantes 
const embeddingModel = "text-embedding-3-large";
const chunkSize = 500;
const overlapSizeValue = 50;
const MAX_REQUEST_SIZE = 4 * 1024 * 1024;

async function createClient() {
    const clientRef = admin.firestore().collection('clients').doc(); // autogenera ID
    clientId = clientRef.id; // asigna la ID generada globalmente

    // TODO: Ajustar los valores a la web que vayamos a scrapear
    const clientData = {
        name: "EDUCAREX | FP",
        web: startUrl,
        description: "EDUCAREX | FP",
        redirect: false,
        blackList: blackList,
        includeList: includeList,
        generalTags: "Educ. no formal",
        specificTags: "Idiomas",
        metadataGeographicScope: "Comunidad Autónoma",
        metadataRegion: "Extremadura",
        metadataProvince: "",
        metadataMunicipality : "",
        metadataUserProfile: "Participante,Orientador",
        frequency: "years",
    };

    await clientRef.set(clientData);
    console.log(`✅ Cliente creado con ID: ${clientId}`);
}

async function scrapeLinksRecursively(browser, baseUrl, currentUrl) {
    if (visited.has(currentUrl)) return [];
    visited.add(currentUrl);

    let page;
    try {
        const page = await browser.newPage();
        console.log(`🔍 Scraping: ${currentUrl}`);
        await page.goto(currentUrl, { waitUntil: 'domcontentloaded', timeout: 15000 });
        const blockedDomains = [
            'autenticacion?', '#', 'facebook.com', 'instagram.com', 'twitter.com',
            'linkedin.com', 'youtube.com', 'youtube.es', 'docreader.readspeaker.com',
            'tel:', 'mailto:', '.jpg'
        ];
        const blockedSelector = blockedDomains.map(d => `:not([href*="${d}"])`).join('');

        const links = await page.$$eval(`a[href]${blockedSelector}`, anchors =>
            anchors.map(a => a.href).filter(href => href && !href.startsWith('javascript:'))
        );

        const normalizedLinks = links.map(href => {
            if (href.startsWith('/')) return new URL(href, baseUrl).href;
            if (href.startsWith('http')) return href;
            return null;
        }).filter(Boolean);

        
        normalizedLinks.forEach(link => {
            if (/\.(pdf|docx?|DOC)$/i.test(link) && !blackList.some(b => link.toLowerCase().includes(b.toLowerCase()))) fileLinks.add(link);
        });
        
        const internalLinks = normalizedLinks.filter(href => {
            const h = href.toLowerCase();

            const isInternal = h.startsWith(startUrl.toLowerCase());
            const isBlacklisted = blackList.some(b => h.includes(b.toLowerCase()));
            const isIncluded = includeList.some(i => h.includes(i.toLowerCase()));

            return (isInternal || isIncluded) && !isBlacklisted;
        });

        const allLinks = new Set(internalLinks);

        for (const link of internalLinks) {
            const nestedLinks = await scrapeLinksRecursively(browser, baseUrl, link);
            nestedLinks.forEach(l => allLinks.add(l));
        }
        
        /*
        const delay = Math.random() * 1500 + 500; // entre 0.5s y 2s
        await new Promise(resolve => setTimeout(resolve, delay));
        */

        return Array.from(allLinks);
    } catch (err) {
        console.warn(`⚠️ Error cargando: ${currentUrl}`);
        return [];
    } finally {
        if (page) await page.close();
    }
}

async function downloadAndUploadFile(link) {
    const fileName = path.basename(link);
    const localPath = path.join(__dirname, 'temp', fileName);

    try {
        const response = await axios.get(link, { responseType: 'arraybuffer' });

        let contentType = response.headers['content-type'] || 'application/octet-stream';

        fs.writeFileSync(localPath, response.data);

        const stats = fs.statSync(localPath);
        const fileSizeInMB = stats.size / (1024 * 1024);
        if (fileSizeInMB > 5) {
            console.warn(`❌ Archivo omitido por tamaño: ${fileName} (${fileSizeInMB.toFixed(2)} MB)`);
            filesTooBig.push(fileName);
            fs.unlinkSync(localPath); 
            return;
        }

        await bucket.upload(localPath, {
            destination: `clients/${clientId}/documents/${fileName}`,
            metadata: { contentType },
        });

        console.log(`✅ Archivo subido: ${fileName} [${contentType}]`);

        await vectorizeFileForPinecone(localPath);
        console.log(`✅ Archivo vectorizado: ${fileName}`);
    } catch (err) {
        console.error(`❌ Error en download/upload: ${link} → ${err.message}`);
        errorLinks.push(link);
    } finally {
        if (fs.existsSync(localPath)) {
            try {
                fs.unlinkSync(localPath);
                console.log(`🧹 Eliminado archivo temporal: ${fileName}`);
            } catch (e) {
                console.warn(`⚠️ No se pudo eliminar ${fileName}: ${e.message}`);
            }
        }
    }
}

async function scrapeAndUploadText(link, browser) {
    const safeName = link.replace(/[^a-z0-9]/gi, '_').toLowerCase().slice(0, 80);
    const fileName = `${safeName}.txt`;
    const localPath = path.join(__dirname, 'temp', fileName);

    const page = await browser.newPage();

    try {
        const response = await page.goto(link, { waitUntil: 'domcontentloaded', timeout: 15000 });
        await page.waitForLoadState('networkidle');

        const bodyText = await page.$eval('body', el => el.innerText);
        fs.writeFileSync(localPath, bodyText);

        await bucket.upload(localPath, {
            destination: `clients/${clientId}/documents/${fileName}`,
            metadata: { contentType: 'text/plain' },
        });

        console.log(`📄 TXT subido: ${fileName}`);
        await vectorizeFileForPinecone(localPath);
        console.log(`📄 TXT vectorizado: ${fileName}`);
    } catch (err) {
        console.error(`❌ Error scraping (${link}): ${err.message}`);
        errorLinks.push(link);
    } finally {
        await page.close();
        if (fs.existsSync(localPath)) {
            try {
                fs.unlinkSync(localPath);
                console.log(`🧹 Eliminado archivo temporal: ${fileName}`);
            } catch (e) {
                console.warn(`⚠️ No se pudo eliminar ${fileName}: ${e.message}`);
            }
        }
    }
}

async function scrapeAndSaveLinks() {
    const browser = await chromium.launch({ headless: true });

    const allDiscoveredLinks = await scrapeLinksRecursively(browser, baseUrl, startUrl);
    const allCombined = Array.from(new Set([...allDiscoveredLinks, ...fileLinks, startUrl]));
    fs.writeFileSync('scrapedLinks.json', JSON.stringify(allCombined, null, 2));

    await browser.close();
    console.log('✅ JSON guardado con todos los enlaces.');
}

async function processLinksFromJson() {
    const enlaces = JSON.parse(fs.readFileSync('scrapedLinks.json', 'utf-8'));
    if (!fs.existsSync('./temp')) fs.mkdirSync('./temp');

    const browser = await chromium.launch({ headless: true });

    for (let i = 0; i < enlaces.length; i++) {
        const link = enlaces[i];
        console.log(`🟢 Procesando ${i + 1}/${enlaces.length}: ${link}`);
        if (link.match(/\.(pdf|docx?|doc)$/i)) {
            await downloadAndUploadFile(link);
        } else {
            await scrapeAndUploadText(link, browser); // Pasa el browser, no el page
        }
        const delay = Math.random() * 3000 + 3000; // entre 3s y 6s
        await new Promise(resolve => setTimeout(resolve, delay));
    }

    await browser.close();
    fs.writeFileSync('errorLinks.json', JSON.stringify(errorLinks, null, 2));
    fs.writeFileSync('filesTooBig.json', JSON.stringify(filesTooBig, null, 2));
    console.log('✅ JSON guardado con todos los enlaces que dieron error.');
}

async function vectorizeFileForPinecone(filePath) {
    try {
        const textFragments = await splitTextIntoFragments(filePath);
        console.log(`Archivo dividido en ${textFragments.length} fragmentos`);

        const clientDoc = await admin.firestore().doc(`clients/${clientId}`).get();
        const clientData = clientDoc.exists ? clientDoc.data() : null;

        // Vectorizar los fragmentos y almacenarlos en Pinecone
        await vectorizeAndStoreFragments(textFragments, filePath, /*fileId*/"", clientData, /*handleRedirect*/"");
        console.log(`✅ Vectorización completada para el archivo: ${filePath}`);
    } catch (error) {
        console.error(`❌ Error vectorizando archivo: ${filePath}`, error);
    }
}

async function splitTextIntoFragments(filePath) {
    var tokenizer = require('./tokenizer');
    tokenizer.rule('newline', /^\n/);
    tokenizer.rule('whitespace', /^\s+/);
    tokenizer.rule('word', /^[^\s]+/);

    var chunks = [];

    const tokens = await tokenizer.processFile(filePath);
    var tokenValues = tokens.map(token => token.value);
    // Dividir en cadenas con chunkSize y overlapSize
    for (let i = 0; i < tokenValues.length; i += (chunkSize - overlapSizeValue)) {
        if ((i + chunkSize) >= tokenValues.length) {
            let tokens = tokenValues.slice(i, i + chunkSize);
        }


        let chunk = tokenValues.slice(i, i + chunkSize).join('');
        chunks.push(chunk);
    }

    return chunks;
}

async function vectorizeAndStoreFragments(fragments, filePath, fileId, clientData, link) {
    const { default: pLimit } = await import('p-limit');
    const limit = pLimit(5);


    try {
        // Validar que fragments es un array
        if (!Array.isArray(fragments)) {
            throw new Error('Expected fragments to be an array');
        }

        const embeddingsPromises = fragments.map(fragment =>
            limit(() => getEmbeddingWithRetry(fragment))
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

            const vectorId = `${clientId}_Link_${filePath.replace(/\//g, '_')}_fragment_${index}`;
            return {
                id: vectorId,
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
            console.log(`Inserted ${chunk.length} vectors for file: ${filePath}`);
        }
    } catch (error) {
        console.error("Error processing embeddings:", error);
    }
}

async function getEmbeddingWithRetry(input) {
    const { default: pRetry } = await import('p-retry');

    return pRetry(async () => {
        const response = await openai.embeddings.create({
            model: embeddingModel,
            input: input,
        });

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

function getSizeInBytes(obj) {
    return Buffer.byteLength(JSON.stringify(obj), 'utf8');
}

// --- EJECUCIÓN PRINCIPAL ---
(async () => {
    //await createClient(); // Falta lógica por implementar para poder crearlo y lanzarlo todo desde aquí
    await scrapeAndSaveLinks();
    await processLinksFromJson();
})();


/*
// Código para contar vectores del cliente
const countClientIdVectors = async () => {
    const prefix = clientId;
    let paginationToken = undefined;
    let total = 0;

    do {
        const res = await pineconeIndex.listPaginated({
        prefix,
        limit: 99, // puedes ajustar este número si deseas menos por página
        paginationToken, // aquí se pasa correctamente como string
        });

        total += res.vectors.length;
        paginationToken = res.pagination?.next;
    } while (paginationToken);

    console.log(`Total de vectores con prefix '${prefix}':`, total);
    return total;
};

countClientIdVectors();
*/
