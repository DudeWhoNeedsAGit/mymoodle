#!/bin/bash
# Setup a cron job on QNAP to run scripts/db/backup-database.sh periodically.
#
# This script must be run ON the QNAP host (not inside a container).
#
# Usage:
#   ./scripts/db/setup-backup-cron.sh
#
# Env overrides:
#   CRON_SCHEDULE="0 2 * * *" ENV_FILE=.env.qnap COMPOSE_FILE=docker-compose.qnap.yml

set -euo pipefail

if [[ ! -d "/share/CACHEDEV1_DATA" ]]; then
  echo "[ERROR] This script is intended to run on QNAP (/share/CACHEDEV1_DATA missing)" >&2
  exit 1
fi

CRON_SCHEDULE="${CRON_SCHEDULE:-0 2,10,18 * * *}"
ENV_FILE="${ENV_FILE:-.env.qnap}"
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.qnap.yml}"

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
backup_script="${project_dir}/scripts/db/backup-database.sh"

if [[ ! -x "$backup_script" ]]; then
  echo "[ERROR] Backup script not executable: $backup_script" >&2
  exit 1
fi
if [[ ! -f "${project_dir}/${ENV_FILE}" ]]; then
  echo "[ERROR] Env file not found: ${project_dir}/${ENV_FILE}" >&2
  exit 1
fi
if [[ ! -f "${project_dir}/${COMPOSE_FILE}" ]]; then
  echo "[ERROR] Compose file not found: ${project_dir}/${COMPOSE_FILE}" >&2
  exit 1
fi

cron_cmd="cd ${project_dir} && ENV_FILE=${ENV_FILE} COMPOSE_FILE=${COMPOSE_FILE} ./scripts/db/backup-database.sh >> ${project_dir}/logs/backup.log 2>&1"
cron_entry="${CRON_SCHEDULE} ${cron_cmd}"

echo "[INFO] Installing cron entry:"
echo "  ${cron_entry}"

tmp="$(mktemp)"
crontab -l 2>/dev/null | grep -v "scripts/db/backup-database.sh" > "$tmp" || true
echo "$cron_entry" >> "$tmp"
crontab "$tmp"
rm -f "$tmp"

echo "[SUCCESS] Cron job installed. Current entries:"
crontab -l | grep "scripts/db/backup-database.sh" || true
