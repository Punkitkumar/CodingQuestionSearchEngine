from fastapi import FastAPI
from pydantic import BaseModel
import requests
import google.genai as genai
import os
from dotenv import load_dotenv
from time import time
from fastapi import Request
import logging

# Load environment variables from .env file
load_dotenv()

app = FastAPI()

# setup logging
logs_dir = os.path.join(os.path.dirname(__file__), '..', 'logs')
os.makedirs(logs_dir, exist_ok=True)
logger = logging.getLogger('rag')
logger.setLevel(logging.INFO)
fh = logging.FileHandler(os.path.join(logs_dir, 'rag_latency.log'))
fh.setFormatter(logging.Formatter('%(asctime)s %(levelname)s %(message)s'))
logger.addHandler(fh)


@app.middleware("http")
async def log_latency(request: Request, call_next):
    start = time()
    response = await call_next(request)
    latency = round(time() - start, 3)
    logger.info(f"latency={latency} path={request.url.path}")
    return response

def get_gemini_client():
    api_key = os.getenv("GOOGLE_API_KEY")
    if not api_key:
        raise ValueError("GOOGLE_API_KEY environment variable is not set. Please create a .env file with GOOGLE_API_KEY=your_key or export the environment variable.")
    return genai.Client(api_key=api_key)

RETRIEVAL_URL = "http://localhost:8000/search"

class RAGRequest(BaseModel):
    query: str

@app.post("/rag")
def rag(req: RAGRequest):
    # 1. Call retrieval service
    resp = requests.post(RETRIEVAL_URL, json={
        "query": req.query,
        "k": 3
    }).json()

    # Format the retrieved problems for the prompt
    docs_text = ""
    best_result = None
    for result in resp["results"]:
        docs_text += f"- {result.get('title', 'Unknown')}: {result['text']}\n"
        if not best_result:
            best_result = result

    # 2. LLM reasoning
    prompt = f"""
User query: {req.query}

Relevant problems:
{docs_text}

Provide the best match problem title and first hint for solving it.
"""

    client = get_gemini_client()
    response = client.models.generate_content(
        model="models/gemini-2.5-flash",
        contents=prompt
    )

    return {
        "query": req.query,
        "answer": response.text,
        "best_match": {
            "id": best_result.get("id"),
            "title": best_result.get("title"),
            "link": best_result.get("link", ""),
            "difficulty": best_result.get("difficulty", "")
        } if best_result else None
    }


@app.get("/health")
def health():
    return {"status": "ok", "service": "rag_service"}
