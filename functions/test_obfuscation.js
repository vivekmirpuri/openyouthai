const crypto = require('crypto');

// Use CHAT_MASTER_KEY as the seed for local testing
const CHAT_MASTER_KEY = "CHAT_MASTER_KEY";

/**
 * Obfuscates plaintext using a seed key
 * @param {string} seed - The seed/key to use for obfuscation
 * @param {string} plaintext - The text to obfuscate
 * @returns {string} Base64 encoded obfuscated text
 */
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

/**
 * Deobfuscates base64 encoded text using a seed key
 * @param {string} seed - The seed/key used for obfuscation
 * @param {string} cipherB64 - The base64 encoded obfuscated text (with "obf:" prefix) or plain text
 * @returns {string} Original plaintext
 */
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

// Test the functions
function testObfuscation() {
  console.log("=== Testing Obfuscation with youthai-64487 ===\n");

  const seed = "youthai-64487";
  console.log("Using seed:", seed);
  console.log();

  // Test message
  const originalText = "Hola Helio, este es un mensaje top secret!";
  
  console.log("Original text:", originalText);
  
  const obfuscated = obfuscate(seed, originalText);
  console.log("Obfuscated (base64):", obfuscated);
  
  const deobfuscated = deobfuscate(seed, obfuscated);
  console.log("Deobfuscated text:", deobfuscated);
  
  // Test with plain text (without obf: prefix)
  console.log("\n--- Testing plain text (already deobfuscated) ---");
  const plainText = "Este texto no está ofuscado";
  console.log("Input:", plainText);
  const result = deobfuscate(seed, plainText);
  console.log("Output:", result);
  
  console.log("\n=== Test Complete ===");
}

// Export functions
module.exports = {
  obfuscate,
  deobfuscate,
  testObfuscation,
  CHAT_MASTER_KEY
};

// Run tests if executed directly
if (require.main === module) {
  testObfuscation();
}

