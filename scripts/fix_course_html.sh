#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
DB_SVC=db

COURSE_ID=""

usage() {
  cat <<'EOF'
Usage:
  scripts/fix_course_html.sh --id <course_id>

Decodes HTML entities in:
- mdl_course_sections.summary
- mdl_label.intro
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --id) COURSE_ID="${2:-}"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ -z "${COURSE_ID}" ]]; then
  echo "[!] --id is required"
  usage
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${DB_SVC}"; then
  echo "[!] Service '${DB_SVC}' not running. Start with: make up"
  exit 1
fi

"${COMPOSE[@]}" exec -T "${DB_SVC}" bash -lc \
  "mariadb -uroot -p\"\\$MARIADB_ROOT_PASSWORD\" -D \"\\$MARIADB_DATABASE\" <<\"SQL\"
update mdl_course_sections
set summary = replace(replace(replace(summary, \"&lt;\", \"<\"), \"&gt;\", \">\"), \"&amp;\", \"&\")
where course=${COURSE_ID};
update mdl_label
set intro = replace(replace(replace(intro, \"&lt;\", \"<\"), \"&gt;\", \">\"), \"&amp;\", \"&\")
where course=${COURSE_ID};
SQL"

echo "[+] Decoded HTML entities for course ${COURSE_ID}"
