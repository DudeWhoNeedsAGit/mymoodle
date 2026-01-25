#!/usr/bin/env bash
set -euo pipefail

# Audits the Moodle DB for course import policies (completion + gradepass).
# Uses per-course defaults from content/courses/<slug>/manifest.json "import" block.

ROOT_DIR=${ROOT_DIR:-/home/yves/mymoodle}

if [[ -f ".env" ]]; then
  set -a
  source .env
  set +a
fi

DBPASS=${DB_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}
DBNAME=${DB_NAME:-${MARIADB_DATABASE:-moodle}}

if [[ -z "${DBPASS}" ]]; then
  echo "DB_ROOT_PASSWORD (or MARIADB_ROOT_PASSWORD) missing in .env" >&2
  exit 2
fi

sql() {
  local q="$1"
  docker compose --env-file .env exec -T db bash -lc \
    "mariadb -uroot -p\"$DBPASS\" -D \"$DBNAME\" -N -B -e \"$q\""
}

manifest_defaults_json() {
  python3 - "$1" <<'PY'
import json, sys, os
path = sys.argv[1]
with open(path, encoding="utf-8") as fh:
    j = json.load(fh)

course = j.get("course", {}) or {}
imp = j.get("import", {}) or {}

def get(name, default):
    v = imp.get(name, default)
    if v is None:
        return default
    return v

out = {
    "slug": os.path.basename(os.path.dirname(path)),
    "shortname": course.get("shortname", ""),
    "set_completion": get("set_completion", "quiz,assign,book,page,forum,label"),
    "quiz_gradepass": float(get("quiz_gradepass", 2)),
    "assign_grademax": int(get("assign_grademax", 10)),
    "assign_gradepass": float(get("assign_gradepass", 2)),
    "clean_duplicate_answers": int(get("clean_duplicate_answers", 1)),
}
print(json.dumps(out))
PY
}

fail=0

mapfile -t manifests < <(find content/courses -maxdepth 2 -name manifest.json | sort)
if [[ "${#manifests[@]}" -eq 0 ]]; then
  echo "No manifests found under content/courses" >&2
  exit 2
fi

for manifest in "${manifests[@]}"; do
  course_fail=0
  cfg="$(manifest_defaults_json "$manifest")"
  slug="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["slug"])' "$cfg")"
  shortname="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["shortname"])' "$cfg")"
  set_completion="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["set_completion"])' "$cfg")"
  quiz_gradepass="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["quiz_gradepass"])' "$cfg")"
  assign_grademax="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["assign_grademax"])' "$cfg")"
  assign_gradepass="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["assign_gradepass"])' "$cfg")"

  if [[ -z "$shortname" ]]; then
    echo "FAIL [$slug]: manifest missing course.shortname ($manifest)" >&2
    fail=1
    continue
  fi

  course_row="$(sql "SELECT id, enablecompletion FROM mdl_course WHERE shortname='${shortname}' LIMIT 1;")" || course_row=""
  if [[ -z "$course_row" ]]; then
    echo "FAIL [$slug/$shortname]: course not found in DB (import it?)" >&2
    fail=1
    continue
  fi

  courseid="$(awk '{print $1}' <<<"$course_row")"
  enablecompletion="$(awk '{print $2}' <<<"$course_row")"
  if [[ "$enablecompletion" != "1" ]]; then
    echo "FAIL [$slug/$shortname]: mdl_course.enablecompletion=$enablecompletion (expected 1)" >&2
    fail=1
    course_fail=1
  fi

  IFS=',' read -ra mods <<<"$set_completion"
  # Normalize (trim spaces).
  for i in "${!mods[@]}"; do
    mods[$i]="$(echo "${mods[$i]}" | xargs)"
  done

  has() { local x="$1"; for m in "${mods[@]}"; do [[ "$m" == "$x" ]] && return 0; done; return 1; }

  # Viewed modules.
  viewed=()
  for m in book page forum label; do
    if has "$m"; then viewed+=("$m"); fi
  done
  if [[ "${#viewed[@]}" -gt 0 ]]; then
    in_sql=$(printf "'%s'," "${viewed[@]}"); in_sql="${in_sql%,}"
    bad_count="$(sql "SELECT COUNT(*) FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name IN (${in_sql}) AND (cm.completion<>2 OR cm.completionview<>1 OR cm.completionpassgrade<>0);")"
    if [[ "${bad_count:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_count} viewed-modules missing completion(view) (modules=${viewed[*]})" >&2
      sql "SELECT m.name, cm.id, cm.completion, cm.completionview, cm.completionpassgrade FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name IN (${in_sql}) AND (cm.completion<>2 OR cm.completionview<>1 OR cm.completionpassgrade<>0) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi
  fi

  # Quiz: completion flags + gradepass.
  if has "quiz"; then
    bad_cm="$(sql "SELECT COUNT(*) FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name='quiz' AND (cm.completion<>2 OR cm.completionview<>0 OR cm.completionpassgrade<>1 OR cm.completiongradeitemnumber<>0);")"
    if [[ "${bad_cm:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_cm} quiz modules have wrong completion(passgrade) flags" >&2
      sql "SELECT cm.id, cm.instance AS quizid, cm.completion, cm.completionview, cm.completionpassgrade, cm.completiongradeitemnumber FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name='quiz' AND (cm.completion<>2 OR cm.completionview<>0 OR cm.completionpassgrade<>1 OR cm.completiongradeitemnumber<>0) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi

    bad_gi="$(sql "SELECT COUNT(*) FROM mdl_grade_items gi WHERE gi.courseid=${courseid} AND gi.itemmodule='quiz' AND (gi.gradepass IS NULL OR gi.gradepass=0 OR ABS(gi.gradepass-${quiz_gradepass})>0.00001);")"
    if [[ "${bad_gi:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_gi} quiz grade_items have wrong gradepass (expected ${quiz_gradepass})" >&2
      sql "SELECT gi.iteminstance AS quizid, gi.itemname, gi.grademax, gi.gradepass FROM mdl_grade_items gi WHERE gi.courseid=${courseid} AND gi.itemmodule='quiz' AND (gi.gradepass IS NULL OR gi.gradepass=0 OR ABS(gi.gradepass-${quiz_gradepass})>0.00001) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi
  fi

  # Assign: must be graded, grade item must exist + gradepass, completion passgrade.
  if has "assign"; then
    # completion flags on course_modules.
    bad_assign_cm="$(sql "SELECT COUNT(*) FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name='assign' AND (cm.completion<>2 OR cm.completionview<>0 OR cm.completionpassgrade<>1 OR cm.completiongradeitemnumber<>0);")"
    if [[ "${bad_assign_cm:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_assign_cm} assignment modules have wrong completion(passgrade) flags" >&2
      sql "SELECT cm.id, cm.instance AS assignid, cm.completion, cm.completionview, cm.completionpassgrade, cm.completiongradeitemnumber FROM mdl_course_modules cm JOIN mdl_modules m ON m.id=cm.module WHERE cm.course=${courseid} AND m.name='assign' AND (cm.completion<>2 OR cm.completionview<>0 OR cm.completionpassgrade<>1 OR cm.completiongradeitemnumber<>0) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi

    # assign.grade must be >0 and match expected grademax.
    bad_assign_grade="$(sql "SELECT COUNT(*) FROM mdl_assign a WHERE a.course=${courseid} AND (a.grade IS NULL OR a.grade<>${assign_grademax});")"
    if [[ "${bad_assign_grade:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_assign_grade} assignments have wrong grademax (expected ${assign_grademax})" >&2
      sql "SELECT a.id, a.name, a.grade FROM mdl_assign a WHERE a.course=${courseid} AND (a.grade IS NULL OR a.grade<>${assign_grademax}) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi

    # Grade items must exist and have gradepass.
    bad_assign_gi="$(sql "SELECT COUNT(*) FROM mdl_grade_items gi WHERE gi.courseid=${courseid} AND gi.itemmodule='assign' AND (gi.grademax<>${assign_grademax} OR gi.gradepass IS NULL OR gi.gradepass=0 OR ABS(gi.gradepass-${assign_gradepass})>0.00001);")"
    if [[ "${bad_assign_gi:-0}" != "0" ]]; then
      echo "FAIL [$slug/$shortname]: ${bad_assign_gi} assignment grade_items wrong (expected grademax=${assign_grademax} gradepass=${assign_gradepass})" >&2
      sql "SELECT gi.iteminstance AS assignid, gi.itemname, gi.grademax, gi.gradepass FROM mdl_grade_items gi WHERE gi.courseid=${courseid} AND gi.itemmodule='assign' AND (gi.grademax<>${assign_grademax} OR gi.gradepass IS NULL OR gi.gradepass=0 OR ABS(gi.gradepass-${assign_gradepass})>0.00001) LIMIT 10;" | sed 's/^/  /' >&2
      fail=1
      course_fail=1
    fi
  fi

  if [[ "$course_fail" == "0" ]]; then
    echo "OK  [$slug/$shortname]"
  else
    echo "DONE[$slug/$shortname] (see FAIL lines above)" >&2
  fi
done

if [[ "$fail" != "0" ]]; then
  exit 1
fi
