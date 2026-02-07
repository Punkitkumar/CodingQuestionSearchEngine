from fastapi import FastAPI
from pydantic import BaseModel
from sentence_transformers import SentenceTransformer
import chromadb
import os
from time import time
from fastapi import Request
import logging

app = FastAPI()

# setup logging
logs_dir = os.path.join(os.path.dirname(__file__), '..', 'logs')
os.makedirs(logs_dir, exist_ok=True)
logger = logging.getLogger('retrieval')
logger.setLevel(logging.INFO)
fh = logging.FileHandler(os.path.join(logs_dir, 'retrieval_latency.log'))
fh.setFormatter(logging.Formatter('%(asctime)s %(levelname)s %(message)s'))
logger.addHandler(fh)


@app.middleware("http")
async def log_latency(request: Request, call_next):
    start = time()
    response = await call_next(request)
    latency = round(time() - start, 3)
    logger.info(f"latency={latency} path={request.url.path}")
    return response

model = SentenceTransformer("all-MiniLM-L6-v2")

# Use persistent client to match embedding service
script_dir = os.path.dirname(os.path.abspath(__file__))
db_path = os.path.join(script_dir, "..", "..", "chroma_db")
client = chromadb.PersistentClient(path=db_path)
collection = client.get_or_create_collection("coding_problems")

class SearchRequest(BaseModel):
    query: str
    k: int = 3

@app.post("/search")
def search(req: SearchRequest):
    embedding = model.encode(req.query)

    results = collection.query(
        query_embeddings=[embedding],
        n_results=req.k,
        include=["documents", "metadatas", "distances"]
    )

    response = []
    for i in range(len(results["ids"][0])):
        result = {
            "id": results["ids"][0][i],
            "text": results["documents"][0][i]
        }
        # Add metadata if available
        if results.get("metadatas") and i < len(results["metadatas"][0]) and results["metadatas"][0][i]:
            metadata = results["metadatas"][0][i]
            result["title"] = metadata.get("title", "")
            result["link"] = metadata.get("link", "")
            result["difficulty"] = metadata.get("difficulty", "")
        response.append(result)

    return {
        "query": req.query,
        "results": response
    }


@app.get("/health")
def health():
    return {"status": "ok", "service": "retrieval_api"}
