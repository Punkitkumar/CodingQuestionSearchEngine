from fastapi import FastAPI, Request
import requests
import redis
import json
import os
import logging
from time import time
from pydantic import BaseModel, ConfigDict

app = FastAPI()

# Ensure logs directory exists
logs_dir = os.path.join(os.path.dirname(os.path.dirname(__file__)), '..', 'logs')
os.makedirs(logs_dir, exist_ok=True)
LOG_PATH = os.path.join(logs_dir, 'gateway_cache.log')

# configure logger
logger = logging.getLogger('gateway')
logger.setLevel(logging.INFO)
fh = logging.FileHandler(LOG_PATH)
fh.setFormatter(logging.Formatter('%(asctime)s %(levelname)s %(message)s'))
logger.addHandler(fh)

# Agent URL can be overridden with AGENT_URL env var for testing
AGENT_URL = os.getenv("AGENT_URL", "http://localhost:8002/agent")

# Require Redis (no in-memory fallback). Fail fast if Redis unavailable.
try:
    cache = redis.Redis(host=os.getenv("REDIS_HOST", "localhost"), decode_responses=True)
    cache.ping()
    _use_redis = True
except Exception as e:
    raise SystemExit("Redis is required and not reachable. Start Redis via Docker: ./start.sh (requires docker). Error: %s" % e)


@app.middleware("http")
async def log_latency(request: Request, call_next):
    start = time()
    response = await call_next(request)
    print("Latency:", round(time() - start, 3), "seconds")
    return response


class AskRequest(BaseModel):
    model_config = ConfigDict(
        extra='allow',
        json_schema_extra={
            "example": {
                "query": "How do I reverse a linked list?",
                "mode": "tutor"
            }
        }
    )
    query: str = ""
    mode: str = "tutor"


@app.post("/ask")
def ask(payload: AskRequest):
    q = payload.query
    mode = payload.mode
    key = f"q:{q}:{mode}"

    # Check cache (Redis required)
    try:
        if cache.exists(key):
            val = cache.get(key)
            logger.info(f"cache_hit key={key}")
            return {"source": "cache", "data": json.loads(val)}
        else:
            logger.info(f"cache_miss key={key}")
    except Exception as e:
        logger.exception(f"cache_error key={key} err={e}")

    # Call agent (or RAG) service
    try:
        resp = requests.post(AGENT_URL, json=payload.model_dump(), timeout=15)
        resp.raise_for_status()
        result = resp.json()
    except Exception as e:
        return {"error": "agent_unreachable", "details": str(e)}

    # Save to cache (Redis required)
    try:
        cache.set(key, json.dumps(result), ex=3600)
        logger.info(f"cache_set key={key}")
    except Exception as e:
        logger.exception(f"cache_set_error key={key} err={e}")

    return {"source": "live", "data": result}


@app.get("/health")
def health():
    """Health check for gateway: checks agent, retrieval and redis."""
    agent_status = {"ok": False}
    retrieval_status = {"ok": False}
    redis_status = {"ok": False}

    # check agent (AGENT_URL)
    try:
        r = requests.get(os.getenv('AGENT_URL', AGENT_URL).replace('/agent', '/health'), timeout=2)
        agent_status = {"ok": r.status_code == 200, "status_code": r.status_code}
    except Exception as e:
        agent_status = {"ok": False, "error": str(e)}

    # check retrieval
    try:
        r2 = requests.get(os.getenv('RETRIEVAL_URL', 'http://localhost:8000/health'), timeout=2)
        retrieval_status = {"ok": r2.status_code == 200, "status_code": r2.status_code}
    except Exception as e:
        retrieval_status = {"ok": False, "error": str(e)}

    # check redis
    if _use_redis and cache is not None:
        try:
            cache.ping()
            redis_status = {"ok": True}
        except Exception as e:
            redis_status = {"ok": False, "error": str(e)}
    else:
        redis_status = {"ok": False, "mode": "memory-fallback"}

    overall = agent_status.get("ok") and retrieval_status.get("ok")
    return {"gateway": {"ok": True}, "agent": agent_status, "retrieval": retrieval_status, "redis": redis_status, "overall": overall}
