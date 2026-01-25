#!/usr/bin/env bash
set -euo pipefail

DEST=${DEST:-./moodle_src}
CONTAINER=$(docker compose --env-file .env ps -q moodle)

if [ -z "$CONTAINER" ]; then
  echo "Moodle container not running" >&2
  exit 1
fi

rm -rf "$DEST"
mkdir -p "$DEST"

docker cp "$CONTAINER:/opt/bitnami/moodle" "$DEST"

printf "Synced to %s\n" "$DEST/moodle"
