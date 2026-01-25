#!/usr/bin/env bash
set -euo pipefail

# Backwards-compatible wrapper. Prefer: scripts/restore_backup.sh
# Supported env vars:
#   MBZ=... CATEGORY_ID=... COURSE_ID=... SHOWDEBUG=1|0

MBZ="${MBZ:-}"
CATEGORY_ID="${CATEGORY_ID:-}"
COURSE_ID="${COURSE_ID:-}"
SHOWDEBUG="${SHOWDEBUG:-1}"

args=()
if [[ -n "$MBZ" ]]; then
  args+=(--mbz "$MBZ")
fi
if [[ -n "$CATEGORY_ID" ]]; then
  args+=(--category-id "$CATEGORY_ID")
fi
if [[ -n "$COURSE_ID" ]]; then
  args+=(--course-id "$COURSE_ID")
fi
args+=(--showdebug "$SHOWDEBUG")

exec "$(dirname "$0")/restore_backup.sh" "${args[@]}"
