#!/usr/bin/env bash
# Create the competitor price watch with an ntfy notification (idempotent).
#   ./scripts/seed-watch.sh
# Requires NTFY_TOPIC in .env and the stack running (docker compose up -d).
set -euo pipefail
. "$(dirname "$0")/_api.sh"

: "${NTFY_TOPIC:?Set NTFY_TOPIC in .env (copy .env.example)}"
WATCH_URL="http://fake-shop/"

watches="$(api GET /watch)"

# A fresh install ships with two example watches; remove them
echo "$watches" | python3 -c '
import json, sys
examples = {"https://news.ycombinator.com/", "https://changedetection.io/CHANGELOG.txt"}
for uuid, w in json.load(sys.stdin).items():
    if w.get("url") in examples:
        print(uuid)' | while read -r uuid; do
  api DELETE "/watch/$uuid" >/dev/null && echo "Removed example watch $uuid"
done

existing="$(echo "$watches" | python3 -c "
import json, sys
print(next((u for u, w in json.load(sys.stdin).items() if w.get('url') == '$WATCH_URL'), ''))")"
if [[ -n "$existing" ]]; then
  echo "Competitor watch already exists: $existing"
  exit 0
fi

payload="$(NTFY_TOPIC="$NTFY_TOPIC" WATCH_URL="$WATCH_URL" python3 -c '
import json, os
print(json.dumps({
    "url": os.environ["WATCH_URL"],
    "title": "RivalAudio - SoundWave Pro Earbuds (competitor)",
    # restock_diff reads price and availability from schema.org product data
    "processor": "restock_diff",
    "time_between_check": {"minutes": 1},
    "notification_urls": ["ntfy://ntfy/" + os.environ["NTFY_TOPIC"]],
    "notification_title": "Competitor price change: {{watch_title}}",
    "notification_body": "{{watch_title}} changed.\n\n{{diff}}",
    "notification_format": "text",
}))')"

api POST /watch -H "Content-Type: application/json" --data "$payload"
echo
echo "Competitor watch created."
