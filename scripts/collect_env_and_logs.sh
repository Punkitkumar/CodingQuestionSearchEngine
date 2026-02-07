#!/usr/bin/env bash
set -euo pipefail

OUT=collect_output.txt
echo "Collecting environment and logs to $OUT"
rm -f "$OUT"

echo "=== date ===" >> "$OUT"
date >> "$OUT" 2>&1

echo "\n=== uname -a ===" >> "$OUT"
uname -a >> "$OUT" 2>&1

echo "\n=== lsb_release -a (if available) ===" >> "$OUT"
lsb_release -a >> "$OUT" 2>&1 || true

echo "\n=== Python venv existence ===" >> "$OUT"
if [ -f ".venv/bin/activate" ]; then echo ".venv exists" >> "$OUT"; else echo ".venv not found" >> "$OUT"; fi

echo "\n=== apt sources referencing docker ===" >> "$OUT"
grep -R "download.docker.com" /etc/apt 2>/dev/null || echo "none" >> "$OUT"

echo "\n=== /etc/apt/keyrings listing ===" >> "$OUT"
ls -la /etc/apt/keyrings 2>/dev/null || true

echo "\n=== /usr/share/keyrings listing ===" >> "$OUT"
ls -la /usr/share/keyrings 2>/dev/null || true

echo "\n=== contents of docker apt files (if present) ===" >> "$OUT"
for f in /etc/apt/sources.list.d/docker* /etc/apt/keyrings/docker* /usr/share/keyrings/docker*; do
  if [ -e "$f" ]; then
    echo "--- $f ---" >> "$OUT"
    sudo cat "$f" >> "$OUT" 2>&1 || true
  fi
done

echo "\n=== dpkg --print-architecture ===" >> "$OUT"
dpkg --print-architecture >> "$OUT" 2>&1 || true

echo "\n=== systemctl status docker (if available) ===" >> "$OUT"
systemctl status docker 2>&1 | sed -n '1,200p' >> "$OUT" || true

echo "\n=== systemctl status redis-server (if available) ===" >> "$OUT"
systemctl status redis-server 2>&1 | sed -n '1,200p' >> "$OUT" || true

echo "\n=== docker ps -a ===" >> "$OUT"
docker ps -a 2>&1 | sed -n '1,200p' >> "$OUT" || true

echo "\n=== redis-cli ping (if available) ===" >> "$OUT"
if command -v redis-cli >/dev/null 2>&1; then redis-cli ping >> "$OUT" 2>&1 || true; else echo "redis-cli not found" >> "$OUT"; fi

echo "\n=== last 200 lines of logs/gateway.log ===" >> "$OUT"
tail -n 200 logs/gateway.log 2>/dev/null >> "$OUT" || true

echo "\n=== last 200 lines of logs/rag.log ===" >> "$OUT"
tail -n 200 logs/rag.log 2>/dev/null >> "$OUT" || true

echo "\n=== last 200 lines of logs/retrieval.log ===" >> "$OUT"
tail -n 200 logs/retrieval.log 2>/dev/null >> "$OUT" || true

echo "\n=== last 200 lines of logs/gateway_cache.log ===" >> "$OUT"
tail -n 200 logs/gateway_cache.log 2>/dev/null >> "$OUT" || true

echo "\nCollection complete. Output file: $OUT"
echo "Please paste the contents here or attach the file." 
