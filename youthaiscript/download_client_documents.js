const { execSync } = require('child_process');
const path = require('path');
const fs = require('fs');

// Configuration
const BUCKET_NAME = process.env.STORAGE_BUCKET_NAME;
const OUTPUT_DIR = path.resolve(__dirname, 'downloaded_documents');

// List of client IDs to download documents for (Extremadura)
const clientIds = [
    "0AgvzbhjRJqPSKDoqa3t",
    "5X67biuN7zkkgwzlzFu5",
    "5sHQS3Jequfy6WpJn0XZ",
    "IlD5ZcbjyIVrn9bbPJZO",
    "TnGoAyz3OahIxZ96FrBK",
    "U7EPoHnUIQxTNU5ikBCN",
    "Ua9se6febUs0qMj3UiQU",
    "UxYt6ni4sawkMevvJyfx",
    "ca5MdEJKKU97CSGhwkqY",
    "dZzlEsd0Vx7dYhXtmU8J",
    "fm2ipIWZMOJYdjTrqDxy",
    "hws892l8rytGYdncXfWX",
    "i63sQ0zh7H0vYV9ErGkx",
    "kRnWjliFF3eobVdbNEmu",
    "m4rIyjklMKgcE1plS56e",
    "mfiWhcVnLQ9UzHngIMSs",
    "qAXsZbDLf4CCFunEjHUX",
    "rKq9rdLxgfKnO7M620uk",
    "sku77DcIQAJqDjkVKLmt",
    "v6ZoofheP3UQGldCm0Pc",
    "wfVCt1sD8MvIPrZ66Tvd",
    "y1HQ2ayItuNcx2kkbYmo",
    "zjIY4uwlSQSHGLXRElgG",
];

/**
 * Downloads documents for a single client ID using gsutil
 * @param {string} clientId - The client ID to download documents for
 */
function downloadClientDocuments(clientId) {
    const sourcePath = `gs://${BUCKET_NAME}/clients/${clientId}/documents`;
    const destPath = path.join(OUTPUT_DIR, clientId);

    console.log(`\n📥 Downloading documents for client: ${clientId}`);
    console.log(`   Source: ${sourcePath}`);
    console.log(`   Destination: ${destPath}`);

    try {
        // Create destination directory if it doesn't exist
        if (!fs.existsSync(destPath)) {
            fs.mkdirSync(destPath, { recursive: true });
            console.log(`   ✓ Created directory: ${destPath}`);
        }

        // Execute gsutil command with -m flag for parallel downloads
        const command = `gsutil -m cp -r "${sourcePath}" "${destPath}"`;
        console.log(`   Running: ${command}`);

        execSync(command, {
            stdio: 'inherit',
            encoding: 'utf-8'
        });

        console.log(`   ✅ Successfully downloaded documents for client: ${clientId}`);
    } catch (error) {
        if (error.status === 1 && error.message.includes('No URLs matched')) {
            console.log(`   ⚠️  No documents found for client: ${clientId}`);
        } else {
            console.error(`   ❌ Error downloading documents for client ${clientId}:`, error.message);
        }
    }
}

/**
 * Main function to download documents for all client IDs
 */
async function main() {
    console.log('='.repeat(60));
    console.log('📦 Client Documents Downloader');
    console.log('='.repeat(60));
    console.log(`Bucket: ${BUCKET_NAME}`);
    console.log(`Output Directory: ${OUTPUT_DIR}`);
    console.log(`Total Clients: ${clientIds.length}`);
    console.log('='.repeat(60));

    // Create main output directory if it doesn't exist
    if (!fs.existsSync(OUTPUT_DIR)) {
        fs.mkdirSync(OUTPUT_DIR, { recursive: true });
        console.log(`✓ Created main output directory: ${OUTPUT_DIR}\n`);
    }

    // Download documents for each client ID
    for (let i = 0; i < clientIds.length; i++) {
        const clientId = clientIds[i];
        console.log(`\n[${i + 1}/${clientIds.length}] Processing client: ${clientId}`);
        downloadClientDocuments(clientId);
    }

    console.log('\n' + '='.repeat(60));
    console.log('✅ Download process completed!');
    console.log(`📁 All documents saved to: ${OUTPUT_DIR}`);
    console.log('='.repeat(60));
}

// Run the script
main().catch(error => {
    console.error('Fatal error:', error);
    process.exit(1);
});
