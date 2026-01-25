#!/usr/bin/env bash
set -euo pipefail

ENV_FILE="${ENV_FILE:-.env}"
PORT="$(grep -E '^MOODLE_HTTP_PORT=' "$ENV_FILE" | cut -d= -f2 | tr -d '\r')"
URL="http://localhost:${PORT:-8088}/login/index.php"

echo "Waiting for Moodle at: $URL"
for i in {1..60}; do
  if curl -fsS "$URL" >/dev/null; then
    echo "Moodle is up."
    exit 0
  fi
  sleep 2
done

echo "Timeout waiting for Moodle."
exit 1

