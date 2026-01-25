# Completion + Grading Automation (SQL-backed)

This repo aims to make **activity completion** + **passing grades** reproducible after import.
We do this with small SQL/CLI helpers because Moodle stores these rules across multiple tables.

Terminology:
- **Course slug**: folder name under `content/courses/<slug>/` (e.g. `mathe6`)
- **Course shortname**: Moodle course shortname in `manifest.json` (e.g. `M6`)  
  Most SQL updates use `mdl_course.shortname`, not the slug.

## Policy (defaults we want)

Course-wide:
- `mdl_course.enablecompletion = 1` (completion tracking enabled for the course)

Per activity (module type):
- `quiz` (graded):
  - Completion: "Receive a grade" + "Passing grade"
    - `mdl_course_modules.completion = 2`
    - `mdl_course_modules.completionpassgrade = 1`
    - `mdl_course_modules.completiongradeitemnumber = 0`
    - `mdl_course_modules.completionview = 0`
  - Gradebook pass threshold:
    - `mdl_grade_items.gradepass = 2.00` (default in this repo)
- `assign` (graded):
  - Must be **graded** (`mdl_assign.grade > 0`) or Moodle will not create a grade item.
  - Completion: "Receive a grade" + "Passing grade" (same flags as quiz)
  - Gradebook:
    - `mdl_grade_items.grademax = 10`
    - `mdl_grade_items.gradepass = 2.00`
- `book`, `page`, `forum`, `label` (ungraded content):
  - Completion: "View the activity"
    - `mdl_course_modules.completion = 2`
    - `mdl_course_modules.completionview = 1`
    - `mdl_course_modules.completionpassgrade = 0`

Notes:
- A "passing grade" completion rule **only works** if the module has a grade item in
  `mdl_grade_items` (quiz has one; assignment only has one if `mdl_assign.grade > 0`).
- The value `2` in `mdl_course_modules.completion` means "manual completion rules enabled"
  (i.e., it's not `0`).

## Helpers (how to apply)

After importing a course, run these helpers against the course shortname.

### 1) Completion rules (viewed vs passing grade)

Script: `scripts/set_completion_rules.sh`

Examples:

```bash
# Quizzes only: completion requires passing grade.
./scripts/set_completion_rules.sh COURSE=M6 MODULES=quiz FORCE=1

# Set viewed-completion for content modules too.
./scripts/set_completion_rules.sh COURSE=M6 MODULES=book,page,forum,label FORCE=1

# Do everything in one go (quiz+content+assign completion flags).
./scripts/set_completion_rules.sh COURSE=M6 MODULES=quiz,assign,book,page,forum,label FORCE=1
```

`FORCE=1` overwrites existing completion flags. Without it, only modules with `completion=0`
are changed.

### 2) Quiz passing grade (gradebook)

Script: `scripts/set_quiz_gradepass.sh`

```bash
./scripts/set_quiz_gradepass.sh COURSE=M6 GRADEPASS=2 FORCE=1
```

### 3) Assignment grading + passing grade + completion

Why this needs a Moodle CLI (not pure SQL):
- If an assignment is created with `grade=0`, Moodle treats it as "ungraded" and
  **does not create** a grade item. Setting `mdl_grade_items` rows directly is brittle.

CLI: `plugins/local/contentimport/cli/set_assign_rules.php`

```bash
docker compose --env-file .env exec -T -u daemon moodle bash -lc \
  'export PATH=/opt/bitnami/php/bin:$PATH; cd /opt/bitnami/moodle; \
   php local/contentimport/cli/set_assign_rules.php --course-shortname=M6 --grademax=10 --gradepass=2 --force'
```

This:
- sets `mdl_assign.grade` to `grademax` (default 10)
- calls Moodle core `assign_grade_item_update()` to create/update grade items
- sets `gradepass`
- sets `mdl_course_modules` completion flags to "passing grade"

## SQL verification queries

Replace `M6` with your course shortname.

### A) Course completion enabled?

```sql
SELECT id, shortname, enablecompletion, completionnotify
FROM mdl_course
WHERE shortname = 'M6';
```

### B) List completion flags for a course (by section + module)

```sql
SELECT
  cs.section AS sectionnum,
  cm.id AS cmid,
  m.name AS module,
  cm.instance,
  cm.completion,
  cm.completionview,
  cm.completionpassgrade,
  cm.completiongradeitemnumber
FROM mdl_course_modules cm
JOIN mdl_modules m ON m.id = cm.module
JOIN mdl_course_sections cs ON cs.id = cm.section
JOIN mdl_course c ON c.id = cm.course
WHERE c.shortname = 'M6'
ORDER BY cs.section, m.name, cm.id;
```

### C) Compare two quizzes (completion flags)

```sql
SELECT
  cm.id AS cmid,
  cs.section AS sectionnum,
  q.id AS quizid,
  q.name,
  cm.completion,
  cm.completionview,
  cm.completionpassgrade,
  cm.completiongradeitemnumber
FROM mdl_course_modules cm
JOIN mdl_modules m ON m.id = cm.module
JOIN mdl_course_sections cs ON cs.id = cm.section
JOIN mdl_quiz q ON q.id = cm.instance
WHERE cm.course = (SELECT id FROM mdl_course WHERE shortname = 'M6')
  AND m.name = 'quiz'
  AND cm.instance IN (2124, 2127);
```

### D) Quiz gradepass (gradebook)

```sql
SELECT gi.iteminstance AS quizid, gi.itemname, gi.grademax, gi.gradepass
FROM mdl_grade_items gi
WHERE gi.courseid = (SELECT id FROM mdl_course WHERE shortname = 'M6')
  AND gi.itemmodule = 'quiz'
ORDER BY gi.iteminstance;
```

### E) Assignment completion + gradepass

```sql
SELECT
  cs.section AS sectionnum,
  cm.id AS cmid,
  a.id AS assignid,
  a.name,
  a.grade AS grademax_assign,
  cm.completion,
  cm.completionpassgrade,
  gi.grademax AS grademax_gradebook,
  gi.gradepass
FROM mdl_course_modules cm
JOIN mdl_modules m ON m.id = cm.module
JOIN mdl_course_sections cs ON cs.id = cm.section
JOIN mdl_assign a ON a.id = cm.instance
LEFT JOIN mdl_grade_items gi
  ON gi.courseid = cm.course AND gi.itemmodule = 'assign' AND gi.iteminstance = a.id
WHERE cm.course = (SELECT id FROM mdl_course WHERE shortname = 'M6')
  AND m.name = 'assign'
ORDER BY cs.section, cm.id;
```

## Import integration (env vars)

`scripts/import_content.sh` supports post-import helpers via env vars:
- `SET_COMPLETION=<comma list>`: e.g. `quiz,book,page,forum,assign`
- `QUIZ_GRADEPASS=<n>`: default `2`
- `ASSIGN_GRADEMAX=<n>`: default `10`
- `ASSIGN_GRADEPASS=<n>`: default `2`
- `CLEAN_DUPLICATE_ANSWERS=1`: runs `scripts/cleanup_quiz_answers.sh`

Defaults come from the per-course `manifest.json` `import` block when present, otherwise
repo defaults are used (see `docs/content-import.md`).
