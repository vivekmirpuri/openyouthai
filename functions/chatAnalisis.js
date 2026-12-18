const admin = require("firebase-admin");
const fs   = require('fs');
const path = require('path');
const { chromium: playwrightChromium } = require('playwright-extra');
const stealth = require('puppeteer-extra-plugin-stealth')();
const csv = require('csv-parser');
const { createObjectCsvWriter } = require('csv-writer');
const OpenAI = require('openai');
require('dotenv').config();

playwrightChromium.use(stealth);

chatMaxCompletionTokens = 1000;

// Constantes 
const openaiModel = "gpt-4o-mini"; 
// Use environment variable for API key
const openaiApiKey = process.env.OPENAI_API_KEY;
//NEW functionalidad timeout 
const openai = new OpenAI({
  apiKey: openaiApiKey, 
});




const serviceAccount = require(process.env.GOOGLE_APPLICATION_CREDENTIALS);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const firestore = admin.firestore();

// User ids to analyse, passed on the command line: node chatAnalisis.js <uid> [<uid> ...]
const userIds = process.argv.slice(2);



async function getAllUserQAPairs(userId) {
  console.log(`🔍 Querying all chat docs for user ${userId}…`);
  const snap = await firestore
    .collection('chats')
    .where('userId', '==', userId)
    .get();

  if (snap.empty) {
    console.log(`No chat documents found for user ${userId}`);
    return [];
  }

  console.log(`Found ${snap.size} chat doc(s) for user ${userId}`);

  const qaPairs = [];

  snap.docs.forEach(doc => {
    const data = doc.data();
    const messages = Array.isArray(data.messages) ? data.messages : [];
    console.log(`Doc ${doc.id} has ${messages.length} message(s)`);

    for (let i = 0; i + 1 < messages.length; i += 2) {
      const q = messages[i].content?.trim() || '';
      const a = messages[i+1].content?.trim() || '';
      if (q) qaPairs.push({ question: q, answer: a });
    }
  });

  console.log(`Total Q&A pairs extracted: ${qaPairs.length}`);
  return qaPairs;
}

async function evaluateAnswer(question, answer, context = null) {
const prompt = 
  `
You are an expert at evaluating chatbot responses to user questions. Your task is to assess whether the chatbot's answer is accurate, helpful, and appropriate for the given question.

Evaluate the chatbot's answer as:
- "correct": The answer is accurate, complete, and directly addresses the user's question. This includes cases where the chatbot provides MORE specific, detailed, or comprehensive information than a standard GPT response would offer.
- "partially correct": The answer contains some correct information but is incomplete, vague, or partially addresses the question
- "wrong": The answer is incorrect, irrelevant, or doesn't address the user's question at all

Guidelines:
- If the answer is factually accurate and helpful, mark it as "correct"
- If the answer is MORE specific, detailed, or comprehensive than what GPT would typically provide, mark it as "correct" (this is valuable to users)
- If the answer has some correct elements but is incomplete or unclear, mark it as "partially correct"  
- If the answer is factually wrong, irrelevant, or doesn't help the user, mark it as "wrong"
- Consider the context of the question and whether the answer would be useful to someone asking that question
- Remember: More specific and detailed answers are generally better than generic ones

Question: ${question}
Context: ${context || "None"}
Chatbot Answer: ${answer}

Respond strictly in the following JSON format:
{
    "evaluation": "correct|partially correct|wrong",
    "corrected_answer": "..." (provide a better answer only if evaluation is "wrong", otherwise leave empty)
}
`;

    try {
        const response = await openai.chat.completions.create({
            model: openaiModel,
            messages: [{ role: 'user', content: prompt }],
            temperature: 0, // Use 0 for consistent evaluation
            max_tokens: chatMaxCompletionTokens,
        });

        return JSON.parse(response.choices[0].message.content);
    } catch (e) {
        console.error("Error parsing response:", e);
        return { evaluation: "error", corrected_answer: "" };
    }
}

async function getOpenAIResponse(question) {
    const prompt = `
You are an expert assistant helping users with questions about education, employment, training programs, and career guidance. 

Please provide a comprehensive, accurate, and helpful response to the following question. Your answer should be:
- Factually correct and up-to-date
- Comprehensive but concise
- Practical and actionable when possible
- Written in a helpful, professional tone

Question: ${question}

Please provide your response:`;

    try {
        const response = await openai.chat.completions.create({
            model: openaiModel,
            messages: [{ role: 'user', content: prompt }],
            temperature: 0.6, 
            max_tokens: chatMaxCompletionTokens,
        });

        return response.choices[0].message.content;
    } catch (e) {
        console.error("Error getting OpenAI response:", e);
        return "Error: Could not generate response";
    }
}

(async () => {
  for (const userId of userIds) {
    console.log(`\n🔍 Processing user ${userId}…`);
    try {
      const qaList = await getAllUserQAPairs(userId);

      // Prefix files with the userId
      const fileBase = `${userId}_chatQA`;

      // JSON
      const jsonPath = path.join(__dirname, `${fileBase}.json`);
      fs.writeFileSync(jsonPath, JSON.stringify(qaList, null, 2), 'utf8');
      console.log(`Saved Q&A pairs to ${jsonPath}`);

      console.log(`🔍 Evaluating Q&A pairs for user ${userId}...`);
      const enhancedResults = [];
      
      for (let i = 0; i < qaList.length; i++) {
        const { question, answer } = qaList[i];
        const context = i > 0 ? qaList[i - 1].question : null;
        
        console.log(`Evaluating Q${i + 1}: ${question.substring(0, 50)}...`);
        
        // Get evaluation
        const evalResult = await evaluateAnswer(question, answer, context);
        
        // Get OpenAI response
        const openaiResponse = await getOpenAIResponse(question);
        
        enhancedResults.push({
          question: question,
          answer: answer,
          evaluation: evalResult.evaluation,
          corrected_answer: evalResult.evaluation === 'wrong' ? evalResult.corrected_answer : '',
          openai_response: openaiResponse
        });
      }

      // Enhanced CSV
      const csvLines = [
        'Question,Answer,Evaluation,Corrected_Answer,OpenAI_Response',
        ...enhancedResults.map(({ question, answer, evaluation, corrected_answer, openai_response }) => {
          const q = question.replace(/"/g, '""');
          const a = answer.replace(/"/g, '""');
          const ca = corrected_answer.replace(/"/g, '""');
          const oai = openai_response.replace(/"/g, '""');
          return `"${q}","${a}","${evaluation}","${ca}","${oai}"`;
        })
      ];
      const csvPath = path.join(__dirname, `${fileBase}.csv`);
      fs.writeFileSync(csvPath, csvLines.join('\n'), 'utf8');
      console.log(` Saved enhanced Q&A pairs to ${csvPath}`);

    } catch (err) {
      console.error(` Fatal error for user ${userId}:`, err);
    }
  }

  console.log('\nALL USERS PROCESSED.');
  process.exit(0);
})();
