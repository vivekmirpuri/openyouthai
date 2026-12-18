// Test script to verify Google Cloud Storage connection
const admin = require("firebase-admin");
const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  storageBucket: 'youthaid-e7934.appspot.com'
});

const storage = admin.storage();
const bucket = storage.bucket();

async function testStorageConnection() {
  console.log('🔍 Testing Google Cloud Storage connection...');
  
  try {
    // Test bucket access
    const [exists] = await bucket.exists();
    console.log(`✅ Bucket exists: ${exists}`);
    
    if (exists) {
      // List a few files to test access
      const [files] = await bucket.getFiles({ maxResults: 5 });
      console.log(`✅ Successfully listed ${files.length} files from bucket`);
      
      if (files.length > 0) {
        console.log('📋 Sample files:');
        files.forEach((file, index) => {
          console.log(`  ${index + 1}. ${file.name}`);
        });
      }
      
      // Test specific client path
      console.log('\n🔍 Testing client documents path...');
      const [clientFiles] = await bucket.getFiles({ 
        prefix: 'clients/',
        maxResults: 10 
      });
      
      console.log(`✅ Found ${clientFiles.length} files in clients/ directory`);
      
      if (clientFiles.length > 0) {
        console.log('📋 Sample client files:');
        clientFiles.slice(0, 5).forEach((file, index) => {
          console.log(`  ${index + 1}. ${file.name}`);
        });
      }
    }
    
    console.log('\n✅ Storage connection test completed successfully!');
    process.exit(0);
    
  } catch (error) {
    console.error('❌ Storage connection test failed:', error);
    process.exit(1);
  }
}

testStorageConnection(); 