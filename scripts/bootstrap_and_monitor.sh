#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT_DIR"

MAX_ATTEMPTS=${MAX_ATTEMPTS:-5}
SLEEP_BETWEEN=${SLEEP_BETWEEN:-5}

echo "Bootstrap and monitor (max attempts=$MAX_ATTEMPTS)"

attempt=1
while [ $attempt -le $MAX_ATTEMPTS ]; do
  echo "\n=== Attempt $attempt/$MAX_ATTEMPTS ==="

  echo "Running start.sh"
  bash ./start.sh || true

  echo "Waiting for services to start..."
  sleep $SLEEP_BETWEEN

  # check gateway health
  GATEWAY_URL=${GATEWAY_URL:-http://localhost:8004/health}
  RETR_URL=${RETR_URL:-http://localhost:8000/health}
  RAG_URL=${RAG_URL:-http://localhost:8001/health}

  ok=0
  echo "Checking $GATEWAY_URL"
  if command -v curl >/dev/null 2>&1; then
    gw=$(curl -sSf "$GATEWAY_URL" || true)
    echo "gateway: $gw"
    retc=$?
  else
    echo "curl not found; cannot check HTTP endpoints";
    retc=1
  fi

  # Simple parse: consider healthy if gateway returned JSON and contains overall:true
  if [ $retc -eq 0 ]; then
    echo "$gw" | grep -q '"overall": true' && ok=1 || ok=0
  fi

  if [ $ok -eq 1 ]; then
    echo "All services report healthy. Running functional tests..."
    bash ./scripts/run_tests.sh && echo "Functional tests passed." || echo "Functional tests FAILED. Check logs."
    exit 0
  fi

  echo "Gateway not healthy yet. Gathering logs (tail -n 200)..."
  tail -n 200 logs/gateway.log 2>/dev/null || true
  tail -n 200 logs/rag.log 2>/dev/null || true
  tail -n 200 logs/retrieval.log 2>/dev/null || true
  tail -n 200 logs/gateway_cache.log 2>/dev/null || true

  echo "Attempting automatic fixes..."

  # If apt is available try to ensure redis-server is installed and running
  if command -v redis-server >/dev/null 2>&1; then
    echo "redis-server binary found"
    if command -v systemctl >/dev/null 2>&1; then
      sudo systemctl enable --now redis-server || true
    fi
  elif command -v apt-get >/dev/null 2>&1; then
    echo "Installing redis-server via apt (requires sudo)..."
    sudo bash ./scripts/fix_docker_apt.sh disable || true
    sudo apt update || true
    sudo apt install -y redis-server || true
    sudo systemctl enable --now redis-server || true
  elif command -v docker >/dev/null 2>&1; then
    echo "Starting redis via docker (coding_redis)..."
    docker run -d --name coding_redis -p 6379:6379 redis:7 >/dev/null 2>&1 || docker start coding_redis >/dev/null 2>&1 || true
  else
    echo "No redis installer available (apt/docker). Please install Redis or Docker." >&2
  fi

  echo "Stopping any running uvicorn processes to allow a clean restart"
  pkill -f uvicorn 2>/dev/null || true
  sleep 2
  attempt=$((attempt+1))
done

echo "Reached max attempts ($MAX_ATTEMPTS). Last logs below."
tail -n 400 logs/gateway.log 2>/dev/null || true
tail -n 400 logs/rag.log 2>/dev/null || true
tail -n 400 logs/retrieval.log 2>/dev/null || true
exit 1
