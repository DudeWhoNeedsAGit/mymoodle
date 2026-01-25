## Badge automation specification

### Overview
- The importer currently handles course structure and modules but does not touch badge metadata/completion tracking or badge issuance.
- We will extend import with a badge automation helper using Moodle’s badge API. It creates badges, criteria and optionally issues them when the configured requirements are satisfied.
- Authors declare badges in `content/courses/<slug>/badges.json`. Each badge specification lists criteria (course completion or quiz grade) plus metadata (image/description/autoissue).
- The import pipeline triggers the helper via `BADGES=1` so badges are created immediately after course content import, in the same run as completion rules (`SET_COMPLETION`).
- **Agent prompt (max 2 sentences)**: Read this spec before touching code. Then build `scripts/apply_badges.sh` and `scripts/badge_cli.php` to map the JSON schema to Moodle badge APIs and wire `scripts/import_content.sh` so `BADGES=1` triggers the helper, keeping badge creation in sync with completion settings.

### Badge JSON schema
- `name`: Human-friendly badge name (required).  
- `shortname`: Unique shortname within Moodle (required).  
- `description`: Descriptive text (required).  
- `image`: Relative path under the course repo (optional, importer uploads).  
- `criteria`: Array of objects:  
  - `type`: `coursecompletion` or `quizgrade`.  
  - `activityshortname` (for `quizgrade`).  
  - `passinggrade` (percentage or grade value).  
- `autoissue`: `true`/`false`.  
- `active`: `true`/`false` (whether badge is active immediately).

### CLI helper
- `scripts/apply_badges.sh` reads the spec file, copies referenced images to Moodle’s file storage (via the importer), and runs `php scripts/badge_cli.php --course <shortname> --spec badges.json`.
- `badge_cli.php` boots Moodle by including `/config.php`, loads the target course ID, and uses `badge::create_badge`/`award_criteria::build` to create/update records:
  * `mdl_badge`: name, shortname, description, issuer, status.
  * `mdl_badge_criteria`: each criterion row with `criteriatype`, `method`, `badgeid`.
  * `mdl_badge_criteria_param`: e.g., `course_<id>` or `module_<id>` for the associated quiz/course.
- Badge images are handled through Moodle’s file API; the helper saves them in the badge context and updates the badge’s `imagehash`.
- The helper triggers Moodle events (`badge_created`, `badge_criteria_created`), which keep the UI consistent and send notifications if `autoissue` is true.

### Import workflow
1. Run `MANIFEST=... ./scripts/import_content.sh` as before (creates sections/books/activities).  
2. If `BADGES=1`, run `scripts/apply_badges.sh` with the course slug after import.  
3. If `SET_COMPLETION` is set, run the completion helper (already implemented).  
4. Log badge creation success/failure to STDOUT for visibility.
5. Optionally set `CLEAN_DUPLICATE_ANSWERS=1` after import to remove the extra answer rows that qformat may have created when feedback hints were appended to the answer text.

- ### Database verification & diagram
  - **Course modules/completion**: query `mdl_course_modules` joined to `mdl_modules` and `mdl_course` to ensure `completion=2` and `completionpassgrade=1`. e.g.,
    ```sql
    SELECT cm.id, m.name, cm.completion, cm.completionpassgrade
    FROM mdl_course_modules cm
    JOIN mdl_modules m ON m.id = cm.module
    JOIN mdl_course c ON c.id = cm.course
  WHERE c.shortname = :shortname AND m.name = 'quiz';
  ```
 - **Viewed-resource tracking**: confirm non-quiz modules such as books/forums/pages are set to view completion. Use:
   ```sql
   SELECT cm.id, m.name, cm.completion, cm.completionview, cm.section
   FROM mdl_course_modules cm
   JOIN mdl_modules m ON m.id = cm.module
   JOIN mdl_course c ON c.id = cm.course
   WHERE c.shortname = :shortname
     AND m.name IN ('book','forum','assign','page','label')
     AND cm.section = :section;
   ```
  - **Badges**: verify `mdl_badge`, `mdl_badge_criteria`, and `mdl_badge_criteria_param` for the new badge. Example query:
    ```sql
    SELECT b.id, b.name, b.status
    FROM mdl_badge b
    WHERE b.courseid = :courseid;
    ```
  - **Criteria detail**:
    ```sql
    SELECT bc.criteriatype, bcp.name, bcp.value
    FROM mdl_badge_criteria bc
    JOIN mdl_badge_criteria_param bcp ON bcp.critid = bc.id
    WHERE bc.badgeid = :badgeid;
    ```
  - Diagram notes:  
    `mdl_course` —(has)→ `mdl_course_modules` —(links to)→ `mdl_modules`; `mdl_badge` —(created for)→ `mdl_course`; `mdl_badge_criteria` attach to `mdl_badge`; `mdl_badge_criteria_param` store course/module IDs; `mdl_badge_criteria_met` tracks issuance.

### Gaps to research
- How to upload badge icons programmatically and link to the badge (file storage integration).  
- Evaluate `block_xp` tables (`mdl_block_xp_*`) if we need automatic badges tied to XP levels.  
- Determine whether badge issuance should use event-based triggers vs. manual issuance script.  
- Confirm `course_completion` is recalculated after import so completion criteria evaluate (maybe call `course_completion_refresh_state` via CLI).  
- Ensure `BADGES=1` runs cleanly on CI—`scripts/cleanup_quiz_answers.sh` should probably be part of every import when `SET_COMPLETION` is on to keep the MC options tidy.  

### Future extension
- Support manual badge issuance or XP-tier badges via Level Up config.  
- Potentially add `badges.json` schema validation and more criterion types (e.g., `activitycompletion`).
