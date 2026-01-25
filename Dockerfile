FROM bitnamilegacy/moodle:5.0.2-debian-12-r2

USER root

# ---- fix permissions + disable bitnami auto-ssl crap
RUN rm -rf /opt/bitnami/apache/conf/bitnami/certs || true \
 && mkdir -p /opt/bitnami/apache/conf/bitnami \
 && chmod -R 755 /opt/bitnami/apache

# ---- copy deterministic config (source for entrypoint injection)
COPY config/config.php /config/config.php

# ---- entrypoint wrapper
COPY scripts/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# ---- permissions (CRITICAL)
RUN mkdir -p /bitnami/moodledata \
 && chown -R daemon:daemon /bitnami/moodledata \
 && find /bitnami/moodledata -type d -exec chmod 2775 {} \; \
 && find /bitnami/moodledata -type f -exec chmod 0664 {} \;

USER daemon

ENTRYPOINT ["/entrypoint.sh"]
CMD ["/opt/bitnami/scripts/apache/run.sh"]
