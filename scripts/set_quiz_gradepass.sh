#!/usr/bin/env bash
set -euo pipefail

# Sets per-quiz "grade to pass" (grade_items.gradepass) from a course badges.json.
# This is required so completionpassgrade=1 actually has a threshold to evaluate.

if [[ -f ".env" ]]; then
  set -a
  source .env
  set +a
fi

ROOT_DIR=${ROOT_DIR:-/home/yves/mymoodle}
COURSE=${COURSE:-${COURSE_SHORTNAME:-}}
COURSE_SLUG=${COURSE_SLUG:-}
SPEC_PATH=${SPEC_PATH:-}
GRADEPASS=${GRADEPASS:-}
DBPASS=${DB_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}
DBNAME=${MARIADB_DATABASE:-moodle}

if [[ -z "$COURSE" ]]; then
  echo "COURSE (course shortname) is required." >&2
  exit 2
fi

spec_path=""
if [[ -n "$SPEC_PATH" ]]; then
  spec_path="$SPEC_PATH"
elif [[ -n "$COURSE_SLUG" ]]; then
  spec_path="$ROOT_DIR/content/courses/$COURSE_SLUG/badges.json"
fi

if [[ -n "$spec_path" && -f "$spec_path" ]]; then
  SQL=$(python3 - "$COURSE" "$spec_path" <<'PY'
import json
import re
import sys
from pathlib import Path

course_shortname = sys.argv[1]
spec_path = Path(sys.argv[2])

data = json.loads(spec_path.read_text(encoding='utf-8'))
badges = data.get('badges', data)

rules = []
for badge in badges:
    for c in badge.get('criteria', []) or []:
        if c.get('type') != 'quizgrade':
            continue
        slug = (c.get('activityshortname') or '').strip()
        if not slug:
            continue
        if not re.fullmatch(r"[A-Za-z0-9_-]+", slug):
            raise SystemExit(f"Unsafe activityshortname: {slug!r}")
        pg = c.get('passinggrade', None)
        if pg is None:
            continue
        try:
            pg = float(pg)
        except Exception:
            raise SystemExit(f"Invalid passinggrade for {slug}: {pg!r}")
        rules.append((slug, pg))

if not rules:
    print("SELECT 'No quizgrade rules found in badges spec' AS info")
    raise SystemExit(0)

# De-duplicate by slug, keep last occurrence.
merged = {}
for slug, pg in rules:
    merged[slug] = pg

stmts = []
for slug, pg in sorted(merged.items()):
    # Heuristic:
    # - 0..1 => fraction
    # - 1..100 => percent
    # - >100 => absolute grade value (clamped to grademax)
    if 0 <= pg <= 1:
        expr = f"ROUND(gi.grademax * {pg:.6f}, 5)"
    elif 1 < pg <= 100:
        expr = f"ROUND(gi.grademax * ({pg:.6f} / 100.0), 5)"
    else:
        expr = f"LEAST(gi.grademax, {pg:.6f})"

    stmts.append(f"""
UPDATE mdl_grade_items gi
JOIN mdl_course c ON c.id = gi.courseid
JOIN mdl_quiz q ON q.id = gi.iteminstance
JOIN mdl_course_modules cm ON cm.course = c.id AND cm.instance = q.id
JOIN mdl_modules m ON m.id = cm.module AND m.name = 'quiz'
SET gi.gradepass = {expr}
WHERE c.shortname = '{course_shortname.replace("'", "''")}'
  AND gi.itemtype = 'mod'
  AND gi.itemmodule = 'quiz'
  AND cm.idnumber = '{slug}';
""".strip())

print("\n".join(stmts))
PY
)

  # If python emitted the "no rules" select, still execute to keep behavior consistent.
  echo "Applying per-quiz gradepass thresholds for course ${COURSE} from ${spec_path}"
  docker compose --env-file .env exec db bash -lc \
    "mariadb -uroot -p\"$DBPASS\" -D \"$DBNAME\" -e \"$SQL\""
  exit 0
fi

if [[ -z "$GRADEPASS" ]]; then
  echo "No badges.json found for per-quiz gradepass, and GRADEPASS not provided. Nothing to do." >&2
  exit 0
fi

# Fallback: set a single gradepass for all quiz grade items in the course.
SQL=$(
cat <<EOF
UPDATE mdl_grade_items gi
JOIN mdl_course c ON c.id = gi.courseid
SET gi.gradepass = ${GRADEPASS}
WHERE c.shortname = '${COURSE}'
  AND gi.itemtype = 'mod'
  AND gi.itemmodule = 'quiz';
EOF
)

echo "Applying uniform quiz gradepass=${GRADEPASS} for course ${COURSE}"
docker compose --env-file .env exec db bash -lc \
  "mariadb -uroot -p\"$DBPASS\" -D \"$DBNAME\" -e \"$SQL\""
