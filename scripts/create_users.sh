#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
SVC=moodle
PHP_BIN="/opt/bitnami/php/bin/php"
UPLOAD_CLI="/opt/bitnami/moodle/admin/tool/uploaduser/cli/uploaduser.php"

CSV="${1:-./users.csv}"

usage() {
  cat <<'EOF'
Usage:
  scripts/create_users.sh [path/to/users.csv]

CSV columns (minimum):
  username,password,firstname,lastname,email
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ ! -f "${CSV}" ]]; then
  echo "[!] CSV not found: ${CSV}"
  usage
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${SVC}"; then
  echo "[!] Service '${SVC}' not running. Start with: make up"
  exit 1
fi

TMP_PATH="/tmp/users.csv"

echo "[*] Copying CSV to container..."
docker compose --env-file .env cp "${CSV}" "${SVC}:${TMP_PATH}"

echo "[*] Creating users via uploaduser CLI..."
"${COMPOSE[@]}" exec -u daemon "${SVC}" bash -lc \
  "${PHP_BIN} ${UPLOAD_CLI} --file=${TMP_PATH} --uupasswordnew=0 --uuforcepasswordchange=0"

echo "[+] Done."
