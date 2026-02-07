#!/usr/bin/env bash
set -euo pipefail

MODE=${1:-disable}

echo "Running fix_docker_apt.sh mode=$MODE"

if [ "$MODE" = "disable" ]; then
  echo "Disabling Docker apt source and removing conflicting key files (safe)."
  sudo mv /etc/apt/sources.list.d/docker.list /etc/apt/sources.list.d/docker.list.disabled 2>/dev/null || true
  sudo rm -f /etc/apt/keyrings/docker.gpg /etc/apt/keyrings/docker.asc /usr/share/keyrings/docker-archive-keyring.gpg 2>/dev/null || true
  echo "Updated apt sources; running sudo apt update"
  sudo apt update
  echo "Done. You can now install packages (eg. sudo apt install -y redis-server)."
  exit 0
fi

if [ "$MODE" = "fix" ]; then
  echo "Attempting to rebuild Docker apt keyring and source (requires internet access)."
  sudo rm -f /etc/apt/sources.list.d/docker.list /etc/apt/sources.list.d/docker.list.disabled 2>/dev/null || true
  sudo rm -f /etc/apt/keyrings/docker.gpg /etc/apt/keyrings/docker.asc /usr/share/keyrings/docker-archive-keyring.gpg 2>/dev/null || true
  sudo mkdir -p /etc/apt/keyrings
  echo "Downloading Docker GPG key..."
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  echo "Writing Docker apt source list..."
  OS_CODENAME=$(lsb_release -cs)
  ARCH=$(dpkg --print-architecture)
  echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu ${OS_CODENAME} stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
  echo "Updating apt..."
  sudo apt update
  echo "Docker apt repository rebuilt. You can now install docker packages if desired."
  exit 0
fi

echo "Unknown mode: $MODE. Use 'disable' (default) or 'fix'."
exit 2
