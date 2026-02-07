#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT_DIR"

GATEWAY=${GATEWAY:-http://localhost:8004}

echo "Running functional tests against $GATEWAY"

if ! command -v curl >/dev/null 2>&1; then
  echo "curl required for tests" >&2
  exit 2
fi

echo "1) Health endpoints"
curl -sSf "$GATEWAY/health" | jq . || { echo "gateway health failed"; exit 3; }
curl -sSf http://localhost:8000/health | jq . || { echo "retrieval health failed"; exit 3; }
curl -sSf http://localhost:8001/health | jq . || { echo "rag health failed"; exit 3; }

echo "2) Gateway ask flow (live -> cache)"
PAY='{"query":"two sum","mode":"tutor"}'
R1=$(curl -sS -X POST "$GATEWAY/ask" -H 'Content-Type: application/json' -d "$PAY") || { echo "gateway ask failed"; exit 4; }
echo "First response: $R1"
sleep 1
R2=$(curl -sS -X POST "$GATEWAY/ask" -H 'Content-Type: application/json' -d "$PAY") || { echo "gateway ask 2 failed"; exit 4; }
echo "Second response: $R2"

echo "Basic tests completed. Inspect outputs above for 'source': 'live' then 'cache'."
exit 0
