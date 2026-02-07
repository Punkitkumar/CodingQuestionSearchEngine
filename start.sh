#!/usr/bin/env bash
set -e

ROOT_DIR=$(cd "$(dirname "$0")" && pwd)
VENV="$ROOT_DIR/.venv/bin/activate"

echo "Starting services from $ROOT_DIR"

if [ -f "$VENV" ]; then
  # shellcheck disable=SC1090
  source "$VENV"
else
  echo "Virtualenv not found at $VENV. Activate your venv or create .venv." >&2
fi

mkdir -p "$ROOT_DIR/logs"

echo "Starting Redis (system or Docker required)..."
if command -v redis-server >/dev/null 2>&1; then
  echo "Found system redis-server. Attempting to start via systemctl..."
  if command -v systemctl >/dev/null 2>&1; then
    sudo systemctl enable --now redis-server || true
    echo "Started system redis-server (systemctl)"
  else
    echo "systemctl not available; starting redis-server directly in background"
    redis-server --save "" --appendonly no > "$ROOT_DIR/logs/redis.log" 2>&1 &
    echo $! > "$ROOT_DIR/redis.pid"
  fi
elif command -v apt-get >/dev/null 2>&1; then
  echo "redis-server not found; attempting to install via apt (requires sudo)..."
  sudo apt update
  sudo apt install -y redis-server
  sudo systemctl enable --now redis-server || true
  echo "Installed and started redis-server via apt"
elif command -v docker >/dev/null 2>&1; then
  # If a container named coding_redis exists and is running, reuse it. Otherwise start it.
  EXISTING=$(docker ps -a --filter "name=coding_redis" --format "{{.Names}}") || true
  if [ -n "$EXISTING" ]; then
    docker start coding_redis > "$ROOT_DIR/logs/redis_docker.start" 2>&1 || true
    echo "Started existing coding_redis container"
  else
    docker run -d --name coding_redis -p 6379:6379 redis:7 > "$ROOT_DIR/logs/redis_docker.id" 2>&1
    echo "Started redis via docker (coding_redis)"
  fi
else
  echo "Neither redis-server nor docker available; please install Redis or Docker and retry." >&2
  exit 1
fi

echo "Starting Retrieval API (8000)..."
cd "$ROOT_DIR/services/retrieval_api"
uvicorn main:app --reload --port 8000 > "$ROOT_DIR/logs/retrieval.log" 2>&1 &
echo $! > "$ROOT_DIR/retrieval.pid"

echo "Starting RAG Service (8001)..."
cd "$ROOT_DIR/services/rag_service"
uvicorn main:app --reload --port 8001 > "$ROOT_DIR/logs/rag.log" 2>&1 &
echo $! > "$ROOT_DIR/rag.pid"

echo "Starting MCP Server (8003)..."
if [ -f "$ROOT_DIR/services/mcp_server/server.py" ]; then
  cd "$ROOT_DIR/services/mcp_server"
  uvicorn server:app --reload --port 8003 > "$ROOT_DIR/logs/mcp.log" 2>&1 &
  echo $! > "$ROOT_DIR/mcp.pid"
else
  echo "No MCP server found, skipping (services/mcp_server/server.py not present)"
fi

echo "Starting Gateway (8004)..."
cd "$ROOT_DIR/services/gateway"
# ensure AGENT_URL defaults to RAG
AGENT_URL=${AGENT_URL:-http://localhost:8001/rag}
AGENT_URL="$AGENT_URL" uvicorn main:app --reload --port 8004 > "$ROOT_DIR/logs/gateway.log" 2>&1 &
echo $! > "$ROOT_DIR/gateway.pid"

echo "======================================"
echo "System is running"
echo "Gateway: http://localhost:8004/docs"
echo "======================================"
