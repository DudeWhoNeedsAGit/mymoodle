#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=${ROOT_DIR:-/home/yves/mymoodle}
MANIFEST=${MANIFEST:-}
CATEGORY_ID=${CATEGORY_ID:-}
DRY_RUN=${DRY_RUN:-0}
OVERWRITE=${OVERWRITE:-0}
UPDATE=${UPDATE:-0}
ALL=${ALL:-0}

manifest_to_container() {
  local path="$1"
  if [[ "$path" == /content/* ]]; then
    echo "$path"
  elif [[ "$path" == content/* ]]; then
    echo "/content/${path#content/}"
  elif [[ "$path" == "$ROOT_DIR"/content/* ]]; then
    echo "/content/${path#"$ROOT_DIR"/content/}"
  else
    echo "$path"
  fi
}

manifests=()
if [[ -n "$MANIFEST" ]]; then
  manifests+=("$MANIFEST")
else
  mapfile -t manifests < <(find content/courses -maxdepth 2 -name manifest.json | sort)
fi

if [[ "${#manifests[@]}" -eq 0 ]]; then
  echo "No manifests found under content/courses" >&2
  exit 1
fi

for manifest in "${manifests[@]}"; do
  args=("--manifest=$(manifest_to_container "$manifest")")
  if [[ -n "$CATEGORY_ID" ]]; then
    args+=("--categoryid=${CATEGORY_ID}")
  fi
  if [[ "$DRY_RUN" == "1" ]]; then
    args+=("--dry-run")
  fi
  if [[ "$OVERWRITE" == "1" ]]; then
    args+=("--overwrite")
  fi
  if [[ "$UPDATE" == "1" ]]; then
    args+=("--update")
  fi

  echo "Importing: $manifest"
  docker compose --env-file .env exec -u daemon moodle bash -lc \
    "/opt/bitnami/php/bin/php /opt/bitnami/moodle/local/contentimport/cli/import.php ${args[*]}"

  course_slug="$(basename "$(dirname "$manifest")")"
  # The import CLI runs in the container (paths like /content/...), but our post-import
  # helpers run on the host. Map /content/... back to ./content/... so we can read it.
  manifest_host="$manifest"
  if [[ "$manifest_host" == /content/* ]]; then
    manifest_host="content/${manifest_host#/content/}"
  fi
  if [[ "$manifest_host" == "$ROOT_DIR"/content/* ]]; then
    manifest_host="content/${manifest_host#"$ROOT_DIR"/content/}"
  fi
  if course_shortname="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("course", {}).get("shortname", ""))' "$manifest_host")"; then
    :
  else
    echo "WARN: Failed to parse course.shortname from manifest: ${manifest_host}" >&2
    course_shortname=""
  fi
  course_shortname="${course_shortname//$'\n'/}"

  # Allow per-course import defaults stored in manifest.json under "import".
  # Precedence: explicit env var > manifest.json > hard defaults.
  manifest_set_completion="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("set_completion", ""))' "$manifest_host" 2>/dev/null || true)"
  manifest_clean_dups="$(python3 -c 'import json,sys; v=json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("clean_duplicate_answers", ""); print("" if v is None else v)' "$manifest_host" 2>/dev/null || true)"
  manifest_quiz_gradepass="$(python3 -c 'import json,sys; v=json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("quiz_gradepass", ""); print("" if v is None else v)' "$manifest_host" 2>/dev/null || true)"
  manifest_assign_grademax="$(python3 -c 'import json,sys; v=json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("assign_grademax", ""); print("" if v is None else v)' "$manifest_host" 2>/dev/null || true)"
  manifest_assign_gradepass="$(python3 -c 'import json,sys; v=json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("assign_gradepass", ""); print("" if v is None else v)' "$manifest_host" 2>/dev/null || true)"

  : "${SET_COMPLETION:=${manifest_set_completion}}"
  : "${QUIZ_GRADEPASS:=${manifest_quiz_gradepass}}"
  : "${ASSIGN_GRADEMAX:=${manifest_assign_grademax}}"
  : "${ASSIGN_GRADEPASS:=${manifest_assign_gradepass}}"
  : "${CLEAN_DUPLICATE_ANSWERS:=${manifest_clean_dups}}"

  # Repo defaults if neither env nor manifest specify them.
  : "${SET_COMPLETION:=quiz,assign,book,page,forum,label}"
  : "${QUIZ_GRADEPASS:=2}"
  : "${ASSIGN_GRADEMAX:=10}"
  : "${ASSIGN_GRADEPASS:=2}"
  : "${CLEAN_DUPLICATE_ANSWERS:=1}"

  if [[ "${BADGES:-0}" == "1" ]]; then
    if [[ -z "$course_shortname" ]]; then
      echo "Skipping badges for $course_slug (course shortname missing in manifest)" >&2
    else
      # Make quiz "pass grade" thresholds match badges.json before creating badge criteria.
      COURSE="$course_shortname" COURSE_SLUG="$course_slug" ./scripts/set_quiz_gradepass.sh || true
      COURSE="$course_slug" SHORTNAME="$course_shortname" ./scripts/apply_badges.sh
    fi
  fi
  if [[ -n "${SET_COMPLETION:-}" ]]; then
    if [[ -z "$course_shortname" ]]; then
      echo "Skipping completion rules for $course_slug (course shortname missing in manifest)" >&2
    else
      MODULES="${SET_COMPLETION}" COURSE="$course_shortname" ./scripts/set_completion_rules.sh
      if [[ ",${SET_COMPLETION}," == *",quiz,"* ]]; then
        if [[ "${BADGES:-0}" == "1" && -f "content/courses/${course_slug}/badges.json" ]]; then
          COURSE="$course_shortname" COURSE_SLUG="$course_slug" ./scripts/set_quiz_gradepass.sh
        else
          COURSE="$course_shortname" GRADEPASS="${QUIZ_GRADEPASS:-2}" ./scripts/set_quiz_gradepass.sh
        fi
      fi
      if [[ ",${SET_COMPLETION}," == *",assign,"* ]]; then
        # Assignments need Moodle APIs to reliably create grade_items (grade=0 => no grade item).
        docker compose --env-file .env exec -T -u daemon moodle bash -lc \
          "export PATH=/opt/bitnami/php/bin:\$PATH; cd /opt/bitnami/moodle; \
           php local/contentimport/cli/set_assign_rules.php \
             --course-shortname='${course_shortname}' \
             --grademax='${ASSIGN_GRADEMAX:-10}' \
             --gradepass='${ASSIGN_GRADEPASS:-2}' \
             --force"
      fi
    fi
  fi
  if [[ "${CLEAN_DUPLICATE_ANSWERS:-0}" == "1" ]]; then
    ./scripts/cleanup_quiz_answers.sh
  fi

done
