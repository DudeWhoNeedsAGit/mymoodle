#!/usr/bin/env bash
set -euo pipefail

API_URL="${API_URL:-http://localhost:8088/webservice/rest/server.php}"
API_TOKEN="${API_TOKEN:-}"
FORMAT="${FORMAT:-json}"

usage() {
  cat <<'EOF'
Usage:
  API_TOKEN=... scripts/moodle_api_client.sh <wsfunction> [key=value ...]

Examples:
  API_TOKEN=... scripts/moodle_api_client.sh core_webservice_get_site_info
  API_TOKEN=... scripts/moodle_api_client.sh core_course_get_courses
  API_TOKEN=... scripts/moodle_api_client.sh core_course_create_courses \
    courses[0][fullname]="Testkurs" \
    courses[0][shortname]="TEST_001" \
    courses[0][categoryid]=1

Env:
  API_URL    REST endpoint (default: http://localhost:8088/webservice/rest/server.php)
  API_TOKEN  Webservice token (required)
  FORMAT     Response format (default: json)
EOF
}

if [[ $# -lt 1 || "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ -z "${API_TOKEN}" ]]; then
  if [[ -f .env ]]; then
    API_TOKEN="$(grep -E '^(MOODLE_API_TOKEN|API_TOKEN|MOODLE_WS_TOKEN)=' .env | tail -n 1 | cut -d= -f2- | tr -d '\r')"
  fi
fi

if [[ -z "${API_TOKEN}" ]]; then
  echo "[!] API_TOKEN is required (set env or .env: MOODLE_API_TOKEN / API_TOKEN / MOODLE_WS_TOKEN)"
  exit 2
fi

WSFUNCTION="$1"
shift

args=()
for kv in "$@"; do
  if [[ "$kv" != *"="* ]]; then
    echo "[!] Invalid argument (expected key=value): $kv"
    exit 2
  fi
  args+=("--data-urlencode" "$kv")
done

curl -sS -G "${API_URL}" \
  --data-urlencode "wstoken=${API_TOKEN}" \
  --data-urlencode "wsfunction=${WSFUNCTION}" \
  --data-urlencode "moodlewsrestformat=${FORMAT}" \
  "${args[@]}"
