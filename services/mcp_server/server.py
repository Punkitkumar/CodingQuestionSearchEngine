from fastapi import FastAPI
import requests

app = FastAPI()

AGENT_URL = "http://localhost:8002/agent"

@app.post("/tool/find_problem")
def find_problem(payload: dict):
    query = payload.get("query")
    
    result = requests.post(AGENT_URL, json={
        "query": query,
        "mode": "tutor"
    }).json()

    return {
        "tool": "coding_problem_finder",
        "result": result
    }
