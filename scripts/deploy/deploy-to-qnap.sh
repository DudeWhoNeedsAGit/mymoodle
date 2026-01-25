#!/bin/bash

# QNAP Deployment Script
# Deploy this Moodle+MariaDB stack to a QNAP NAS over SSH (docker compose on the NAS).

set -e  # Exit on any error

# Load configuration from environment or local file
load_config() {
    # Load KEY=VALUE files without clobbering already-exported env vars.
    load_env_file_preserve() {
        local file="$1"
        while IFS= read -r line || [[ -n "$line" ]]; do
            # Trim leading whitespace.
            line="${line#"${line%%[![:space:]]*}"}"
            [[ -z "$line" || "$line" == \#* ]] && continue
            if [[ "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
                local key="${BASH_REMATCH[1]}"
                local val="${BASH_REMATCH[2]}"
                if [[ -n "${!key:-}" ]]; then
                    continue
                fi
                export "${key}=${val}"
            fi
        done < "$file"
    }

    # Prefer repo .env (used by Makefile/docker compose) and allow an optional
    # .qnap-deploy.env file for per-machine secrets.
    if [[ -f ".env" ]]; then
        log_info "Loading configuration from .env"
        load_env_file_preserve ".env"
    fi
    if [[ -f ".qnap-deploy.env" ]]; then
        log_info "Loading configuration from .qnap-deploy.env"
        load_env_file_preserve ".qnap-deploy.env"
    fi

    # Check if required variables are set
    if [[ -z "$QNAP_IP" ]]; then
        log_error "QNAP_IP environment variable is not set"
        log_info "Please set it with: export QNAP_IP='your-qnap-ip'"
        log_info "Or create .qnap-deploy.env file with your configuration"
        exit 1
    fi

    if [[ -z "$QNAP_USER" ]]; then
        log_error "QNAP_USER environment variable is not set"
        log_info "Please set it with: export QNAP_USER='your-username'"
        log_info "Or create .qnap-deploy.env file with your configuration"
        exit 1
    fi

    # Set defaults for optional variables
    QNAP_PROJECT_DIR=${QNAP_PROJECT_DIR:-"/share/CACHEDEV1_DATA/mymoodle"}
    DOCKER_COMPOSE_FILE=${DOCKER_COMPOSE_FILE:-"docker-compose.qnap.yml"}
    QNAP_SSH_KEY=${QNAP_SSH_KEY:-""}
    QNAP_DOCKER_BIN=${QNAP_DOCKER_BIN:-"/share/CACHEDEV1_DATA/.qpkg/container-station/bin/docker"}

    log_info "Configuration loaded:"
    log_info "  QNAP IP: $QNAP_IP"
    log_info "  QNAP User: $QNAP_USER"
    log_info "  Project Dir: $QNAP_PROJECT_DIR"
    log_info "  Docker Bin (QNAP): $QNAP_DOCKER_BIN"
}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Resolve which SSH private key to use.
    SSH_KEY_FILE="${QNAP_SSH_KEY:-}"
    if [[ "$SSH_KEY_FILE" == "~/"* ]]; then
        SSH_KEY_FILE="${HOME}/${SSH_KEY_FILE:2}"
    fi
    if [[ -z "$SSH_KEY_FILE" ]]; then
        for key_name in qnap_key id_rsa; do
            if [[ -f ~/.ssh/${key_name} ]]; then
                SSH_KEY_FILE=~/.ssh/${key_name}
                break
            fi
        done
    fi

    if [[ -z "$SSH_KEY_FILE" || ! -f "$SSH_KEY_FILE" ]]; then
        log_error "SSH key not found. Set QNAP_SSH_KEY or place a key at ~/.ssh/qnap_key"
        exit 1
    fi

    # Check if Docker is available locally (for building)
    if ! command -v rsync &> /dev/null; then
        log_error "rsync is not installed locally. Please install rsync first."
        exit 1
    fi

    log_success "Prerequisites check passed"
}

# Ensure SSH access to QNAP (non-interactive; fails fast if auth is not ready).
setup_ssh_access() {
    log_info "Testing SSH access to QNAP..."

    SSH_OPTS=(-o ConnectTimeout=10 -o BatchMode=yes -i "$SSH_KEY_FILE")
    SCP_OPTS=(-o ConnectTimeout=10 -o BatchMode=yes -i "$SSH_KEY_FILE")

    if ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "echo 'SSH connection successful'" &>/dev/null; then
        log_success "SSH connection established"
    else
        log_error "SSH connection failed (user=${QNAP_USER} ip=${QNAP_IP} key=${SSH_KEY_FILE})"
        exit 1
    fi
}

# Prepare QNAP environment
prepare_qnap() {
    log_info "Preparing QNAP environment..."

    # Create project directory
    ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "mkdir -p '${QNAP_PROJECT_DIR}'"

    # Create directories used as bind mounts (QNAP-friendly backup/restore).
    ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "mkdir -p \
      '${QNAP_PROJECT_DIR}/volumes/db_data' \
      '${QNAP_PROJECT_DIR}/volumes/moodle_app' \
      '${QNAP_PROJECT_DIR}/volumes/moodle_data' \
      '${QNAP_PROJECT_DIR}/data/mbz' \
      '${QNAP_PROJECT_DIR}/backups' \
      '${QNAP_PROJECT_DIR}/logs'"

    # Ensure Docker is available on QNAP (Container Station installs it off-PATH).
    if ! ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "test -x '${QNAP_DOCKER_BIN}'"; then
        log_error "Docker binary not found on QNAP at: ${QNAP_DOCKER_BIN}"
        log_info "If Container Station is installed, adjust QNAP_DOCKER_BIN in .env"
        exit 1
    fi

    if ! ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "${QNAP_DOCKER_BIN} compose version" &>/dev/null; then
        log_error "Docker Compose (v2) not available via '${QNAP_DOCKER_BIN} compose'"
        exit 1
    fi

    log_success "QNAP environment prepared"
}

# Deploy to QNAP
deploy_to_qnap() {
    log_info "Deploying to QNAP..."

    # Sync only the repo bits needed to run the stack on QNAP. Do NOT sync
    # local runtime state like data/db or data/moodledata (permissions, huge).
    log_info "Syncing repo payload to QNAP..."
    local sync_paths=(
        "docker-compose.qnap.yml"
        "config"
        "scripts"
        "plugins"
        "content"
        "data/mbz"
    )
    local existing_paths=()
    for p in "${sync_paths[@]}"; do
        if [[ -e "$p" ]]; then
            existing_paths+=("$p")
        fi
    done
    rsync -avz --delete -e "ssh -o BatchMode=yes -o ConnectTimeout=10 -i ${SSH_KEY_FILE}" \
        "${existing_paths[@]}" \
        ${QNAP_USER}@${QNAP_IP}:${QNAP_PROJECT_DIR}/

    # Copy QNAP compose file into project root (in case DOCKER_COMPOSE_FILE is overridden).
    scp "${SCP_OPTS[@]}" "${DOCKER_COMPOSE_FILE}" ${QNAP_USER}@${QNAP_IP}:${QNAP_PROJECT_DIR}/

    # Generate a QNAP-specific env file on the NAS:
    # - keep local defaults but override MOODLE_HOST + CFG_WWWROOT for the NAS URL
    local qnap_moodle_host="${QNAP_MOODLE_HOST:-$QNAP_IP}"
    local qnap_wwwroot="${QNAP_CFG_WWWROOT:-http://${qnap_moodle_host}:${MOODLE_HTTP_PORT:-8088}}"

    log_info "Generating .env.qnap (MOODLE_HOST=${qnap_moodle_host}, CFG_WWWROOT=${qnap_wwwroot})"
    tmp_env="$(mktemp)"
    # Drop keys we must override for the NAS env file, then append NAS values.
    awk -F= '!/^(MOODLE_HOST|CFG_WWWROOT|QNAP_PROJECT_DIR|QNAP_DOCKER_BIN)=/' .env > "$tmp_env"
    {
        echo "MOODLE_HOST=${qnap_moodle_host}"
        echo "CFG_WWWROOT=${qnap_wwwroot}"
        echo "QNAP_PROJECT_DIR=${QNAP_PROJECT_DIR}"
        echo "QNAP_DOCKER_BIN=${QNAP_DOCKER_BIN}"
    } >> "$tmp_env"
    scp "${SCP_OPTS[@]}" "$tmp_env" ${QNAP_USER}@${QNAP_IP}:${QNAP_PROJECT_DIR}/.env.qnap
    rm -f "$tmp_env"

    # Start services on the NAS
    log_info "Starting services on QNAP..."
    ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "cd '${QNAP_PROJECT_DIR}' && '${QNAP_DOCKER_BIN}' compose --env-file .env.qnap -f '${DOCKER_COMPOSE_FILE}' up -d"

    log_success "Deployment completed!"
}

# Run a command on QNAP in a login-less, predictable shell.
remote_sh() {
    local cmd="$1"
    # Important: Do NOT use a login shell on QNAP. QTS may attach interactive
    # console menu hooks to login shells which crash in non-TTY SSH sessions.
    ssh "${SSH_OPTS[@]}" "${QNAP_USER}@${QNAP_IP}" "bash -c $(printf '%q' "$cmd")"
}

remote_compose_exec() {
    local service="$1"
    local user="$2"
    local inner="$3"
    remote_sh "cd '$QNAP_PROJECT_DIR' && '$QNAP_DOCKER_BIN' compose --env-file .env.qnap -f '$DOCKER_COMPOSE_FILE' exec -T -u '$user' '$service' bash -lc $(printf '%q' "$inner")"
}

remote_db_scalar() {
    local sql="$1"
    remote_compose_exec db root "mariadb -uroot -p\"\$MARIADB_ROOT_PASSWORD\" -D \"\$MARIADB_DATABASE\" -N -s -e $(printf '%q' "$sql")"
}

remote_db_exec() {
    local sql="$1"
    remote_compose_exec db root "mariadb -uroot -p\"\$MARIADB_ROOT_PASSWORD\" -D \"\$MARIADB_DATABASE\" -e $(printf '%q' "$sql")"
}

wait_for_moodle_installed() {
    local timeout="${DEPLOY_INSTALL_TIMEOUT:-900}"
    local start
    start="$(date +%s)"
    while true; do
        # There is no stable isinstalled.php across versions; use DB presence instead.
        if [[ "$(remote_db_scalar "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='mdl_config';" | tr -d '[:space:]')" == "1" ]]; then
            return 0
        fi
        if (( $(date +%s) - start > timeout )); then
            return 1
        fi
        sleep 5
    done
}

run_moodle_upgrade() {
    log_info "Running Moodle upgrade (non-interactive)..."
    remote_compose_exec moodle daemon "export PATH=/opt/bitnami/php/bin:\$PATH; cd /opt/bitnami/moodle; php admin/cli/upgrade.php --non-interactive"
}

apply_completion_rules_sql() {
    local course_shortname="$1"
    local modules_csv="$2"
    local force="${3:-1}"

    # Build a quoted IN (...) list.
    local modules_sql=""
    IFS=',' read -ra _mods <<<"$modules_csv"
    for m in "${_mods[@]}"; do
        m="${m// /}"
        [[ -z "$m" ]] && continue
        modules_sql+="'${m}',"
    done
    modules_sql="${modules_sql%,}"
    [[ -z "$modules_sql" ]] && return 0

    local cond_force=""
    if [[ "$force" != "1" ]]; then
        cond_force="AND cm.completion = 0"
    fi

    local sql="
UPDATE mdl_course
SET enablecompletion = 1
WHERE shortname = '${course_shortname//\'/\'\'}';

UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 1,
    cm.completionpassgrade = 0,
    cm.completiongradeitemnumber = NULL,
    cm.completionexpected = 0
WHERE c.shortname = '${course_shortname//\'/\'\'}'
  AND m.name IN (${modules_sql})
  AND m.name NOT IN ('quiz', 'assign')
  ${cond_force};

UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 0,
    cm.completionpassgrade = 1,
    cm.completiongradeitemnumber = 0,
    cm.completionexpected = 0
WHERE c.shortname = '${course_shortname//\'/\'\'}'
  AND m.name = 'quiz'
  AND m.name IN (${modules_sql})
  ${cond_force};

UPDATE mdl_course_modules cm
JOIN mdl_course c ON c.id = cm.course
JOIN mdl_modules m ON m.id = cm.module
SET cm.completion = 2,
    cm.completionview = 0,
    cm.completionpassgrade = 1,
    cm.completiongradeitemnumber = 0,
    cm.completionexpected = 0
WHERE c.shortname = '${course_shortname//\'/\'\'}'
  AND m.name = 'assign'
  AND m.name IN (${modules_sql})
  ${cond_force};
"

    log_info "Applying completion rules for ${course_shortname} (modules: ${modules_csv})"
    remote_db_scalar "$sql" >/dev/null
}

apply_uniform_quiz_gradepass() {
    local course_shortname="$1"
    local gradepass="$2"
    local sql="
UPDATE mdl_grade_items gi
JOIN mdl_course c ON c.id = gi.courseid
SET gi.gradepass = ${gradepass}
WHERE c.shortname = '${course_shortname//\'/\'\'}'
  AND gi.itemtype = 'mod'
  AND gi.itemmodule = 'quiz';
"
    log_info "Applying uniform quiz gradepass=${gradepass} for ${course_shortname}"
    remote_db_scalar "$sql" >/dev/null
}

apply_quiz_gradepass_from_badges() {
    local course_shortname="$1"
    local badges_path="$2" # local path

    if [[ ! -f "$badges_path" ]]; then
        return 1
    fi

    local sql
    if ! command -v python3 >/dev/null 2>&1; then
        log_warning "python3 not found locally; cannot derive per-quiz gradepass from badges.json"
        return 1
    fi

    sql="$(python3 - "$course_shortname" "$badges_path" <<'PY'
import json, re, sys
course_shortname = sys.argv[1]
spec_path = sys.argv[2]
data = json.load(open(spec_path, encoding="utf-8"))
badges = data.get("badges", data)
rules = []
for badge in badges:
    for c in (badge.get("criteria") or []):
        if c.get("type") != "quizgrade":
            continue
        slug = (c.get("activityshortname") or "").strip()
        if not slug:
            continue
        if not re.fullmatch(r"[A-Za-z0-9_-]+", slug):
            raise SystemExit(f"Unsafe activityshortname: {slug!r}")
        pg = c.get("passinggrade", None)
        if pg is None:
            continue
        pg = float(pg)
        rules.append((slug, pg))
if not rules:
    print("")
    raise SystemExit(0)
merged = {}
for slug, pg in rules:
    merged[slug] = pg
stmts = []
for slug, pg in sorted(merged.items()):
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
)"

    if [[ -z "$sql" ]]; then
        return 1
    fi
    log_info "Applying per-quiz gradepass thresholds for ${course_shortname} from badges.json"
    remote_db_scalar "$sql" >/dev/null
    return 0
}

apply_badges() {
    local course_shortname="$1"
    local course_slug="$2"
    local spec_container="/content/courses/${course_slug}/badges.json"
    log_info "Applying badges for ${course_shortname} (${course_slug})"
    if ! remote_compose_exec moodle daemon "/opt/bitnami/php/bin/php /host-scripts/badge_cli.php --course='${course_shortname}' --spec='${spec_container}'"; then
        log_warning "Badge import failed for ${course_shortname} (${course_slug}). Check badges.json and referenced images."
        return 1
    fi
    return 0
}

badge_images_missing() {
    local slug="$1"
    local spec="content/courses/${slug}/badges.json"
    if [[ ! -f "$spec" ]]; then
        return 1
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        # Can't validate; assume missing to avoid failing the deployment.
        return 1
    fi
    python3 - "$spec" <<'PY'
import json, os, sys
spec = sys.argv[1]
root = os.path.dirname(spec)
data = json.load(open(spec, encoding="utf-8"))
badges = data.get("badges", data)
missing = []
for b in badges:
    img = b.get("image")
    if not img:
        continue
    path = img if img.startswith("/") else os.path.join(root, img)
    if not os.path.isfile(path):
        missing.append(img)
if missing:
    for m in missing:
        print(m)
    raise SystemExit(0)
raise SystemExit(1)
PY
}

verify_plugins_installed() {
    # Ensure the mounted plugin folders exist and Moodle has registered them in DB.
    local missing=0
    remote_compose_exec moodle daemon "test -f /opt/bitnami/moodle/blocks/xp/version.php" >/dev/null 2>&1 || missing=1
    remote_compose_exec moodle daemon "test -f /opt/bitnami/moodle/blocks/completion_progress/version.php" >/dev/null 2>&1 || missing=1
    if [[ "$missing" == "1" ]]; then
        log_error "Expected plugins not present inside container (blocks/xp or blocks/completion_progress)."
        return 1
    fi

    local xp
    xp="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_config_plugins WHERE plugin='block_xp' AND name='version';" | tr -d '[:space:]')"
    local cp
    cp="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_config_plugins WHERE plugin='block_completion_progress' AND name='version';" | tr -d '[:space:]')"

    if [[ "${xp:-0}" != "1" || "${cp:-0}" != "1" ]]; then
        log_warning "Plugins present on disk but not registered in DB yet; running upgrade again."
        run_moodle_upgrade
        xp="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_config_plugins WHERE plugin='block_xp' AND name='version';" | tr -d '[:space:]')"
        cp="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_config_plugins WHERE plugin='block_completion_progress' AND name='version';" | tr -d '[:space:]')"
    fi

    if [[ "${xp:-0}" != "1" ]]; then
        log_error "Level Up (block_xp) not registered in Moodle DB after upgrade."
        return 1
    fi
    if [[ "${cp:-0}" != "1" ]]; then
        log_error "Completion Progress (block_completion_progress) not registered in Moodle DB after upgrade."
        return 1
    fi
    return 0
}

apply_assign_rules() {
    local course_shortname="$1"
    local grademax="$2"
    local gradepass="$3"
    log_info "Applying assignment rules for ${course_shortname} (grademax=${grademax}, gradepass=${gradepass})"
    remote_compose_exec moodle daemon "export PATH=/opt/bitnami/php/bin:\$PATH; cd /opt/bitnami/moodle; php local/contentimport/cli/set_assign_rules.php --course-shortname='${course_shortname}' --grademax='${grademax}' --gradepass='${gradepass}' --force"
}

cleanup_duplicate_answers() {
    local sql="
DELETE a2 FROM mdl_question_answers a2
JOIN mdl_question_answers a1 ON a1.question = a2.question
WHERE a1.id <> a2.id
  AND a1.feedback <> ''
  AND a2.feedback = ''
  AND LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(a1.answer, ' ', ''), '€', ''), '.', ''), ',', ''), '-', ''), '‐', '')) =
      LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(a2.answer, ' ', ''), '€', ''), '.', ''), ',', ''), '-', ''), '‐', ''));
"
    log_info "Cleaning duplicate answers (feedback dedupe)"
    remote_db_scalar "$sql" >/dev/null
}

enable_self_enrol_all_courses() {
    # Enable self enrolment for all courses except site home (id=1).
    # Role id 5 is the default student role in Moodle.
    local sql="
SET @now := UNIX_TIMESTAMP();
INSERT INTO mdl_enrol (
  enrol,status,courseid,sortorder,name,enrolperiod,enrolstartdate,enrolenddate,
  expirynotify,expirythreshold,notifyall,password,cost,currency,roleid,
  customint1,customint2,customint3,customint4,customint5,customint6,customint7,customint8,
  customchar1,customchar2,customchar3,customdec1,customdec2,
  customtext1,customtext2,customtext3,customtext4,timecreated,timemodified
)
SELECT
  'self',0,c.id,
  (SELECT IFNULL(MAX(e2.sortorder),0)+1 FROM mdl_enrol e2 WHERE e2.courseid=c.id),
  NULL,0,0,0,0,86400,0,NULL,NULL,NULL,5,
  0,0,0,1,0,1,NULL,NULL,
  NULL,NULL,NULL,NULL,NULL,
  NULL,NULL,NULL,NULL,@now,@now
FROM mdl_course c
WHERE c.id <> 1
  AND NOT EXISTS (
    SELECT 1 FROM mdl_enrol e WHERE e.courseid=c.id AND e.enrol='self'
  );
UPDATE mdl_enrol e
JOIN mdl_course c ON c.id=e.courseid
SET e.status=0, e.timemodified=@now
WHERE c.id <> 1 AND e.enrol='self';
"
    log_info "Ensuring self-enrolment is enabled for all courses"
    remote_db_exec "$sql" >/dev/null
}

run_content_pipeline() {
    local force_rules="${DEPLOY_FORCE_RULES:-1}"
    local run_badges="${DEPLOY_BADGES:-1}"
    local run_cleanup="${DEPLOY_CLEAN_DUPLICATE_ANSWERS:-1}"

    mapfile -t manifests < <(find content/courses -maxdepth 2 -name manifest.json | sort)
    if [[ "${#manifests[@]}" -eq 0 ]]; then
        log_warning "No manifests found under content/courses; skipping import."
        return 0
    fi

    for manifest in "${manifests[@]}"; do
        local slug
        slug="$(basename "$(dirname "$manifest")")"
        local course_shortname
        course_shortname="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["course"]["shortname"])' "$manifest")"

        local set_completion
        set_completion="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("set_completion", "quiz,assign,book,page,forum,label"))' "$manifest")"
        local quiz_gradepass
        quiz_gradepass="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("quiz_gradepass", 2))' "$manifest")"
        local assign_grademax
        assign_grademax="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("assign_grademax", 10))' "$manifest")"
        local assign_gradepass
        assign_gradepass="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8")).get("import", {}).get("assign_gradepass", 2))' "$manifest")"

        local exists
        exists="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_course WHERE shortname='${course_shortname//\'/\'\'}';" | tr -d '[:space:]')"
        local import_args="--manifest=/content/courses/${slug}/manifest.json"
        if [[ "${exists:-0}" != "0" ]]; then
            # Preserve progress by updating in-place for existing courses.
            import_args="${import_args} --update"
        fi

        log_info "Importing course ${slug} (shortname=${course_shortname}, exists=${exists:-0})"
        if ! remote_compose_exec moodle daemon "/opt/bitnami/php/bin/php /opt/bitnami/moodle/local/contentimport/cli/import.php ${import_args}"; then
            # If first-time import partially created the course, retry as update.
            if [[ "${exists:-0}" == "0" ]]; then
                local exists_after
                exists_after="$(remote_db_scalar "SELECT COUNT(*) FROM mdl_course WHERE shortname='${course_shortname//\'/\'\'}';" | tr -d '[:space:]')"
                if [[ "${exists_after:-0}" != "0" ]]; then
                    log_warning "Initial import failed but course now exists; retrying with --update to preserve consistency."
                    remote_compose_exec moodle daemon "/opt/bitnami/php/bin/php /opt/bitnami/moodle/local/contentimport/cli/import.php --manifest=/content/courses/${slug}/manifest.json --update"
                else
                    log_error "Import failed and course was not created. Aborting."
                    return 1
                fi
            else
                log_error "Import failed for existing course. Aborting."
                return 1
            fi
        fi

        # Enforce completion rules + grading thresholds as defined by manifest.
        apply_completion_rules_sql "$course_shortname" "$set_completion" "$force_rules"

        # Quiz gradepass: prefer per-quiz thresholds from badges.json when badges are enabled.
        if [[ "$run_badges" == "1" && -f "content/courses/${slug}/badges.json" ]]; then
            apply_quiz_gradepass_from_badges "$course_shortname" "content/courses/${slug}/badges.json" || \
                apply_uniform_quiz_gradepass "$course_shortname" "$quiz_gradepass"
            if missing_imgs="$(badge_images_missing "$slug")"; then
                log_warning "Skipping badge creation for ${course_shortname} (${slug}): missing images referenced by badges.json"
                echo "$missing_imgs" | sed 's/^/  missing: /'
            else
                apply_badges "$course_shortname" "$slug" || true
            fi
        else
            apply_uniform_quiz_gradepass "$course_shortname" "$quiz_gradepass"
        fi

        if [[ ",${set_completion}," == *",assign,"* ]]; then
            apply_assign_rules "$course_shortname" "$assign_grademax" "$assign_gradepass"
        fi

        if [[ "$run_cleanup" == "1" ]]; then
            cleanup_duplicate_answers
        fi
    done
}

# Check deployment status
check_deployment() {
    log_info "Checking deployment status..."

    # Wait a moment for services to start
    sleep 10

    # Check if services are running (on NAS)
    ssh "${SSH_OPTS[@]}" ${QNAP_USER}@${QNAP_IP} "cd '${QNAP_PROJECT_DIR}' && '${QNAP_DOCKER_BIN}' compose --env-file .env.qnap -f '${DOCKER_COMPOSE_FILE}' ps"

    # Test Moodle from the local machine
    local qnap_moodle_host="${QNAP_MOODLE_HOST:-$QNAP_IP}"
    local target_port="${MOODLE_HTTP_PORT:-8088}"
    local url="http://${qnap_moodle_host}:${target_port}/login/index.php"
    if curl -fsS "$url" >/dev/null; then
        log_success "Moodle is responding at ${url}"
    else
        log_warning "Moodle health check failed at ${url} (it may still be starting)"
    fi
}

# Post-deploy actions:
# - wait for install to complete (first run may require web installer)
# - run upgrade
# - import/update courses and enforce rules/badges
post_deploy() {
    local run_upgrade="${DEPLOY_RUN_UPGRADE:-1}"
    local run_import="${DEPLOY_RUN_IMPORT:-1}"

    log_info "Waiting for Moodle installation to be complete..."
    if ! wait_for_moodle_installed; then
        log_warning "Moodle is not installed yet (web installer likely still running)."
        log_warning "Finish the web installer, then rerun: make deploy"
        return 0
    fi
    log_success "Moodle reports installed"

    if [[ "$run_upgrade" == "1" ]]; then
        run_moodle_upgrade
    fi
    verify_plugins_installed
    # Helpful for newly installed plugins / UI changes.
    remote_compose_exec moodle daemon "export PATH=/opt/bitnami/php/bin:\$PATH; cd /opt/bitnami/moodle; php admin/cli/purge_caches.php" >/dev/null 2>&1 || true

    if [[ "$run_import" == "1" ]]; then
        run_content_pipeline
    fi

    if [[ "${DEPLOY_ENABLE_SELF_ENROL:-1}" == "1" ]]; then
        enable_self_enrol_all_courses
    fi
}

# Show access information
show_access_info() {
    log_success "Moodle stack is now running on your QNAP!"
    echo ""
    echo "Access URLs:"
    echo "  Moodle: http://${QNAP_IP}:${MOODLE_HTTP_PORT:-8088}"
    echo ""
    echo "To check logs:"
    echo "  ssh ${QNAP_USER}@${QNAP_IP}"
    echo "  cd ${QNAP_PROJECT_DIR}"
    echo "  ${QNAP_DOCKER_BIN} compose --env-file .env.qnap -f ${DOCKER_COMPOSE_FILE} logs -f"
    echo ""
    echo "To restart services:"
    echo "  ${QNAP_DOCKER_BIN} compose --env-file .env.qnap -f ${DOCKER_COMPOSE_FILE} restart"
    echo ""
    echo "To stop services:"
    echo "  ${QNAP_DOCKER_BIN} compose --env-file .env.qnap -f ${DOCKER_COMPOSE_FILE} down"
}

# Test connectivity first
test_connectivity() {
    log_info "Running connectivity tests..."

    if [[ -f "./scripts/test/test-qnap-connectivity.sh" ]]; then
        if ./scripts/test/test-qnap-connectivity.sh; then
            log_success "All connectivity tests passed!"
        else
            log_error "Connectivity tests failed. Please resolve the issues above before proceeding."
            exit 1
        fi
    else
        log_warning "Connectivity test script not found. Proceeding without tests..."
        log_info "You can run connectivity tests separately with: ./scripts/test/test-qnap-connectivity.sh"
    fi
}

# Main deployment process
main() {
    echo "🚀 QNAP Deployment Script (Moodle)"
    echo "===================================="

    # Load configuration first
    load_config
    echo ""

    # Always test connectivity first
    test_connectivity
    echo ""

    check_prerequisites
    setup_ssh_access
    prepare_qnap
    deploy_to_qnap
    check_deployment
    post_deploy
    show_access_info

    log_success "Deployment completed successfully!"
    log_info "Your Moodle stack is now running on QNAP at ${QNAP_IP}"
}

# Run main function
main "$@"
