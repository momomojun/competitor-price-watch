#!/usr/bin/env bash
# Queue an immediate re-check of every watch (instead of waiting for the schedule).
#   ./scripts/recheck.sh
set -euo pipefail
. "$(dirname "$0")/_api.sh"

api GET /watch | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin)))' \
  | while read -r uuid; do
      api GET "/watch/$uuid?recheck=1" >/dev/null && echo "Re-check queued: $uuid"
    done
