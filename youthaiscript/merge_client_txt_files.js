const fs = require('fs');
const path = require('path');

// Configuration
const INPUT_DIR = path.resolve(__dirname, 'downloaded_documents');
const OUTPUT_DIR = path.resolve(__dirname, 'merged_documents');

// List of client IDs to process (Extremadura)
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
 * Recursively find all .txt files in a directory
 * @param {string} dir - Directory to search
 * @param {string[]} fileList - Accumulator for file paths
 * @returns {string[]} Array of .txt file paths
 */
function findTxtFiles(dir, fileList = []) {
    if (!fs.existsSync(dir)) {
        return fileList;
    }

    const files = fs.readdirSync(dir);

    files.forEach(file => {
        const filePath = path.join(dir, file);
        const stat = fs.statSync(filePath);

        if (stat.isDirectory()) {
            findTxtFiles(filePath, fileList);
        } else if (path.extname(file).toLowerCase() === '.txt') {
            fileList.push(filePath);
        }
    });

    return fileList;
}

/**
 * Merge all .txt files for a single client
 * @param {string} clientId - The client ID to process
 */
function mergeClientTxtFiles(clientId) {
    const clientDir = path.join(INPUT_DIR, clientId);
    const outputFile = path.join(OUTPUT_DIR, `${clientId}_merged.txt`);

    console.log(`\n📄 Processing client: ${clientId}`);
    console.log(`   Source: ${clientDir}`);

    // Check if client directory exists
    if (!fs.existsSync(clientDir)) {
        console.log(`   ⚠️  Client directory not found, skipping...`);
        return;
    }

    // Find all .txt files
    const txtFiles = findTxtFiles(clientDir);

    if (txtFiles.length === 0) {
        console.log(`   ⚠️  No .txt files found, skipping...`);
        return;
    }

    console.log(`   ℹ️  Found ${txtFiles.length} .txt file(s)`);

    try {
        // Create output directory if it doesn't exist
        if (!fs.existsSync(OUTPUT_DIR)) {
            fs.mkdirSync(OUTPUT_DIR, { recursive: true });
        }

        // Merge all txt files
        let mergedContent = '';
        let separator = '\n' + '='.repeat(80) + '\n';

        txtFiles.forEach((filePath, index) => {
            const fileName = path.basename(filePath);
            const fileContent = fs.readFileSync(filePath, 'utf-8');

            // Add separator and file header (except for first file)
            if (index > 0) {
                mergedContent += separator;
            }

            mergedContent += `FILE: ${fileName}\n`;
            mergedContent += separator;
            mergedContent += fileContent;

            // Ensure content ends with newline
            if (!fileContent.endsWith('\n')) {
                mergedContent += '\n';
            }
        });

        // Write merged content to output file
        fs.writeFileSync(outputFile, mergedContent, 'utf-8');

        console.log(`   ✅ Successfully merged ${txtFiles.length} file(s)`);
        console.log(`   📁 Output: ${outputFile}`);

        // Show file size
        const stats = fs.statSync(outputFile);
        const fileSizeInKB = (stats.size / 1024).toFixed(2);
        console.log(`   📊 Size: ${fileSizeInKB} KB`);

    } catch (error) {
        console.error(`   ❌ Error merging files for client ${clientId}:`, error.message);
    }
}

/**
 * Main function to merge txt files for all clients
 */
async function main() {
    console.log('='.repeat(80));
    console.log('📝 Client TXT Files Merger');
    console.log('='.repeat(80));
    console.log(`Input Directory: ${INPUT_DIR}`);
    console.log(`Output Directory: ${OUTPUT_DIR}`);
    console.log(`Total Clients: ${clientIds.length}`);
    console.log('='.repeat(80));

    // Check if input directory exists
    if (!fs.existsSync(INPUT_DIR)) {
        console.log(`\n❌ Input directory not found: ${INPUT_DIR}`);
        console.log(`\nℹ️  Please run the download script first:`);
        console.log(`   node download_client_documents.js`);
        console.log('\nExiting...');
        return;
    }

    // Create output directory if it doesn't exist
    if (!fs.existsSync(OUTPUT_DIR)) {
        fs.mkdirSync(OUTPUT_DIR, { recursive: true });
        console.log(`✓ Created output directory: ${OUTPUT_DIR}\n`);
    }

    // Process each client
    for (let i = 0; i < clientIds.length; i++) {
        const clientId = clientIds[i];
        console.log(`\n[${i + 1}/${clientIds.length}] Processing client: ${clientId}`);
        mergeClientTxtFiles(clientId);
    }

    console.log('\n' + '='.repeat(80));
    console.log('✅ Merge process completed!');
    console.log(`📁 All merged files saved to: ${OUTPUT_DIR}`);
    console.log('='.repeat(80));
}

// Run the script
main().catch(error => {
    console.error('Fatal error:', error);
    process.exit(1);
});
