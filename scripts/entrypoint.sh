#!/usr/bin/env bash
set -euo pipefail

MOODLE_DIR="/opt/bitnami/moodle"
CFG_FILE="${MOODLE_DIR}/config.php"
CFG_SRC="/config/config.php"
HTTPS_VHOST="/opt/bitnami/apache/conf/vhosts/moodle-https-vhost.conf"
SSL_CERT="/opt/bitnami/apache/conf/bitnami/certs/tls.crt"

echo "[entrypoint] Moodle entrypoint starting..."

# -------------------------------------------------------------------
# 1) Inject config.php if provided
# -------------------------------------------------------------------
if [[ -f "${CFG_SRC}" ]]; then
  echo "[entrypoint] Using provided config.php from ${CFG_SRC}"

  if [[ ! -f "${CFG_FILE}" ]] || ! cmp -s "${CFG_SRC}" "${CFG_FILE}"; then
    echo "[entrypoint] Installing config.php"
    cp "${CFG_SRC}" "${CFG_FILE}"
    chown daemon:daemon "${CFG_FILE}"
    chmod 0644 "${CFG_FILE}"
  else
    echo "[entrypoint] config.php already up-to-date"
  fi
else
  echo "[entrypoint] No external config.php provided, leaving existing one untouched"
fi

# -------------------------------------------------------------------
# 1b) Disable HTTPS vhost if no certs are present
# -------------------------------------------------------------------
if [[ ! -s "${SSL_CERT}" && -f "${HTTPS_VHOST}" ]]; then
  echo "[entrypoint] Disabling HTTPS vhost (missing certs)"
  mv "${HTTPS_VHOST}" "${HTTPS_VHOST}.disabled"
fi

# -------------------------------------------------------------------
# 2) Ensure moodledata permissions (Bitnami-safe)
# -------------------------------------------------------------------
echo "[entrypoint] Ensuring moodledata permissions"
chown -R daemon:daemon /bitnami/moodledata || true
chmod -R 2775 /bitnami/moodledata || true

# -------------------------------------------------------------------
# 3) Hand over to Bitnami original entrypoint
# -------------------------------------------------------------------
echo "[entrypoint] Handing off to Bitnami run script"
exec /opt/bitnami/scripts/moodle/run.sh
