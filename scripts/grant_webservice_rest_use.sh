#!/usr/bin/env bash
set -euo pipefail

COMPOSE=(docker compose --env-file .env)
DB_SVC=db
ROLE="${ROLE:-manager}"

usage() {
  cat <<'EOF'
Usage:
  ROLE=manager scripts/grant_webservice_rest_use.sh

Grants webservice/rest:use to the given role at system context.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if ! "${COMPOSE[@]}" ps --status running --services | grep -qx "${DB_SVC}"; then
  echo "[!] Service '${DB_SVC}' not running. Start with: make up"
  exit 1
fi

"${COMPOSE[@]}" exec -T "${DB_SVC}" bash -lc \
  "mariadb -uroot -p\"\\$MARIADB_ROOT_PASSWORD\" -D \"\\$MARIADB_DATABASE\" <<\"SQL\"
set @roleid := (select id from mdl_role where shortname='${ROLE}' limit 1);
set @contextid := (select id from mdl_context where contextlevel=10 and instanceid=0 limit 1);
set @adminid := (select id from mdl_user where username='admin' limit 1);
delete from mdl_role_capabilities where roleid=@roleid and capability='webservice/rest:use' and contextid=@contextid;
insert into mdl_role_capabilities (contextid, roleid, capability, permission, timemodified, modifierid)
values (@contextid, @roleid, 'webservice/rest:use', 1, UNIX_TIMESTAMP(), @adminid);
SQL"

echo "[+] Granted webservice/rest:use to role ${ROLE}"
