#!/usr/bin/env bash
set -euo pipefail

echo "Normalize Docker apt source files to use /etc/apt/keyrings/docker.gpg"

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root (sudo)" >&2
  exit 1
fi

KEYRING_DIR=/etc/apt/keyrings
KEYRING_FILE=$KEYRING_DIR/docker.gpg

mkdir -p "$KEYRING_DIR"

if [ ! -f "$KEYRING_FILE" ]; then
  echo "docker.gpg keyring not found; fetching..."
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o "$KEYRING_FILE"
  echo "Wrote $KEYRING_FILE"
fi

FOUND=0
for f in /etc/apt/sources.list.d/*; do
  if [ -f "$f" ] && grep -q "download.docker.com" "$f" 2>/dev/null; then
    FOUND=1
    echo "Processing $f"
    cp -a "$f" "$f.bak"
    # Replace any signed-by=... with the normalized keyring path
    sed -E "s|signed-by=[^ ]+|signed-by=$KEYRING_FILE|g" "$f.bak" > "$f"
    echo "Updated $f (backup at $f.bak)"
  fi
done

if [ $FOUND -eq 0 ]; then
  echo "No docker apt source files found under /etc/apt/sources.list.d"
else
  echo "Run 'apt update' to refresh packages: sudo apt update"
fi

echo "Done."
