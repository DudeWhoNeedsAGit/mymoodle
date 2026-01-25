# Local Moodle (Bitnami + Docker + moosh)

Minimalistisches, reproduzierbares **lokales Moodle-Setup** für Lerninhalte  
(z. B. Schule / Homeschooling), mit Fokus auf **CLI, SQL und moosh**.

Kein UI-Geklicke, keine Wizard-Hölle, alles nachvollziehbar.

---

## Architektur

```text
Host
└── docker compose
    ├── moodle (bitnamilegacy/moodle)
    │   ├── /bitnami/moodle        ← Moodle App (relevant)
    │   ├── /bitnami/moodledata    ← Daten, Cache, Files
    │   └── moosh                  ← CLI Management
    └── mariadb
Wichtig:
Das effektiv genutzte Moodle-Root ist:

bash
Copy code
/bitnami/moodle
(/opt/bitnami/moodle kann existieren, ist hier aber nicht maßgeblich.)

Voraussetzungen
Docker

Docker Compose v2

bash

curl

Browser

Getestet unter WSL2 / Linux

Starten
bash
Copy code
docker compose --env-file .env up -d

Hinweis (Plugins als Submodule):
Dieses Repo nutzt Git Submodules fuer `plugins/blocks/xp` und `plugins/blocks/completion_progress`.
Nach einem frischen Clone bitte ausfuehren:

```bash
git submodule update --init --recursive
```
Moodle ist anschließend erreichbar unter:

arduino
Copy code
http://localhost:8088
Admin Login
Admin-Zugangsdaten kommen aus der .env:

env
Copy code
MOODLE_ADMIN_USER=admin
MOODLE_ADMIN_PASSWORD=admin123!

### MariaDB Access (host)
We now expose MariaDB on port `3306` so you can connect directly from your host/vaulted virtualenv. Restart the stack after pulling this change (`docker compose down && docker compose --env-file .env up -d`) to ensure the port binding is active.

Use the standard MariaDB client (matching the `.env` credentials) to inspect or execute SQL without entering the Moodle container:

```bash
mysql -h 127.0.0.1 -P 3306 -u ${DB_USER} -p${DB_PASSWORD} ${DB_NAME}
```

If you need root access:

```bash
mysql -h 127.0.0.1 -P 3306 -u root -p${DB_ROOT_PASSWORD} ${DB_NAME}
```

Keep the exposed port firewalled if your host is reachable from untrusted networks.
Kritische Konfiguration: wwwroot
Um Redirect-Loops und „weiße Seiten“ zu vermeiden, ist wwwroot hart gesetzt.

/bitnami/moodle/config.php
php
Copy code
$CFG->wwwroot = 'http://localhost:8088';
Kein dynamisches HTTP_HOST, kein HTTPS-Autodetect.

CLI-Grundregel
Alle administrativen Aufgaben erfolgen über moosh
(bei Moodle ≥ 5.x zwingend).

Cache leeren (wichtig nach Sprachpaketen/Plugins)
```bash
make purge
```

CLI immer als User daemon ausführen:

bash
Copy code
docker compose exec -u daemon moodle bash
cd /bitnami/moodle
Kurs aus MBZ importieren
Neuer Kurs (in Kategorie 1)
bash
Copy code
moosh -n course-restore /imports/sicherung-wadi_56.mbz 1
In bestehenden Kurs importieren
bash
Copy code
php admin/cli/restore_backup.php \
  --file=/imports/sicherung-wadi_56.mbz \
  --courseid=4
Schüler-User anlegen
bash
Copy code
moosh -n user-create \
  --password="pw" \
  --email="schuelerin@example.local" \
  --firstname="name" \
  --lastname="lastname" \
  username
User-ID prüfen (optional, SQL):

sql
Copy code
SELECT id, username FROM mdl_user WHERE username='username';
Schüler in Kurs einschreiben
Einfacher, stabiler Weg (Default-Rolle = student):

bash
Copy code
moosh -n course-enrol 4 username
In dieser moosh-Version gilt:

Copy code
course-enrol COURSEID USERNAME
Die Rolle ist optional; Default ist student.

Verifikation
moosh
bash
Copy code
moosh -n user-course-list username
SQL (authoritativ)
sql
Copy code
SELECT u.username, c.fullname, r.shortname
FROM mdl_user u
JOIN mdl_user_enrolments ue ON ue.userid=u.id
JOIN mdl_enrol e ON e.id=ue.enrolid
JOIN mdl_course c ON c.id=e.courseid
JOIN mdl_context ctx ON ctx.instanceid=c.id AND ctx.contextlevel=50
JOIN mdl_role_assignments ra ON ra.userid=u.id AND ra.contextid=ctx.id
JOIN mdl_role r ON r.id=ra.roleid
WHERE u.username='username';
Erwartet:

nginx
Copy code
username | student | WaDi 5/6_2
Typische Stolperfallen
Problem	Ursache	Lösung
Weißer Screen	falsches wwwroot	hart auf localhost:8088
Redirect auf localhost	Bitnami Default	config.php fix
create_user.php fehlt	Moodle ≥ 5	moosh benutzen
moosh „Invalid user“	Argument-Reihenfolge	course-enrol COURSE USER
MARIADB_* not set	docker compose .env	harmlos / optional ergänzen

FAQ
Q: Kurs wurde restauriert, aber Nutzer koennen sich nicht selbst einschreiben.
A: Im Kurs unter Participants -> Enrollment methods die Methode "Self enrolment"
   hinzufuegen (oder aktivieren). Global ist das Plugin aktiv, es braucht aber
   pro Kurs eine Einschreibemethode.

Skripte (Wartung / API)
- scripts/moodle_api_client.sh: REST-API Wrapper (Token aus .env: MOODLE_API_TOKEN / API_TOKEN / MOODLE_WS_TOKEN)
- scripts/enable_self_enrol.sh: Self-Enrol fuer Kurse aktivieren oder nachziehen
- scripts/fix_course_html.sh: HTML-Entities in Section/Label-Inhalten decodieren
- scripts/rename_course.sh: Kursnamen/Shortname/Optional Summary setzen
- scripts/delete_courses_by_pattern.sh: Kurse per Pattern loeschen (Default: Dry-Run)
- scripts/grant_webservice_rest_use.sh: webservice/rest:use fuer Rolle vergeben
- scripts/import_content.sh: Markdown/JSON Import via lokalem Plugin

QNAP Deployment
--------------
Deploy your local Moodle stack to a QNAP NAS with the provided helpers:

1. Configure the NAS connection (in `.env` or `.qnap-deploy.env`):
   ```
   export QNAP_IP='nas.local'
   export QNAP_USER='admin'
   ```
2. Run the connectivity checks + deployment helper:
   ```
   make deploy
   ```
   This runs `scripts/test/test-qnap-connectivity.sh` (if executable) before invoking `scripts/deploy/deploy-to-qnap.sh`.
3. The deployment script syncs this repo to `QNAP_PROJECT_DIR` and starts the stack using `docker-compose.qnap.yml`.
   It also generates a NAS-specific env file `${QNAP_PROJECT_DIR}/.env.qnap` with:
   - `MOODLE_HOST` defaulting to `QNAP_IP`
   - `CFG_WWWROOT` defaulting to `http://<host>:<MOODLE_HTTP_PORT>`

Optional: MariaDB backups on QNAP
```
ssh admin@<qnap-ip>
cd /share/CACHEDEV1_DATA/mymoodle
ENV_FILE=.env.qnap COMPOSE_FILE=docker-compose.qnap.yml ./scripts/db/backup-database.sh
./scripts/db/setup-backup-cron.sh
```

Refer to the scripts for additional options (SSH keys, `.qnap-deploy.env`, restore helpers, etc.).

Content Import (Markdown + JSON)
Jeder Kurs hat ein eigenes Manifest unter `content/courses/<slug>/manifest.json`.
`make content-import` importiert alle Kurse und ueberschreibt bestehende Kurse
mit gleichem Shortname (OVERWRITE=1).

Mehr Details: `docs/content-import.md`
Completion/Grading Regeln + SQL Queries: `docs/completion-grading.md`

Import ausfuehren:
```bash
make content-import
```

Optional:
```bash
MANIFEST=/content/courses/ki6-8/manifest.json CATEGORY_ID=1 DRY_RUN=1 ./scripts/import_content.sh
MANIFEST=/content/courses/inf6-8/manifest.json ./scripts/import_content.sh
OVERWRITE=1 ./scripts/import_content.sh
UPDATE=1 ./scripts/import_content.sh
```

Quiz Generator (Mathe 6)
Generiert pro Lektion ein Quiz mit Fragen (JSON -> GIFT -> Moodle Quiz via Importer)
und traegt die Quiz-Activities im Manifest ein.

```bash
# 12 Fragen pro Quiz, reproduzierbar
scripts/generate_mathe6_quizzes.py --count 12 --seed 42
```

SymPy Generator (Mathe 6)
Erzeugt Quizze fuer A1-A14 und B1-B4 mit SymPy (B5-B10 fallen auf Legacy zurueck).
Nutzt die gleiche Ausgabe- und Manifest-Logik wie der Legacy-Generator.

```bash
python scripts/generate_mathe6_quizzes_sympy.py --count 24 --seed 42
```

Optional mit Schwierigkeitsmix (easy,normal,hard):
```bash
python scripts/generate_mathe6_quizzes_sympy.py --count 24 --seed 42 --mix 20,50,30
```
Die Fragen werden mit `difficulty` getaggt.

Ergebnis:
- `content/courses/mathe6/quizzes/quiz-XX/intro.md`
- `content/courses/mathe6/quizzes/quiz-XX/questions.json`
- Updates in `content/courses/mathe6/manifest.json` (sections.activities + quizzes)

Hinweis: Inhalte unter `content/courses/mathe6/books/lektion-25/` oder
`sections/25-llm-quizsammlung.md` werden vom Generator nicht verändert;
dort liegen deine manuellen oder LLM-generierten Fragen.

Gift-Linter für manuelle Quizzes
```bash
scripts/check_gift_files.py [--fix]
```
Die Datei prüft, ob jede Frage mit einem `::Name::` beginnt und
zwischen Fragen eine Leerzeile steht; ein Fehlercode signalisiert
Files, die vor einer Moodle-Importrunde korrigiert werden sollten.
Mit `--fix` fügt das Skript automatisch fehlende Leerzeilen ein.

Quiz Writing (Inline)
Inline-Quizze kommen aus `[Quiz]`-Bloecken in den Section-Dateien.
Zusatz: Quiz-Fragen in Book-Chaptern werden erkannt und zur Section-Quiz-Liste hinzugefuegt.

Format:
```
[Quiz]
- MC: Frage?
  A) Option 1
  B) Option 2
  Richtige Antwort: B
- Gap-Fill: Satz mit ____ . (Antwort: Wort)
- Short Answer: Frage? (Antwort: Musterantwort)
```

Kurs-Zusammenfassungstool
`scripts/course_summary.py` liest Manifest, Sectiontext, Buchkapitel sowie Quiz intro + Fragen und schreibt eine einzige Markdown-Ausgabe – ideal zum Kopieren/Teilen.
```bash
python3 scripts/course_summary.py --manifest=content/courses/ki6-8/manifest.json --output=ki6-8-summary.md
```

Hinweis: Das lokale Plugin wird via Volume gemountet:
`./plugins/local/contentimport -> /opt/bitnami/moodle/local/contentimport`.
Nach Aenderungen einmal `php admin/cli/upgrade.php --non-interactive` laufen lassen.

Moodle Core lokal spiegeln
```bash
make sync-moodle-src
```
Legt eine Kopie unter `./moodle_src/moodle` an (nur zur schnellen Referenz, nicht versionieren).

Philosophie
CLI-first

SQL als Wahrheit

reproduzierbar

minimal

moosh statt Moodle-Internals

kein unnötiges UI

Dieses Setup ist bewusst lokal und nicht für Multi-Tenant, SSO oder Cloud gedacht.

Sinnvolle Erweiterungen
Eltern-Account (teacher, read-only)

Kurs-Reset per Script

Mehrere Schüler per CSV + moosh

Fortschritts-Reports (SQL Views)

Minimales Makefile (user-add, enrol, restore)

Copy code
