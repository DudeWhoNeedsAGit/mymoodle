#!/bin/bash
# Backup MariaDB used by this Moodle stack.
#
# Works locally (docker in PATH) and on QNAP (set QNAP_DOCKER_BIN to Container Station docker).
#
# Usage:
#   ./scripts/db/backup-database.sh [--dry-run]
#
# Env overrides:
#   ENV_FILE=.env.qnap COMPOSE_FILE=docker-compose.qnap.yml BACKUP_DIR=./backups

set -euo pipefail

DRY_RUN=0
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=1
fi

ENV_FILE="${ENV_FILE:-.env}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.yml}"
BACKUP_DIR="${BACKUP_DIR:-./backups}"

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

mkdir -p "$BACKUP_DIR"

timestamp="$(date +%Y%m%d_%H%M%S)"
backup_file="${BACKUP_DIR}/mariadb_${timestamp}.sql.gz"

if [[ "$DRY_RUN" == "1" ]]; then
  echo "[DRY RUN] Would run: $docker_bin compose --env-file $ENV_FILE -f $COMPOSE_FILE exec -T db mariadb-dump ..."
  echo "[DRY RUN] Would write: $backup_file"
  exit 0
fi

echo "[INFO] Backing up database to $backup_file"

# Export relevant vars from ENV_FILE for the dump command.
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

# mariadb:11 provides mariadb-dump; keep a fallback for older images.
compose exec -T db sh -lc "command -v mariadb-dump >/dev/null 2>&1 || command -v mysqldump >/dev/null 2>&1" >/dev/null

compose exec -T db sh -lc "mariadb-dump -uroot -p\"$root_pw\" \"$db_name\" 2>/dev/null || mysqldump -uroot -p\"$root_pw\" \"$db_name\"" \
  | gzip -c > "$backup_file"

echo "[SUCCESS] Database backup complete: $backup_file"
