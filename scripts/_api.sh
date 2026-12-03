# Shared helpers for the changedetection.io REST API. Sourced by the other scripts.
# The API key is read from the app's own datastore inside the container, so it is never
# written to disk on the host or committed to the repo.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
API="http://127.0.0.1:5000/api/v1"

# Load .env (NTFY_TOPIC, NTFY_BASE_URL) if present
if [[ -f "$ROOT/.env" ]]; then set -a; . "$ROOT/.env"; set +a; fi

api_key() {
  docker exec changedetection python3 -c \
    'import json; print(json.load(open("/datastore/changedetection.json"))["settings"]["application"]["api_access_token"])'
}

api() {  # api METHOD PATH [curl args...]
  local method="$1" path="$2"; shift 2
  curl -fsS -X "$method" -H "x-api-key: $(api_key)" "$API$path" "$@"
}
