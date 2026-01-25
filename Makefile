SHELL := /bin/bash
.ONESHELL:
.SHELLFLAGS := -euo pipefail -c

.RECIPEPREFIX := >

COMPOSE := docker compose --env-file .env
MOODLE_SVC := moodle
DB_SVC := db

DEPLOY_SCRIPT ?= scripts/deploy/deploy-to-qnap.sh
CONNECTIVITY_SCRIPT ?= scripts/test/test-qnap-connectivity.sh

MBZ ?=
CATEGORY_ID ?= 1
COURSE_ID ?=
SHOWDEBUG ?= 1
LINES ?= 200
TIMEOUT ?= 60
BACKUP_DIR ?= ./backups/$$(date +%Y%m%d_%H%M%S)
# Import-time automation knobs. Leave empty to use per-course defaults from manifest.json.
SET_COMPLETION ?=
CLEAN_DUPLICATE_ANSWERS ?=
QUIZ_GRADEPASS ?=
ASSIGN_GRADEMAX ?=
ASSIGN_GRADEPASS ?=
BADGES ?=

.PHONY: help up down restart ps logs shell dbshell exec sql health url reset clean purge cron restore restore-new restore-into restore-path backup restore-backup content-import sync-moodle-src re-import unit db-audit
UNIT_PATH ?= local/contentimport/tests
PHPUNIT_ARGS ?=

help:
> echo "Targets:"
> echo "  up               Start stack (detached) + wait for login"
> echo "  down             Stop stack"
> echo "  restart          Restart moodle service"
> echo "  ps               Show container status"
> echo "  logs             Tail moodle logs (LINES=$(LINES))"
> echo "  shell            Shell into moodle container"
> echo "  dbshell          Shell into db container"
> echo "  exec             Run command: make exec CMD='...'"
> echo "  sql              Run SQL: make sql SQL='select 1;'"
> echo "  health           Wait for Moodle login"
> echo "  url              Print Moodle URL"
> echo "  reset            Down + remove volumes (DESTRUCTIVE)"
> echo "  clean            Remove restore temp files"
> echo ""
> echo "Restore:"
> echo "  restore-new      Restore MBZ into category"
> echo "    make restore-new MBZ=foo.mbz CATEGORY_ID=1"
> echo "  restore-into     Restore MBZ into existing course"
> echo "    make restore-into MBZ=foo.mbz COURSE_ID=4"
> echo "  restore-path     Restore MBZ from file or dir (copies into data/mbz)"
> echo "    make restore-path PATH=/path/to/file.mbz CATEGORY_ID=1"
> echo "    make restore-path PATH=/path/to/dir COURSE_ID=4"
> echo ""
> echo "Backups:"
> echo "  backup           Backup DB + moodle volumes into $(BACKUP_DIR)"
> echo "  restore-backup   Restore from BACKUP_DIR=./backups/<timestamp>"
> echo ""
> echo "Content:"
> echo "  content-import   Import course content (MANIFEST=/content/courses/<slug>/manifest.json)"
> echo "  re-import        Re-import a specific course (COURSE=<slug>)"
> echo "  sync-moodle-src  Copy /opt/bitnami/moodle to ./moodle_src"
> echo "  deploy           Run QNAP connectivity tests and deploy script"
> echo ""
> echo "Tests:"
> echo "  unit             Run PHPUnit (UNIT_PATH=$(UNIT_PATH))"
> echo "  db-audit         Audit DB against manifest import policies (completion/gradepass)"

up:
> $(COMPOSE) up -d
> $(MAKE) health

down:
> $(COMPOSE) down

restart:
> $(COMPOSE) restart $(MOODLE_SVC)

ps:
> $(COMPOSE) ps

logs:
> $(COMPOSE) logs -f --tail=$(LINES) $(MOODLE_SVC)

shell:
> $(COMPOSE) exec $(MOODLE_SVC) bash

dbshell:
> $(COMPOSE) exec $(DB_SVC) bash

CMD ?=
exec:
> test -n "$(CMD)" || { echo "CMD required"; exit 2; }
> $(COMPOSE) exec $(MOODLE_SVC) bash -lc "$(CMD)"

SQL ?=
sql:
> test -n "$(SQL)" || { echo "SQL required"; exit 2; }
> $(COMPOSE) exec $(DB_SVC) bash -lc 'mariadb -uroot -p"$$MARIADB_ROOT_PASSWORD" -D "$$MARIADB_DATABASE" -e "$(SQL)"'

health:
> port="$$(grep '^MOODLE_HTTP_PORT=' .env | cut -d= -f2)"
> test -n "$$port" || { echo "MOODLE_HTTP_PORT missing in .env"; exit 2; }
> url="http://localhost:$${port}/login/index.php"
> echo "Waiting for $$url"
> for i in $$(seq 1 $(TIMEOUT)); do \
>   code="$$(curl -s -o /dev/null -w "%{http_code}" "$$url" || true)"; \
>   if [ "$$code" != "000" ]; then exit 0; fi; \
>   sleep 1; \
> done; \
> echo "Timeout"; exit 1

content-import:
> ALL=1 OVERWRITE=1 SET_COMPLETION=$(SET_COMPLETION) CLEAN_DUPLICATE_ANSWERS=$(CLEAN_DUPLICATE_ANSWERS) QUIZ_GRADEPASS=$(QUIZ_GRADEPASS) ASSIGN_GRADEMAX=$(ASSIGN_GRADEMAX) ASSIGN_GRADEPASS=$(ASSIGN_GRADEPASS) ./scripts/import_content.sh

REIMPORT_COURSE ?= $(COURSE)

re-import:
> test -n "$(REIMPORT_COURSE)" || { echo "COURSE required"; exit 2; }
> badges="$${BADGES:-0}"
> if [[ -z "$${BADGES+x}" && "$(REIMPORT_COURSE)" == "mathe6" ]]; then badges=1; fi
> MANIFEST=/content/courses/$(REIMPORT_COURSE)/manifest.json OVERWRITE=1 BADGES=$$badges SET_COMPLETION=$(SET_COMPLETION) CLEAN_DUPLICATE_ANSWERS=$(CLEAN_DUPLICATE_ANSWERS) QUIZ_GRADEPASS=$(QUIZ_GRADEPASS) ASSIGN_GRADEMAX=$(ASSIGN_GRADEMAX) ASSIGN_GRADEPASS=$(ASSIGN_GRADEPASS) ./scripts/import_content.sh

sync-moodle-src:
> ./scripts/sync_moodle_src.sh

deploy:
> if [[ -x "$(CONNECTIVITY_SCRIPT)" ]]; then \
>   echo "Running connectivity checks: $(CONNECTIVITY_SCRIPT)"; \
>   ./$(CONNECTIVITY_SCRIPT); \
> fi
> echo "Running deployment script: $(DEPLOY_SCRIPT)"
> ./$(DEPLOY_SCRIPT)

unit:
> $(COMPOSE) exec -u root $(MOODLE_SVC) bash -lc 'if [ -f /config/config.php ]; then cp /config/config.php /opt/bitnami/moodle/config.php && chown daemon:daemon /opt/bitnami/moodle/config.php && chmod 0644 /opt/bitnami/moodle/config.php; fi'
> $(COMPOSE) exec -u daemon $(MOODLE_SVC) bash -lc 'export PATH=/opt/bitnami/php/bin:$$PATH COMPOSER_HOME=/tmp/composer COMPOSER_CACHE_DIR=/tmp/composer-cache COMPOSER_ALLOW_SUPERUSER=1 && mkdir -p $$COMPOSER_HOME $$COMPOSER_CACHE_DIR && cd /opt/bitnami/moodle && php admin/tool/phpunit/cli/init.php'
> $(COMPOSE) exec -u daemon $(MOODLE_SVC) bash -lc 'export PATH=/opt/bitnami/php/bin:$$PATH COMPOSER_HOME=/tmp/composer COMPOSER_CACHE_DIR=/tmp/composer-cache COMPOSER_ALLOW_SUPERUSER=1 && mkdir -p $$COMPOSER_HOME $$COMPOSER_CACHE_DIR && cd /opt/bitnami/moodle && php vendor/bin/phpunit $(UNIT_PATH) $(PHPUNIT_ARGS)'

db-audit:
> ./scripts/db_audit.sh

url:
> echo "http://localhost:$$(grep '^MOODLE_HTTP_PORT=' .env | cut -d= -f2)/"

reset:
> $(COMPOSE) down -v

clean:
> $(COMPOSE) exec -u root $(MOODLE_SVC) bash -lc 'rm -rf /bitnami/moodledata/temp/* || true'

purge:
> $(COMPOSE) exec -u daemon $(MOODLE_SVC) bash -lc 'export PATH=/opt/bitnami/php/bin:$$PATH; cd /opt/bitnami/moodle && php admin/cli/purge_caches.php'

cron:
> $(COMPOSE) exec -u daemon $(MOODLE_SVC) bash -lc 'export PATH=/opt/bitnami/php/bin:$$PATH; cd /opt/bitnami/moodle && php admin/cli/cron.php || true'

restore: restore-new

restore-new:
> test -n "$(MBZ)" || { echo "MBZ required"; exit 2; }
> ./scripts/restore_backup.sh --mbz "$(MBZ)" --category-id "$(CATEGORY_ID)" --showdebug "$(SHOWDEBUG)"

restore-into:
> test -n "$(MBZ)" || { echo "MBZ required"; exit 2; }
> test -n "$(COURSE_ID)" || { echo "COURSE_ID required"; exit 2; }
> ./scripts/restore_backup.sh --mbz "$(MBZ)" --course-id "$(COURSE_ID)" --showdebug "$(SHOWDEBUG)"

PATH ?=
restore-path:
> test -n "$(PATH)" || { echo "PATH required"; exit 2; }
> if [[ -d "$(PATH)" ]]; then \
>   mbz="$$(ls -t "$(PATH)"/*.mbz 2>/dev/null | head -n 1)"; \
>   [[ -n "$$mbz" ]] || { echo "No .mbz files in $(PATH)"; exit 2; }; \
> else \
>   mbz="$(PATH)"; \
> fi; \
> test -f "$$mbz" || { echo "MBZ file not found: $$mbz"; exit 2; }
> mkdir -p ./data/mbz
> cp "$$mbz" ./data/mbz/
> MBZ="$$(basename "$$mbz")"; \
> if [[ -n "$(COURSE_ID)" ]]; then \
>   ./scripts/restore_backup.sh --mbz "$$MBZ" --course-id "$(COURSE_ID)" --showdebug "$(SHOWDEBUG)"; \
> else \
>   ./scripts/restore_backup.sh --mbz "$$MBZ" --category-id "$(CATEGORY_ID)" --showdebug "$(SHOWDEBUG)"; \
> fi

backup:
> mkdir -p "$(BACKUP_DIR)"
> $(COMPOSE) stop
> docker run --rm -v mymoodle_db_data:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar czf /backup/db_data.tgz .'
> docker run --rm -v mymoodle_moodle_app:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar czf /backup/moodle_app.tgz .'
> docker run --rm -v mymoodle_moodle_data:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar czf /backup/moodle_data.tgz .'
> $(COMPOSE) start
> echo "Backup written to: $(BACKUP_DIR)"

restore-backup:
> test -n "$(BACKUP_DIR)" || { echo "BACKUP_DIR required"; exit 2; }
> test -f "$(BACKUP_DIR)/db_data.tgz" || { echo "Missing $(BACKUP_DIR)/db_data.tgz"; exit 2; }
> $(COMPOSE) down -v
> $(COMPOSE) up -d
> docker run --rm -v mymoodle_db_data:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar xzf /backup/db_data.tgz'
> docker run --rm -v mymoodle_moodle_app:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar xzf /backup/moodle_app.tgz'
> docker run --rm -v mymoodle_moodle_data:/volume -v "$$(pwd)/$(BACKUP_DIR)":/backup busybox \
>   sh -c 'cd /volume && tar xzf /backup/moodle_data.tgz'
