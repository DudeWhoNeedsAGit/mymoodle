#!/usr/bin/env bash
set -euo pipefail

if [[ -f ".env" ]]; then
  set -a
  source .env
  set +a
fi

DBPASS=${DB_ROOT_PASSWORD:-${MARIADB_ROOT_PASSWORD:-}}
DBNAME=${MARIADB_DATABASE:-moodle}

SQL=$(cat <<'SQL'
DELETE a2 FROM mdl_question_answers a2
JOIN mdl_question_answers a1 ON a1.question = a2.question
WHERE a1.id <> a2.id
  AND a1.feedback <> ''
  AND a2.feedback = ''
  AND LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(a1.answer, ' ', ''), '€', ''), '.', ''), ',', ''), '-', ''), '‐', '')) =
      LOWER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(a2.answer, ' ', ''), '€', ''), '.', ''), ',', ''), '-', ''), '‐', ''));
SQL
)

echo "Cleaning duplicate answers where feedback already exists"
docker compose --env-file .env exec db bash -lc \
  "mariadb -uroot -p\"$DBPASS\" -D \"$DBNAME\" -e \"$SQL\""
