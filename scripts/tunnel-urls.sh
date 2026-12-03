#!/usr/bin/env bash
# Print the current public tunnel URLs and keep ntfy's NTFY_BASE_URL in .env up to date.
# Quick Tunnel URLs change every time a tunnel container restarts, so run this before a demo.
#   ./scripts/tunnel-urls.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

url_of() { docker logs "$1" 2>&1 | grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' | tail -1; }

APP="$(url_of tunnel-app)"; NTFY="$(url_of tunnel-ntfy)"; SHOP="$(url_of tunnel-shop)"
[[ -n "$APP$NTFY$SHOP" ]] || { echo "No tunnels running. Start them: docker compose --profile public up -d" >&2; exit 1; }

printf 'Dashboard        %s\n' "$APP"
printf 'ntfy (phone)     %s\n' "$NTFY"
printf 'Competitor page  %s\n' "$SHOP"

touch .env
current="$(grep -E '^NTFY_BASE_URL=' .env | cut -d= -f2- || true)"
if [[ -n "$NTFY" && "$current" != "$NTFY" ]]; then
  if grep -qE '^NTFY_BASE_URL=' .env; then
    sed -i -E "s#^NTFY_BASE_URL=.*#NTFY_BASE_URL=$NTFY#" .env
  else
    echo "NTFY_BASE_URL=$NTFY" >> .env
  fi
  docker compose up -d ntfy >/dev/null 2>&1
  echo
  echo "ntfy URL changed: updated .env and restarted ntfy."
  echo "Update the server URL of your subscription in the ntfy phone app."
fi
