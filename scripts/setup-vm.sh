#!/usr/bin/env bash
# One-time VM preparation (Debian 12/13 or Ubuntu): DNS check + Docker Engine + Compose plugin.
#   ./scripts/setup-vm.sh
# Safe to re-run: every step checks whether it is already done.
set -euo pipefail

say() { printf '\n==> %s\n' "$*"; }

say "Checking DNS"
if ! grep -q '^nameserver' /etc/resolv.conf; then
  # Some Pextra images write an empty resolv.conf via dhcpcd. resolv.conf.head is kept
  # by dhcpcd on every regeneration, so the fix survives reboots.
  echo "No nameserver configured; adding public resolvers"
  sudo cp -a /etc/resolv.conf "/etc/resolv.conf.bak-$(date +%F)"
  printf 'nameserver 9.9.9.9\nnameserver 1.1.1.1\nnameserver 8.8.8.8\n' | sudo tee /etc/resolv.conf.head >/dev/null
  { cat /etc/resolv.conf.head; grep '^#' "/etc/resolv.conf.bak-$(date +%F)" || true; } | sudo tee /etc/resolv.conf >/dev/null
fi
getent hosts download.docker.com >/dev/null && echo "DNS OK"

say "Installing Docker"
if command -v docker >/dev/null; then
  echo "Docker already installed: $(docker --version)"
else
  . /etc/os-release
  case "$ID" in debian|ubuntu) ;; *) echo "Unsupported distro: $ID" >&2; exit 1 ;; esac
  export DEBIAN_FRONTEND=noninteractive
  sudo apt-get update -qq
  sudo apt-get install -y -qq ca-certificates curl
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  sudo apt-get update -qq
  sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi
sudo systemctl enable --now docker

if ! id -nG "$USER" | tr ' ' '\n' | grep -qx docker; then
  sudo usermod -aG docker "$USER"
  echo "Added $USER to the docker group: log out and back in before using docker without sudo"
fi

say "Done"
docker --version
docker compose version
