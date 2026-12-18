// for firebase in /files there are all the files count per id: create code to filter by id and count how many files by id and store it csv
// Also retrieve file sizes from Google Cloud Storage for clients/clientid/documents
// Also retrieve all tags/metadata from each client ID

const admin = require("firebase-admin");
const fs = require('fs');
const path = require('path');
const { createObjectCsvWriter } = require('csv-writer');

// Firebase service account configuration
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  storageBucket: 'youthaid-e7934.appspot.com' // Add your storage bucket name here
});

const firestore = admin.firestore();
const storage = admin.storage();
const bucket = storage.bucket();

/**
 * Get all client IDs from the /clients collection
 * @returns {Promise<Array>} - Array of client IDs
 */
async function getAllClientIds() {
  console.log('Fetching all client IDs from /clients collection...');
  
  try {
    const snap = await firestore
      .collection('clients')
      .get();


    
    const clientIds = [];
    snap.docs.forEach(doc => {
      clientIds.push(doc.id);
    });
    
    console.log(`Found ${clientIds.length} clients in the collection`);
    return clientIds;
  } catch (error) {
    console.error('ERROR GETTING CLIENTS:', error);
    return [];
  }
}

/**
 * Get client metadata/tags for a specific client ID
 * @param {string} clientId - The client ID to get metadata for
 * @returns {Promise<Object>} - Object with client metadata/tags
 */
async function getClientMetadata(clientId) {
  console.log(`Getting metadata for client ${clientId}...`);
  
  try {
    const doc = await firestore
      .collection('clients')
      .doc(clientId)
      .get();

    if (!doc.exists) {
      console.log(`Client ${clientId} not found`);
      return {
        clientId: clientId,
        name: 'Unknown',
        web: 'Unknown',
        desciption: 'Unknown',
        metadataProvince: 'Unknown',
        metadataMunicipality: 'Unknown',
        metadataUse: 'Unknown',
        metadataGeographicScope: 'Unknown',
        metadataRegion: 'Unknown',
        metadataUserProfile: 'Unknown',
        blackList: [],
        includeList: [],
        redirect: false,
        createdate: 'Unknown'
      };
    }

    const data = doc.data();
    const metadata = {
      clientId: clientId,
      name: data.name || 'Unknown',
      web: data.web || 'Unknown',
      description: data.description || 'Unknown',
      metadataProvince: data.metadataProvince || 'Unknown',
      metadataMunicipality: data.metadataMunicipality || 'Unknown',
      metadataUse: data.metadataUse || 'Unknown',
      metadataGeographicScope: data.metadataGeographicScope || 'Unknown',
      metadataRegion: data.metadataRegion || 'Unknown',
      metadataUserProfile: data.metadataUserProfile || 'Unknown',
      blackList: data.blackList || [],
      includeList: data.includeList || [],
      redirect: data.redirect || false,
      createdate: data.createdate ? data.createdate.toDate().toISOString() : 'Unknown'
    };
    
    console.log(`Retrieved metadata for client ${clientId}`);
    return metadata;
  } catch (error) {
    console.error(`Error getting metadata for client ${clientId}:`, error);
    return {
      clientId: clientId,
      name: 'Error',
      web: 'Error',
      description: 'Error',
      metadataProvince: 'Error',
      metadataMunicipality: 'Error',
      metadataUse: 'Error',
      metadataGeographicScope: 'Error',
      metadataRegion: 'Error',
      metadataUserProfile: 'Error',
      blackList: [],
      includeList: [],
      redirect: false,
      createdate: 'Error'
    };
  }
}

/**
 * Get file count for a specific client ID from the /files collection
 * @param {string} clientId - The client ID to filter by
 * @returns {Promise<number>} - The count of files for the client
 */
async function getFileCountForClient(clientId) {
  console.log(`🔍 Querying files for client ${clientId}...`);
  
  try {
    // Query files where the client field matches the client ID
    const snap = await firestore
      .collection('files')
      .where('client', '==', clientId)
      .get();

    const fileCount = snap.size;
    console.log(`Found ${fileCount} files for client ${clientId}`);
    
    return fileCount;
  } catch (error) {
    console.error(`Error querying files for client ${clientId}:`, error);
    return 0;
  }
}

/**
 * Get total storage size from Google Cloud Storage for a specific client
 * @param {string} clientId - The client ID to get storage files for
 * @returns {Promise<number>} - Total storage size in bytes
 */
async function getStorageSizeForClient(clientId) {
  console.log(`🔍 Getting storage size for client ${clientId}...`);
  
  try {
    const prefix = `clients/${clientId}/documents/`;
    const [files] = await bucket.getFiles({ prefix });
    
    let totalSize = 0;
    for (const file of files) {
      const [metadata] = await file.getMetadata();
      totalSize += parseInt(metadata.size) || 0;
    }
    
    console.log(`Total storage size for client ${clientId}: ${totalSize} bytes (${(totalSize / (1024 * 1024)).toFixed(2)} MB)`);
    return totalSize;
  } catch (error) {
    console.error(`Error getting storage size for client ${clientId}:`, error);
    return 0;
  }
}

/**
 * Generate CSV with client summary statistics and metadata
 * @param {Array} stats - Array of client stats objects with metadata
 */
async function generateClientSummaryCSV(stats) {
  const csvWriter = createObjectCsvWriter({
    path: path.join(__dirname, 'client_summary_stats.csv'),
    header: [
      { id: 'clientId', title: 'Client_ID' },
      { id: 'name', title: 'Client_Name' },
      { id: 'web', title: 'Website' },
      { id: 'description', title: 'Description' },
      { id: 'metadataProvince', title: 'Province' },
      { id: 'metadataMunicipality', title: 'Municipality' },
      { id: 'metadataUse', title: 'Use_Category' },
      { id: 'metadataGeographicScope', title: 'Geographic_Scope' },
      { id: 'metadataRegion', title: 'Region' },
      { id: 'metadataUserProfile', title: 'User_Profile' },
      { id: 'blackList', title: 'Black_List' },
      { id: 'includeList', title: 'Include_List' },
      { id: 'redirect', title: 'Redirect_Enabled' },
      { id: 'createdate', title: 'Created_Date' },
      { id: 'totalFiles', title: 'Total_Files' },
      { id: 'totalStorageSizeMB', title: 'Total_Storage_Size_MB' },
      { id: 'timestamp', title: 'Timestamp' }
    ]
  });

  await csvWriter.writeRecords(stats);
  console.log('📊 Client summary CSV file generated: client_summary_stats.csv');
}

/**
 * Main function to process all clients and generate summary statistics
 */
async function processAllClients() {
  console.log('🚀 Starting client summary statistics retrieval...');
  
  // Get all client IDs from the collection
  const clientIds = await getAllClientIds();
  
  if (clientIds.length === 0) {
    console.log('No clients found in the collection');
    process.exit(1);
  }
  
  console.log(`📋 Processing ${clientIds.length} clients...`);
  
  const stats = [];
  const timestamp = new Date().toISOString();

  for (const clientId of clientIds) {
    console.log(`\n🔍 Processing client ${clientId}...`);
    
    try {
      // Get client metadata/tags
      const clientMetadata = await getClientMetadata(clientId);
      
      // Get file count from Firestore
      const totalFiles = await getFileCountForClient(clientId);
      
      // Get total storage size
      const totalStorageSize = await getStorageSizeForClient(clientId);
      const totalStorageSizeMB = (totalStorageSize / (1024 * 1024)).toFixed(2);
      
      // Add to stats array with metadata and summary
      stats.push({
        ...clientMetadata,
        totalFiles: totalFiles,
        totalStorageSizeMB: totalStorageSizeMB,
        timestamp: timestamp
      });
      
      console.log(`Client ${clientId} (${clientMetadata.name}): ${totalFiles} files, ${totalStorageSizeMB} MB`);
      
    } catch (error) {
      console.error(`Error processing client ${clientId}:`, error);
      
      // Add error entry to stats
      stats.push({
        clientId: clientId,
        name: 'Error',
        web: 'Error',
        description: 'Error',
        metadataProvince: 'Error',
        metadataMunicipality: 'Error',
        metadataUse: 'Error',
        metadataGeographicScope: 'Error',
        metadataRegion: 'Error',
        metadataUserProfile: 'Error',
        blackList: [],
        includeList: [],
        redirect: false,
        createdate: 'Error',
        totalFiles: 0,
        totalStorageSizeMB: '0.00',
        timestamp: timestamp
      });
    }
  }

  // Generate summary statistics
  const totalFiles = stats.reduce((sum, stat) => sum + stat.totalFiles, 0);
  const totalStorageSizeMB = stats.reduce((sum, stat) => sum + parseFloat(stat.totalStorageSizeMB), 0);
  const clientsWithFiles = stats.filter(stat => stat.totalFiles > 0).length;
  const clientsWithMetadata = stats.filter(stat => stat.name !== 'Unknown' && stat.name !== 'Error').length;
  
  // Calculate metadata statistics
  const uniqueProvinces = [...new Set(stats.map(stat => stat.metadataProvince).filter(p => p !== 'Unknown' && p !== 'Error'))];
  const uniqueRegions = [...new Set(stats.map(stat => stat.metadataRegion).filter(r => r !== 'Unknown' && r !== 'Error'))];
  const uniqueUseCategories = [...new Set(stats.map(stat => stat.metadataUse).filter(u => u !== 'Unknown' && u !== 'Error'))];
  const uniqueUserProfiles = [...new Set(stats.map(stat => stat.metadataUserProfile).filter(up => up !== 'Unknown' && up !== 'Error'))];
  
  console.log('\n📊 SUMMARY STATISTICS:');
  console.log(`Total clients processed: ${clientIds.length}`);
  console.log(`Clients with files: ${clientsWithFiles}`);
  console.log(`Clients with metadata: ${clientsWithMetadata}`);
  console.log(`Total files across all clients: ${totalFiles}`);
  console.log(`Total storage size: ${totalStorageSizeMB.toFixed(2)} MB`);
  console.log(`Average files per client: ${(totalFiles / clientIds.length).toFixed(2)}`);
  console.log(`Average storage per client: ${(totalStorageSizeMB / clientIds.length).toFixed(2)} MB`);
  
  console.log(`\n📋 METADATA STATISTICS:`);
  console.log(`Unique provinces: ${uniqueProvinces.length} (${uniqueProvinces.join(', ')})`);
  console.log(`Unique regions: ${uniqueRegions.length} (${uniqueRegions.join(', ')})`);
  console.log(`Unique use categories: ${uniqueUseCategories.length} (${uniqueUseCategories.join(', ')})`);
  console.log(`Unique user profiles: ${uniqueUserProfiles.length} (${uniqueUserProfiles.join(', ')})`);

  // Generate CSV file
  await generateClientSummaryCSV(stats);

  // Save JSON summary
  const summaryData = {
    timestamp: timestamp,
    totalClients: clientIds.length,
    clientsWithFiles: clientsWithFiles,
    clientsWithMetadata: clientsWithMetadata,
    totalFiles: totalFiles,
    totalStorageSizeMB: totalStorageSizeMB.toFixed(2),
    averageFilesPerClient: (totalFiles / clientIds.length).toFixed(2),
    averageStoragePerClient: (totalStorageSizeMB / clientIds.length).toFixed(2),
    metadataStats: {
      uniqueProvinces: uniqueProvinces.length,
      uniqueRegions: uniqueRegions.length,
      uniqueUseCategories: uniqueUseCategories.length,
      uniqueUserProfiles: uniqueUserProfiles.length,
      provinces: uniqueProvinces,
      regions: uniqueRegions,
      useCategories: uniqueUseCategories,
      userProfiles: uniqueUserProfiles
    },
    clientStats: stats
  };

  const jsonPath = path.join(__dirname, 'client_summary_stats.json');
  fs.writeFileSync(jsonPath, JSON.stringify(summaryData, null, 2), 'utf8');
  console.log('📄 JSON summary saved: client_summary_stats.json');

  console.log('\nALL CLIENTS PROCESSED SUCCESSFULLY!');
  process.exit(0);
}

// Run the main function
processAllClients().catch(error => {
  console.error('Fatal error:', error);
  process.exit(1);
});
