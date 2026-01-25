#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-./data/mbz}"
CURRENT_VERSION="${CURRENT_VERSION:-}"

usage() {
  cat <<'EOF'
Usage:
  scripts/check_mbz_versions.sh [path]

If path is a directory, scans for *.mbz files recursively.
If path is a file, inspects only that file.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if [[ ! -e "${ROOT}" ]]; then
  echo "[!] Path not found: ${ROOT}"
  exit 2
fi

files=()
if [[ -d "${ROOT}" ]]; then
  while IFS= read -r -d '' f; do
    files+=("$f")
  done < <(find "${ROOT}" -type f -name "*.mbz" -print0)
else
  files+=("${ROOT}")
fi

if [[ "${#files[@]}" -eq 0 ]]; then
  echo "[!] No .mbz files found"
  exit 2
fi

if [[ -z "${CURRENT_VERSION}" ]]; then
  if docker compose --env-file .env ps --status running --services 2>/dev/null | grep -qx moodle; then
    CURRENT_VERSION="$(docker compose --env-file .env exec -T moodle bash -lc 'sed -n "s/^\$version[[:space:]]*=[[:space:]]*\\([0-9.]*\\).*/\\1/p" /opt/bitnami/moodle/version.php | head -n 1 | tr -d "."' || true)"
  fi
fi

echo "file,moodle_version,backup_version,release,current_version,compatibility_guess"
missing_count=0
unknown_count=0
unlikely_count=0
likely_count=0
for f in "${files[@]}"; do
  xml="$(tar -xOf "$f" moodle_backup.xml 2>/dev/null || true)"
  if [[ -z "${xml}" ]] && command -v unzip >/dev/null 2>&1; then
    xml="$(unzip -p "$f" moodle_backup.xml 2>/dev/null || true)"
  fi
  if [[ -z "${xml}" ]]; then
    echo "${f},ERROR,ERROR,ERROR,${CURRENT_VERSION:-NA},missing"
    missing_count=$((missing_count + 1))
    continue
  fi
  moodle_version="$(printf '%s' "$xml" | tr '\n' ' ' | sed -n 's/.*<moodle_version>\([^<]*\)<\/moodle_version>.*/\1/p')"
  backup_version="$(printf '%s' "$xml" | tr '\n' ' ' | sed -n 's/.*<backup_version>\([^<]*\)<\/backup_version>.*/\1/p')"
  release="$(printf '%s' "$xml" | tr '\n' ' ' | sed -n 's/.*<original_release>\([^<]*\)<\/original_release>.*/\1/p')"
  compatibility="unknown"
  moodle_version_norm="$(printf '%s' "${moodle_version:-}" | tr -cd '0-9')"
  current_version_norm="$(printf '%s' "${CURRENT_VERSION:-}" | tr -cd '0-9')"
  if [[ -n "${moodle_version_norm}" && -n "${current_version_norm}" ]]; then
    if (( 10#${current_version_norm} >= 10#${moodle_version_norm} )); then
      compatibility="likely"
    else
      compatibility="unlikely"
    fi
  fi
  case "${compatibility}" in
    likely) likely_count=$((likely_count + 1)) ;;
    unlikely) unlikely_count=$((unlikely_count + 1)) ;;
    *) unknown_count=$((unknown_count + 1)) ;;
  esac
  echo "${f},${moodle_version:-NA},${backup_version:-NA},${release:-NA},${CURRENT_VERSION:-NA},${compatibility}"
done

echo "summary,missing=${missing_count},unknown=${unknown_count},unlikely=${unlikely_count},likely=${likely_count}"
