#!/bin/bash
# Restore MariaDB backup created by scripts/db/backup-database.sh.
#
# This is destructive: it overwrites the target database contents.
#
# Usage:
#   FORCE=1 ./scripts/db/restore-database.sh /path/to/backup.sql[.gz]
#   ./scripts/db/restore-database.sh --force /path/to/backup.sql[.gz]
#
# Env overrides:
#   ENV_FILE=.env.qnap COMPOSE_FILE=docker-compose.qnap.yml

set -euo pipefail

FORCE="${FORCE:-0}"
if [[ "${1:-}" == "--force" ]]; then
  FORCE=1
  shift
fi

backup_file="${1:-}"
if [[ -z "$backup_file" ]]; then
  echo "[ERROR] Usage: FORCE=1 $0 <backup.sql[.gz]>" >&2
  exit 2
fi
if [[ ! -f "$backup_file" ]]; then
  echo "[ERROR] Backup file not found: $backup_file" >&2
  exit 2
fi
if [[ "$FORCE" != "1" ]]; then
  echo "[ERROR] Refusing to restore without FORCE=1 or --force (this overwrites the DB)" >&2
  exit 2
fi

ENV_FILE="${ENV_FILE:-.env}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.yml}"

docker_bin="${QNAP_DOCKER_BIN:-}"
if [[ -z "$docker_bin" ]]; then
  docker_bin="$(command -v docker || true)"
fi
if [[ -z "$docker_bin" ]]; then
  echo "[ERROR] docker not found; set QNAP_DOCKER_BIN or install docker" >&2
  exit 1
fi

compose() {
  "$docker_bin" compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" "$@"
}

set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

db_name="${DB_NAME:-${MARIADB_DATABASE:-moodle}}"
root_pw="${DB_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}"
if [[ -z "$root_pw" ]]; then
  echo "[ERROR] DB_ROOT_PASSWORD is missing in $ENV_FILE" >&2
  exit 1
fi

echo "[WARNING] Restoring into database '$db_name' using compose file '$COMPOSE_FILE' and env '$ENV_FILE'"

if [[ "$backup_file" == *.gz ]]; then
  gunzip -c "$backup_file" | compose exec -T db sh -lc "mariadb -uroot -p\"$root_pw\" \"$db_name\""
else
  cat "$backup_file" | compose exec -T db sh -lc "mariadb -uroot -p\"$root_pw\" \"$db_name\""
fi

echo "[SUCCESS] Database restore complete"
