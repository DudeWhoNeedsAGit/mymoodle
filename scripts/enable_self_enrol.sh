#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Allow running on QNAP where docker is off-PATH (Container Station).
DOCKER_BIN="${DOCKER_BIN:-${QNAP_DOCKER_BIN:-}}"
if [[ -z "${DOCKER_BIN}" ]]; then
  if command -v docker >/dev/null 2>&1; then
    DOCKER_BIN="docker"
  elif [[ -x "/share/CACHEDEV1_DATA/.qpkg/container-station/bin/docker" ]]; then
    DOCKER_BIN="/share/CACHEDEV1_DATA/.qpkg/container-station/bin/docker"
  else
    echo "[!] docker not found. Set DOCKER_BIN or QNAP_DOCKER_BIN." >&2
    exit 1
  fi
fi

ENV_FILE="${ENV_FILE:-}"
COMPOSE_FILE="${COMPOSE_FILE:-}"
DB_SVC="${DB_SVC:-db}"

if [[ -z "${ENV_FILE}" ]]; then
  if [[ -f "${ROOT_DIR}/.env.qnap" ]]; then
    ENV_FILE="${ROOT_DIR}/.env.qnap"
  else
    ENV_FILE="${ROOT_DIR}/.env"
  fi
fi

if [[ -z "${COMPOSE_FILE}" ]]; then
  if [[ -f "${ROOT_DIR}/docker-compose.qnap.yml" ]]; then
    COMPOSE_FILE="${ROOT_DIR}/docker-compose.qnap.yml"
  else
    COMPOSE_FILE="${ROOT_DIR}/docker-compose.yml"
  fi
fi

COMPOSE=("${DOCKER_BIN}" compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}")

COURSE_IDS=()
SINCE=""
ALL="0"

usage() {
  cat <<'EOF'
Usage:
  scripts/enable_self_enrol.sh --course-id 3 [--course-id 4 ...]
  scripts/enable_self_enrol.sh --since <unix_timestamp>
  scripts/enable_self_enrol.sh --all

Notes:
- Enables self-enrolment for matching courses if missing.
- Skips course id 1 (site home).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --course-id) COURSE_IDS+=("${2:-}"); shift 2;;
    --since) SINCE="${2:-}"; shift 2;;
    --all) ALL="1"; shift 1;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 2;;
  esac
done

if [[ "${#COURSE_IDS[@]}" -eq 0 && -z "${SINCE}" && "${ALL}" != "1" ]]; then
  echo "[!] Provide --course-id, --since, or --all"
  usage
  exit 2
fi

if ! "${COMPOSE[@]}" ps --status running --services 2>/dev/null | grep -qx "${DB_SVC}"; then
  echo "[!] Service '${DB_SVC}' not running."
  echo "    Start with: ${DOCKER_BIN} compose --env-file '${ENV_FILE}' -f '${COMPOSE_FILE}' up -d" >&2
  exit 1
fi

where_clauses=("c.id <> 1")
if [[ "${ALL}" == "1" ]]; then
  : # no extra clause
fi
if [[ -n "${SINCE}" ]]; then
  where_clauses+=("c.timecreated >= ${SINCE}")
fi
if [[ "${#COURSE_IDS[@]}" -gt 0 ]]; then
  ids_csv="$(IFS=,; echo "${COURSE_IDS[*]}")"
  where_clauses+=("c.id IN (${ids_csv})")
fi

where_sql="$(printf '%s AND ' "${where_clauses[@]}")"
where_sql="${where_sql% AND }"

SQL="$(cat <<EOF
SET @now := UNIX_TIMESTAMP();
INSERT INTO mdl_enrol (
  enrol,status,courseid,sortorder,name,enrolperiod,enrolstartdate,enrolenddate,
  expirynotify,expirythreshold,notifyall,password,cost,currency,roleid,
  customint1,customint2,customint3,customint4,customint5,customint6,customint7,customint8,
  customchar1,customchar2,customchar3,customdec1,customdec2,
  customtext1,customtext2,customtext3,customtext4,timecreated,timemodified
)
SELECT
  'self',0,c.id,
  (SELECT IFNULL(MAX(e2.sortorder),0)+1 FROM mdl_enrol e2 WHERE e2.courseid=c.id),
  NULL,0,0,0,0,86400,0,NULL,NULL,NULL,5,
  0,0,0,1,0,1,NULL,NULL,
  NULL,NULL,NULL,NULL,NULL,
  NULL,NULL,NULL,NULL,@now,@now
FROM mdl_course c
WHERE ${where_sql}
  AND NOT EXISTS (
    SELECT 1 FROM mdl_enrol e WHERE e.courseid=c.id AND e.enrol='self'
  );
UPDATE mdl_enrol e
JOIN mdl_course c ON c.id=e.courseid
SET e.status=0, e.timemodified=@now
WHERE ${where_sql} AND e.enrol='self';
EOF
)"

echo "[*] Enabling self-enrol for matching courses..."
"${COMPOSE[@]}" exec -T "${DB_SVC}" bash -lc \
  "mariadb -uroot -p\"\$MARIADB_ROOT_PASSWORD\" -D \"\$MARIADB_DATABASE\" -e \"$SQL\""

echo "[+] Done."
