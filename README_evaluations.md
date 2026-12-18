# Chat Correctness Analysis - YouthAI

## Overview
El sistema compara las respuestas del chatbot con respuestas estándar de GPT, evaluando no solo la precisión sino también la especificidad y utilidad de la información proporcionada.

---

## Procedimiento de Análisis

### 1. Extracción de Datos de Chats
```javascript
async function getAllUserQAPairs(userId) {
  // Obtiene todos los documentos de chat de un usuario específico
  const snap = await firestore
    .collection('chats')
    .where('userId', '==', userId)
    .get();
  
  // Extrae pares pregunta-respuesta de los mensajes
  for (let i = 0; i + 1 < messages.length; i += 2) {
    const q = messages[i].content?.trim() || '';      // Pregunta del usuario
    const a = messages[i+1].content?.trim() || '';    // Respuesta del chatbot
    if (q) qaPairs.push({ question: q, answer: a });
  }
}
```

### 2. Evaluación de Correctness
```javascript
async function evaluateAnswer(question, answer, context = null) {
  const prompt = `
  You are an expert at evaluating chatbot responses to user questions. 
  
  Evaluate the chatbot's answer as:
  - "correct": The answer is accurate, complete, and directly addresses the user's question. This includes cases where the chatbot provides MORE specific, detailed, or comprehensive information than a standard GPT response would offer.
  - "partially correct": The answer contains some correct information but is incomplete, vague, or partially addresses the question
  - "wrong": The answer is incorrect, irrelevant, or doesn't address the user's question at all
  
  Guidelines:
  - If the answer is factually accurate and helpful, mark it as "correct"
  - If the answer is MORE specific, detailed, or comprehensive than what GPT would typically provide, mark it as "correct" (this is valuable to users)
  - If the answer has some correct elements but is incomplete or unclear, mark it as "partially correct"  
  - If the answer is factually wrong, irrelevant, or doesn't help the user, mark it as "wrong"
  `;
}
```

### 3. Comparación con Respuesta Estándar de GPT
```javascript
async function getOpenAIResponse(question) {
  const prompt = `
  You are an expert assistant helping users with questions about education, employment, training programs, and career guidance. 
  
  Please provide a comprehensive, accurate, and helpful response to the following question. Your answer should be:
  - Factually correct and up-to-date
  - Comprehensive but concise
  - Practical and actionable when possible
  - Written in a helpful, professional tone
  `;
}
```

---

## Criterios de Evaluación

### ✅ **CORRECTA**
- Respuesta precisa y completa
- Aborda directamente la pregunta del usuario
- **Incluye casos donde el chatbot proporciona información MÁS específica, detallada o completa que una respuesta estándar de GPT**

### ⚠️ **PARCIALMENTE CORRECTA**
- Contiene información correcta pero incompleta
- Respuesta vaga o que aborda parcialmente la pregunta
- Algunos elementos correctos pero no todos

### ❌ **ERRÓNEA**
- Respuesta incorrecta o irrelevante
- No aborda la pregunta del usuario
- Información factualmente incorrecta

---

## Proceso Completo

Para cada usuario en la lista `userIds`:

1. **Extrae todos los chats** del usuario desde Firestore
2. **Obtiene pares pregunta-respuesta** de los mensajes
3. **Para cada par Q&A**:
   - Evalúa la respuesta del chatbot usando `evaluateAnswer()`
   - Genera una respuesta estándar de GPT usando `getOpenAIResponse()`
   - Compara ambas respuestas
4. **Guarda resultados** en archivos JSON y CSV con:
   - Pregunta original
   - Respuesta del chatbot
   - Evaluación: `"correct"`, `"partially correct"`, o `"wrong"`
   - Respuesta corregida (si la evaluación es "wrong")
   - Respuesta estándar de GPT para comparación

---

## Valor Agregado del Sistema

El análisis reconoce que **respuestas más específicas y detalladas son mejores que respuestas genéricas**, incluso si ambas son correctas. Esto valora el conocimiento especializado del chatbot sobre respuestas genéricas de GPT.

**En resumen**: El sistema compara las respuestas del chatbot con respuestas estándar de GPT, evaluando no solo la precisión sino también la especificidad y utilidad de la información proporcionada.

---

*Archivo: `functions/chatAnalisis.js`*
*Método: Evaluación comparativa de respuestas reales* 