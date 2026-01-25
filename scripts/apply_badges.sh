#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=${ROOT_DIR:-/home/yves/mymoodle}
COURSE=${COURSE:-}
SHORTNAME=${SHORTNAME:-}
SPEC_PATH=${SPEC_PATH:-}
MANIFEST=${MANIFEST:-}

content_path_to_container() {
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

if [[ -n "$SPEC_PATH" ]]; then
  spec_path="$SPEC_PATH"
  if [[ -z "$COURSE" ]]; then
    course_dir="$(dirname "$spec_path")"
    COURSE="$(basename "$course_dir")"
  fi
elif [[ -n "$COURSE" ]]; then
  spec_path="$ROOT_DIR/content/courses/$COURSE/badges.json"
else
  echo "SPEC_PATH or COURSE is required" >&2
  exit 2
fi

if [[ ! -f "$spec_path" ]]; then
  echo "No badges spec found at $spec_path (skipping)"
  exit 0
fi

if [[ -z "$MANIFEST" ]]; then
  MANIFEST="$ROOT_DIR/content/courses/$COURSE/manifest.json"
fi

if [[ -z "$SHORTNAME" ]]; then
  if [[ ! -f "$MANIFEST" ]]; then
    echo "Manifest not found: $MANIFEST" >&2
    exit 2
  fi
  SHORTNAME=$(python3 - <<'PY'
import json, sys
path = sys.argv[1]
with open(path, 'r', encoding='utf-8') as fh:
    manifest = json.load(fh)
shortname = manifest.get('course', {}).get('shortname', '')
if not shortname:
    raise SystemExit('Manifest missing course.shortname')
print(shortname)
PY
"$MANIFEST")
fi

if [[ -z "$SHORTNAME" ]]; then
  echo "Unable to determine course shortname" >&2
  exit 3
fi

spec_container=$(content_path_to_container "$spec_path")

args=("--course=$SHORTNAME" "--spec=$spec_container")

echo "Applying badges for $COURSE (shortname: $SHORTNAME)"
docker compose --env-file .env exec -u daemon moodle bash -lc \
  "/opt/bitnami/php/bin/php /host-scripts/badge_cli.php ${args[*]}"
