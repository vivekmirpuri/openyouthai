var fs = require('fs');
var path = require('path');
const PDFParser = require('pdf2json');

var tokens = [];
var source = '';
var regexQueue = [];
var debugFlag = false;

function logSrc () {
  console.log(source);
}

function logTok () {
  console.log('Tokens: ' + tokens);
}

exports.__defineSetter__('debug', function (value) {
  if (typeof value === 'boolean') debugFlag = value;
});

exports.rule = function (tokenType, re) {
  regexQueue.push(function () {
    var ret = false;
    var result = re.exec(source);
    if (result) {
      if (debugFlag) console.log(tokenType + ' token: ' + result[0]);
      tokens.push({ type: tokenType, value: result[0] });
      source = source.substring(result[0].length);
      ret = true;
    }
    return ret;
  });
}

exports.tokenize = function (src) {
  tokens = [];
  source = '';
  source = src;
  if (debugFlag) {
    console.log('-- Starting tokenizer --');
    logSrc();
    console.log('--                    --');
  }

  while (source) {
    var foundToken = regexQueue.some(function (element, index, array) {
      return element();
    });
    if (!foundToken) {
      console.error('Did not find any tokens on this pass:');
      logSrc();
      process.exit(1);
    }
  }

  if (debugFlag) {
    console.log('-- Tokenizing complete --');
    console.log(tokens);
    console.log('--                     --');
  }
  return tokens;
}

exports.processFile = function(filePath) {
  try {
    var extension = path.extname(filePath).toLowerCase();
    if (extension === '.pdf') {
      // Si es un archivo PDF, usar pdf-parse para extraer el texto
        return parsePDFToText(filePath).then((text)=> {
        //console.log(`El texto extraído de la función es: ${text}`);
        return exports.tokenize(text);
      }).catch(function(err) {
        console.error('Error parsing PDF:', err);
        return [];
      });
    } else {
      // Si no es un PDF, asumir que es texto plano
      var text = fs.readFileSync(filePath, 'utf8');
      return Promise.resolve(exports.tokenize(text));
    }
  } catch (err) {
    console.error('Error processing file:', filePath, '\n', err);
    return Promise.resolve([]);
  }
};

async function parsePDFToText(filePath) {
  const pdfParser = new PDFParser();

  return new Promise((resolve, reject) => {
    pdfParser.on("pdfParser_dataError", errData => {
      console.error(`Error parseando el PDF: ${errData.parserError}`);
      reject(errData.parserError);
    });

    pdfParser.on("pdfParser_dataReady", pdfData => {
      let extractedText = '';

      pdfData.Pages.forEach(page => {
        let pageText = '';
        for (let i = 0; i < page.Texts.length; i++) {
          const currentText = decodeURIComponent(page.Texts[i].R[0].T);

          // Agrega el fragmento actual con un espacio si no se concatenó
          pageText += currentText + ' ';
        }

        extractedText += pageText.trim() + '\n'; // Salto de línea entre páginas
      });

      resolve(extractedText); // Resuelve la promesa con el texto extraído
    });

    pdfParser.loadPDF(filePath); // Carga el PDF
  });
}