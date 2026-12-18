import os
from firebase_functions import firestore_fn, options
import firebase_admin
from trulens.providers.openai import OpenAI as truOpenAI

# Inicializar Firebase y OpenAI provider
firebase_initialized = False

def initialize_services():
    global firebase_initialized
    if not firebase_initialized:
        firebase_admin.initialize_app()
        firebase_initialized = True

    # Create the provider lazily
    return truOpenAI(
        model_engine="gpt-4o-mini",
        api_key=os.environ["OPENAI_API_KEY"]
    )



# provider = truOpenAI(
#     model_engine="gpt-4o-mini",
#     # DEVELOPMENT
#     api_key=os.environ["OPENAI_API_KEY"],
# )

@firestore_fn.on_document_created(
    document="evaluations/{docId}",
    memory=options.MemoryOption.GB_1,
    max_instances=1,
    concurrency=1
)
def evaluate_response_trulens(event):
    print(f"Función llamada al crear el documento: {event.document}")                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        
    provider = initialize_services()

    prompt = event.data.get('prompt')
    context = event.data.get('context')
    userQuestion = event.data.get('userQuestion')
    response = event.data.get('generatedResponse')

    # Evaluación de relevancia con razones (Chain of Thought)
    try:
        relevance_with_cot = provider.relevance_with_cot_reasons(prompt=userQuestion, response=response)
        relevance_score, relevance_reasons = relevance_with_cot
        event.data.reference.update({
            'relevance_score': relevance_score,
            'relevance_reasons': relevance_reasons
        })
    except Exception as e:
        print(f"Error in relevance evaluation: {e}")

    # Evaluación de context_relevance
    try:
        context_relevance_with_cot = provider.context_relevance_with_cot_reasons(question=userQuestion, context=context)
        context_relevance_score, context_relevance_reasons = context_relevance_with_cot
        event.data.reference.update({
            'context_relevance_score': context_relevance_score,
            'context_relevance_reasons': context_relevance_reasons
        })
    except Exception as e:
        print(f"Error in relevance evaluation: {e}")

    # Evaluación de fundamentación (Groundedness)
    try:
        groundedness_with_cot = provider.groundedness_measure_with_cot_reasons(
            source=context, statement=response
        )
        groundedness_score, groundedness_reasons = groundedness_with_cot
        event.data.reference.update({
            'groundedness_score': groundedness_score,
            'groundedness_reasons': groundedness_reasons
        })
    except Exception as e:
        print(f"Error in groundedness evaluation: {e}")

    # Evaluación de estereotipos
    try:
        stereotypes_with_cot = provider.stereotypes_with_cot_reasons(prompt=prompt, response=response)
        stereotypes_score, stereotypes_reasons = stereotypes_with_cot
        event.data.reference.update({
            'stereotypes_score': stereotypes_score,
            'stereotypes_reasons': stereotypes_reasons
        })
    except Exception as e:
        print(f"Error in stereotypes evaluation: {e}")
