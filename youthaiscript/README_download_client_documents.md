# Download Client Documents Script

This script downloads documents from Google Cloud Storage for multiple client IDs using `gsutil`.

## Prerequisites

1. **Google Cloud SDK** must be installed and configured:
   ```bash
   # Install Google Cloud SDK (if not already installed)
   # Visit: https://cloud.google.com/sdk/docs/install
   
   # Authenticate with your Google Cloud account
   gcloud auth login
   
   # Set your project
   gcloud config set project your-project
   ```

2. **Verify gsutil is working**:
   ```bash
   gsutil ls gs://your-project.firebasestorage.app/
   ```

## Usage

### 1. Edit the Client IDs

Open `download_client_documents.js` and modify the `clientIds` array with the client IDs you want to download:

```javascript
const clientIds = [
  "hws892l8rytGYdncXfWX",
  "anotherClientId1",
  "anotherClientId2",
  // Add more client IDs here
];
```

### 2. Run the Script

```bash
cd youthaiscript
node download_client_documents.js
```

### 3. Find Downloaded Files

All documents will be downloaded to:
```
youthaiscript/downloaded_documents/
├── hws892l8rytGYdncXfWX/
│   └── documents/
│       ├── file1.pdf
│       ├── file2.txt
│       └── ...
├── anotherClientId1/
│   └── documents/
│       └── ...
└── ...
```

## Features

- ✅ **Parallel Downloads**: Uses `gsutil -m` flag for faster multi-threaded downloads
- ✅ **Multiple Client IDs**: Process multiple clients in a single run
- ✅ **Organized Output**: Each client's documents are saved in separate folders
- ✅ **Error Handling**: Gracefully handles missing documents or network errors
- ✅ **Progress Logging**: Shows detailed progress for each client

## Configuration

You can modify these variables in the script:

```javascript
const BUCKET_NAME = "your-project.firebasestorage.app";  // GCS bucket name
const OUTPUT_DIR = path.resolve(__dirname, 'downloaded_documents');  // Output directory
```

## Troubleshooting

### "gsutil: command not found"
Install Google Cloud SDK: https://cloud.google.com/sdk/docs/install

### "AccessDeniedException: 403"
Run `gcloud auth login` to authenticate with your Google Cloud account.

### "No URLs matched"
The client ID doesn't have any documents in the specified path. This is normal and the script will continue with the next client.

## Example Output

```
============================================================
📦 Client Documents Downloader
============================================================
Bucket: your-project.firebasestorage.app
Output Directory: /path/to/downloaded_documents
Total Clients: 3
============================================================

[1/3] Processing client: hws892l8rytGYdncXfWX

📥 Downloading documents for client: hws892l8rytGYdncXfWX
   Source: gs://your-project.firebasestorage.app/clients/hws892l8rytGYdncXfWX/documents
   Destination: /path/to/downloaded_documents/hws892l8rytGYdncXfWX
   ✓ Created directory: /path/to/downloaded_documents/hws892l8rytGYdncXfWX
   Running: gsutil -m cp -r "gs://..." "/path/to/..."
   ✅ Successfully downloaded documents for client: hws892l8rytGYdncXfWX

[2/3] Processing client: anotherClientId1
...

============================================================
✅ Download process completed!
📁 All documents saved to: /path/to/downloaded_documents
============================================================
```
