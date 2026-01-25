#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
DB_SVC=db

COURSE_ID=""
FULLNAME=""
SHORTNAME=""
SUMMARY=""

usage() {
  cat <<'EOF'
Usage:
  scripts/rename_course.sh --id <course_id> --fullname "Name" --shortname "SHORT" [--summary "HTML"]

Notes:
- Summary is HTML; provide plain text if you want no markup.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --id) COURSE_ID="${2:-}"; shift 2;;
    --fullname) FULLNAME="${2:-}"; shift 2;;
    --shortname) SHORTNAME="${2:-}"; shift 2;;
    --summary) SUMMARY="${2:-}"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ -z "${COURSE_ID}" || -z "${FULLNAME}" || -z "${SHORTNAME}" ]]; then
  echo "[!] --id, --fullname, and --shortname are required"
  usage
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${DB_SVC}"; then
  echo "[!] Service '${DB_SVC}' not running. Start with: make up"
  exit 1
fi

summary_sql=""
if [[ -n "${SUMMARY}" ]]; then
  summary_sql=", summary=\"${SUMMARY}\", summaryformat=1"
fi

"${COMPOSE[@]}" exec -T "${DB_SVC}" bash -lc \
  "mariadb -uroot -p\"\\$MARIADB_ROOT_PASSWORD\" -D \"\\$MARIADB_DATABASE\" \
   -e \"update mdl_course set fullname=\\\"${FULLNAME}\\\", shortname=\\\"${SHORTNAME}\\\"${summary_sql}, timemodified=UNIX_TIMESTAMP() where id=${COURSE_ID};\""

echo "[+] Updated course ${COURSE_ID}"
