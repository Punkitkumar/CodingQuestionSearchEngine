#!/usr/bin/env bash
set -e

ROOT_DIR=$(cd "$(dirname "$0")" && pwd)

kill_pid_file() {
  if [ -f "$1" ]; then
    pid=$(cat "$1" 2>/dev/null || true)
    if [ -n "$pid" ]; then
      kill -9 "$pid" 2>/dev/null || true
      echo "killed pid $pid from $1"
    fi
    rm -f "$1"
  fi
}

echo "Stopping services..."
kill_pid_file "$ROOT_DIR/gateway.pid"
kill_pid_file "$ROOT_DIR/rag.pid"
kill_pid_file "$ROOT_DIR/retrieval.pid"
kill_pid_file "$ROOT_DIR/mcp.pid"
kill_pid_file "$ROOT_DIR/redis.pid"

if command -v docker >/dev/null 2>&1; then
  if docker ps -q -f name=coding_redis | grep -q .; then
    docker stop coding_redis >/dev/null 2>&1 || true
    docker rm coding_redis >/dev/null 2>&1 || true
    echo "stopped docker coding_redis"
  fi
fi

# Stop system redis-server if active
if command -v systemctl >/dev/null 2>&1; then
  if systemctl is-active --quiet redis-server; then
    sudo systemctl stop redis-server || true
    sudo systemctl disable redis-server || true
    echo "stopped system redis-server"
  fi
else
  if command -v redis-cli >/dev/null 2>&1; then
    redis-cli shutdown || true
    echo "shutdown redis via redis-cli"
  fi
fi

pkill -f uvicorn 2>/dev/null || true
echo "All services stopped."