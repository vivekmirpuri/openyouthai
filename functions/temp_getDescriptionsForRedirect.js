async function getDescriptionsForRedirect(row) {
  const web = row.web;
  
  if (!web) return null;

  const prompt = `For this web: ${web} generate a 150 meaningful words description to populate a vector database: the intent is to then redirect clients using a RAG chatbox and list these matches`;
  
  try {
    const openai = new OpenAI({
      apiKey: OPENAI_AEA_API_KEY.value(),
    });
    
    const completion = await openai.chat.completions.create({
      messages: [{ role: "user", content: prompt }],
      model: openaiModel,
      temperature: 0.7,
    });

    return completion.choices[0].message.content;
  } catch (error) {
    console.error('Error generating description:', error);
    return null;
  }
}
