from sentence_transformers import SentenceTransformer
import chromadb
import json
import os

model = SentenceTransformer("all-MiniLM-L6-v2")

# Use persistent client
script_dir = os.path.dirname(os.path.abspath(__file__))
db_path = os.path.join(script_dir, "..", "..", "chroma_db")
client = chromadb.PersistentClient(path=db_path)
collection = client.get_or_create_collection("coding_problems")

script_dir = os.path.dirname(os.path.abspath(__file__))
data_path = os.path.join(script_dir, "data", "problems.json")

with open(data_path) as f:
    problems = json.load(f)

texts = [
    f"{p['title']} {p['description']} {' '.join(p['tags'])}"
    for p in problems
]

embeddings = model.encode(texts)

for i, p in enumerate(problems):
    collection.add(
        ids=[p["id"]],
        documents=[texts[i]],
        embeddings=[embeddings[i]],
        metadatas=[{
            "title": p.get("title", ""),
            "link": p.get("link", ""),
            "difficulty": p.get("difficulty", ""),
            "description": p.get("description", "")
        }]
    )

print("Vector DB populated with", len(problems), "problems.")
