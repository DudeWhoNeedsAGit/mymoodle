#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
SVC=moodle
PHP_BIN="/opt/bitnami/php/bin/php"
MOODLE_DIR="/opt/bitnami/moodle"

MBZ=""
CATEGORY_ID=""
COURSE_ID=""
SHOWDEBUG="1"

usage() {
  cat <<'EOF'
Usage:
  scripts/restore_backup.sh --mbz <file.mbz> --category-id <id> [--showdebug 1|0]
  scripts/restore_backup.sh --mbz <file.mbz> --course-id <id>   [--showdebug 1|0]

Notes:
- Expects host file at: ./data/mbz/<MBZ>
- Expects container mount: ./data/mbz -> /imports (read-only)
- Restores via Moodle core CLI: admin/cli/restore_backup.php
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mbz) MBZ="${2:-}"; shift 2;;
    --category-id) CATEGORY_ID="${2:-}"; shift 2;;
    --course-id) COURSE_ID="${2:-}"; shift 2;;
    --showdebug) SHOWDEBUG="${2:-1}"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ -z "$MBZ" ]]; then
  echo "[!] --mbz is required"
  usage
  exit 2
fi

if [[ -n "$CATEGORY_ID" && -n "$COURSE_ID" ]]; then
  echo "[!] Provide only one of --category-id or --course-id"
  exit 2
fi
if [[ -z "$CATEGORY_ID" && -z "$COURSE_ID" ]]; then
  echo "[!] Provide one of --category-id or --course-id"
  exit 2
fi

HOST_MBZ="./data/mbz/${MBZ}"
if [[ ! -f "$HOST_MBZ" ]]; then
  echo "[!] Missing host MBZ: ${HOST_MBZ}"
  exit 2
fi

echo "[*] Using compose: ${COMPOSE[*]}"
echo "[*] Service: ${SVC}"
echo "[*] MBZ: ${MBZ}"
if [[ -n "$CATEGORY_ID" ]]; then echo "[*] Target: new course in category ${CATEGORY_ID}"; fi
if [[ -n "$COURSE_ID" ]]; then echo "[*] Target: existing course ${COURSE_ID}"; fi
echo "[*] SHOWDEBUG: ${SHOWDEBUG}"

# Ensure service is running
if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${SVC}"; then
  echo "[!] Service '${SVC}' not running. Start with: make up"
  exit 1
fi

# Ensure MBZ is visible inside container
"${COMPOSE[@]}" exec "${SVC}" bash -lc "test -f /imports/${MBZ} && ls -lah /imports/${MBZ}"

# Build restore command
debugflag=()
if [[ "$SHOWDEBUG" == "1" ]]; then
  debugflag=(--showdebugging)
fi

restoreargs=(--file="/imports/${MBZ}")
if [[ -n "$CATEGORY_ID" ]]; then
  restoreargs+=(--categoryid="${CATEGORY_ID}")
else
  restoreargs+=(--courseid="${COURSE_ID}")
fi

echo "[*] Running Moodle restore CLI..."
set -x
"${COMPOSE[@]}" exec -u daemon "${SVC}" bash -lc \
  "cd ${MOODLE_DIR} && ${PHP_BIN} admin/cli/restore_backup.php ${debugflag[*]} ${restoreargs[*]}"
set +x

echo "[*] Purging caches + running cron (best-effort)..."
"${COMPOSE[@]}" exec -u daemon "${SVC}" bash -lc "cd ${MOODLE_DIR} && ${PHP_BIN} admin/cli/purge_caches.php" || true
"${COMPOSE[@]}" exec -u daemon "${SVC}" bash -lc "cd ${MOODLE_DIR} && ${PHP_BIN} admin/cli/cron.php >/dev/null" || true

echo "[+] Done."
