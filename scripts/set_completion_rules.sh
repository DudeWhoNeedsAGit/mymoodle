#!/usr/bin/env bash
set -euo pipefail

if [[ -f ".env" ]]; then
  set -a
  source .env
  set +a
fi

# Allow simple CLI usage:
#   ./scripts/set_completion_rules.sh COURSE=M6 MODULES=quiz,book
#   ./scripts/set_completion_rules.sh M6 quiz,book
if [[ $# -ge 1 ]]; then
  for arg in "$@"; do
    case "$arg" in
      COURSE=*) COURSE="${arg#COURSE=}" ;;
      MODULES=*) MODULES="${arg#MODULES=}" ;;
      FORCE=*) FORCE="${arg#FORCE=}" ;;
      *)
        if [[ -z "${COURSE:-}" ]]; then
          COURSE="$arg"
        elif [[ -z "${MODULES:-}" ]]; then
          MODULES="$arg"
        fi
        ;;
    esac
  done
fi

COURSE=${COURSE:-} # course shortname
MODULES=${MODULES:-quiz}
FORCE=${FORCE:-0}
DBPASS=${DB_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}
DBNAME=${MARIADB_DATABASE:-moodle}

if [[ -z "$COURSE" ]]; then
  echo "COURSE (shortname) is required." >&2
  exit 2
fi

IFS=',' read -ra MODULE_LIST <<<"$MODULES"
MODULES_SQL=$(printf "'%s', " "${MODULE_LIST[@]}")
MODULES_SQL=${MODULES_SQL%, }

COND_FORCE=""
if [[ "$FORCE" != "1" ]]; then
  # Only touch modules which have no completion rules yet.
  COND_FORCE="AND cm.completion = 0"
fi

SQL=$(
cat <<EOF
-- Ensure course completion tracking is enabled.
UPDATE mdl_course
SET enablecompletion = 1
WHERE shortname = '${COURSE}';

-- Non-quiz modules: mark complete when viewed.
UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 1,
    cm.completionpassgrade = 0,
    cm.completiongradeitemnumber = NULL,
    cm.completionexpected = 0
WHERE c.shortname = '${COURSE}'
  AND m.name IN (${MODULES_SQL})
  AND m.name NOT IN ('quiz', 'assign')
  ${COND_FORCE};

-- Quiz modules: mark complete when passing grade.
UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 0,
    cm.completionpassgrade = 1,
    cm.completiongradeitemnumber = 0,
    cm.completionexpected = 0
WHERE c.shortname = '${COURSE}'
  AND m.name = 'quiz'
  AND m.name IN (${MODULES_SQL})
  ${COND_FORCE};

-- Assignment modules: mark complete when passing grade.
UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 0,
    cm.completionpassgrade = 1,
    cm.completiongradeitemnumber = 0,
    cm.completionexpected = 0
WHERE c.shortname = '${COURSE}'
  AND m.name = 'assign'
  AND m.name IN (${MODULES_SQL})
  ${COND_FORCE};
EOF
)

echo "Applying completion rules for course ${COURSE} modules: ${MODULE_LIST[*]}"
docker compose --env-file .env exec db bash -lc \
  "mariadb -uroot -p\"$DBPASS\" -D \"$DBNAME\" -e \"$SQL\""
