#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
DB_SVC=db
DRY_RUN=1
PATTERNS=()

usage() {
  cat <<'EOF'
Usage:
  scripts/delete_courses_by_pattern.sh --pattern "LPIC" --pattern "OES" [--apply]

Notes:
- Matches on fullname or shortname (LIKE %pattern%).
- Uses REST API (core_course_delete_courses) via scripts/moodle_api_client.sh.
- Default is dry-run; use --apply to delete.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --pattern) PATTERNS+=("${2:-}"); shift 2;;
    --apply) DRY_RUN=0; shift 1;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ "${#PATTERNS[@]}" -eq 0 ]]; then
  echo "[!] Provide at least one --pattern"
  usage
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${DB_SVC}"; then
  echo "[!] Service '${DB_SVC}' not running. Start with: make up"
  exit 1
fi

where_parts=()
for p in "${PATTERNS[@]}"; do
  where_parts+=("fullname like '%${p}%' or shortname like '%${p}%'")
done
where_sql="$(printf '%s OR ' "${where_parts[@]}")"
where_sql="${where_sql% OR }"

ids="$("${COMPOSE[@]}" exec -T "${DB_SVC}" bash -lc \
  "mariadb -uroot -p\"\\$MARIADB_ROOT_PASSWORD\" -D \"\\$MARIADB_DATABASE\" -N -e \"select id from mdl_course where id <> 1 and (${where_sql})\"")"

if [[ -z "${ids}" ]]; then
  echo "[*] No matching courses"
  exit 0
fi

echo "[*] Matching course IDs:"
echo "${ids}"

if [[ "${DRY_RUN}" == "1" ]]; then
  echo "[*] Dry-run only. Re-run with --apply to delete."
  exit 0
fi

for id in ${ids}; do
  scripts/moodle_api_client.sh core_course_delete_courses "courseids[0]=${id}" >/dev/null || true
  echo "[+] Deleted course id ${id}"
done
