#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
SVC=moodle
MBZ_DIR="${MBZ_DIR:-./data/mbz}"
CATEGORY_ID="${CATEGORY_ID:-1}"
SHOWDEBUG="${SHOWDEBUG:-1}"
ENABLE_SELF="${ENABLE_SELF:-1}"
ERROR_LOG="${ERROR_LOG:-./restore_errors.log}"
DONE_LOG="${DONE_LOG:-./restore_done.log}"

usage() {
  cat <<'EOF'
Usage:
  scripts/restore_all_mbz.sh [--dir PATH] [--category-id ID] [--showdebug 1|0] [--enable-self 1|0] [--error-log PATH] [--done-log PATH]

Defaults:
  --dir ./data/mbz
  --category-id 1
  --showdebug 1
  --enable-self 1
  --error-log ./restore_errors.log
  --done-log ./restore_done.log
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) MBZ_DIR="${2:-}"; shift 2;;
    --category-id) CATEGORY_ID="${2:-}"; shift 2;;
    --showdebug) SHOWDEBUG="${2:-1}"; shift 2;;
    --enable-self) ENABLE_SELF="${2:-1}"; shift 2;;
    --error-log) ERROR_LOG="${2:-}"; shift 2;;
    --done-log) DONE_LOG="${2:-}"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ ! -d "${MBZ_DIR}" ]]; then
  echo "[!] Missing MBZ dir: ${MBZ_DIR}"
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${SVC}"; then
  echo "[!] Service '${SVC}' not running. Start with: make up"
  exit 1
fi

mapfile -t files < <(find "${MBZ_DIR}" -type f -name "*.mbz" | sort)
if [[ "${#files[@]}" -eq 0 ]]; then
  echo "[!] No .mbz files found in ${MBZ_DIR}"
  exit 2
fi

echo "[*] Restoring ${#files[@]} MBZ files into category ${CATEGORY_ID}"
echo "[*] Writing errors to ${ERROR_LOG}"
echo "[*] Tracking completed restores in ${DONE_LOG}"
mkdir -p "$(dirname "${ERROR_LOG}")"
touch "${DONE_LOG}"
: > "${ERROR_LOG}"

for f in "${files[@]}"; do
  mbz="$(basename "$f")"
  if [[ -f "${DONE_LOG}" ]] && grep -Fxq "${mbz}" "${DONE_LOG}"; then
    echo "[*] Skipping already restored: ${mbz}"
    continue
  fi
  echo "[*] Restoring: ${mbz}"
  if ! ./scripts/restore_backup.sh --mbz "${mbz}" --category-id "${CATEGORY_ID}" --showdebug "${SHOWDEBUG}" 2>>"${ERROR_LOG}"; then
    echo "[!] Restore failed: ${mbz}" | tee -a "${ERROR_LOG}"
    continue
  fi
  echo "${mbz}" >> "${DONE_LOG}"
done

if [[ "${ENABLE_SELF}" == "1" ]]; then
  echo "[*] Enabling self-enrol for all courses..."
  ./scripts/enable_self_enrol.sh --all
fi

echo "[+] Done."
