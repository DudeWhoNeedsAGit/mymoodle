# Mathe 6: Badges As Anchor For Real-Money Rewards (Spec)

## Goal
Use Moodle course badges in `Mathe 6. Klasse` (`shortname: M6`) as an objective, audit-able "anchor" for a small real-money reward system for kids (age ~10–12).

This keeps the *tracking* inside Moodle (badges/criteria/issuance) and keeps the *payment policy* outside Moodle (parent-managed, capped, adjustable).

## Non-goals
- No Moodle core edits.
- No automatic money payout inside Moodle (no finance logic in PHP).

## Prerequisites (Platform)
- Badge automation helper is available:
  - Wrapper: `scripts/apply_badges.sh`
  - CLI: `scripts/badge_cli.php`
  - Import hook: `BADGES=1 ./scripts/import_content.sh`
- Quiz slugs are written to module `idnumber` by the importer so criteria can target quizzes by slug.
  - Implementation: `plugins/local/contentimport/classes/activity/quiz.php` sets `idnumber = quizdef.slug`

## Badge Design Principles (Evidence-Informed)
- Reward consistency + completion first; add mastery thresholds gradually.
- Keep badge set understandable: fewer, meaningful tiers beats many tiny badges.
- Use badges as milestones, not as a replacement for feedback and autonomy.

## Badge Taxonomy For M6

### Tier 1: Lesson Completion Badges (per Lektion)
One badge per lesson, earned by passing the "main" quiz for that lesson (typically `quiz-main-XX` in `content/courses/mathe6/manifest.json`).

- Name: `Mathe 6 – Lektion XX bestanden`
- Shortname convention: `M6_LXX_PASS`
- Criteria: `quizgrade` (implemented as activity completion for the quiz module)
- Active: `true`
- Autoissue: `true`

Notes:
- This tier is the primary "anchor" for payments: simple, frequent reinforcement, easy to explain.

### Tier 2: Unit/Chapter Badges (optional)
Group multiple lessons (e.g., A1–A4, B1–B4) into a single badge to reduce badge spam and emphasize persistence.

- Name: `Mathe 6 – Block A abgeschlossen`
- Shortname: `M6_BLOCK_A`
- Criteria: multiple lesson badges OR multiple quiz completions (depending on what criteria types we support next).

### Tier 3: Course Mastery Badge ("Math Wizard")
A single high-salience badge for course-level completion.

- Name: `Mathe 6 – Math Wizard`
- Shortname: `M6_MATH_WIZARD`
- Criteria: `coursecompletion`
- Active: `true`
- Autoissue: `true`

This is the "big goal" badge that can trigger a larger one-time reward.

## Criteria Mapping (How JSON Maps To Moodle)

### `coursecompletion`
Use the built-in course completion criterion:
```json
{ "type": "coursecompletion" }
```

### `quizgrade` (recommended implementation for now)
Implement `quizgrade` as:
1) **Quiz completion requires passing grade** (Moodle activity completion).
2) Badge criterion uses **activity completion** for the quiz module.

Why: Moodle core badges do not natively store a "grade >= X%" rule for a specific quiz in a simple param, but activity completion can be configured to require a passing grade. Badge activity criteria then follow the completion state.

Spec shape:
```json
{
  "type": "quizgrade",
  "activityshortname": "quiz-main-14",
  "passinggrade": 80
}
```

Operational meaning:
- `activityshortname` targets the quiz via its module `idnumber` (set to the quiz slug by the importer).
- `passinggrade` is treated as the intended "grade to pass" threshold, and must be enforced by quiz completion settings.

Implementation tasks (to make `passinggrade` real):
1) Ensure quizzes have completion enabled and set to require pass grade:
   - Run after import:
     - `SET_COMPLETION=quiz ./scripts/import_content.sh`
2) Ensure each quiz has a **grade to pass** set to match `passinggrade`:
   - Option A (manual in UI): Quiz → Settings → Grade → Grade to pass.
   - Option B (automation next): add a helper to set gradebook `grade_items.gradepass` for quizzes based on `badges.json`.

## Proposed `badges.json` For M6 (Skeleton)
Location:
- `content/courses/mathe6/badges.json`

Example for two lessons + course badge:
```json
{
  "badges": [
    {
      "name": "Mathe 6 – Lektion 14 bestanden",
      "shortname": "M6_L14_PASS",
      "description": "Du hast die Lektion 14 bestanden (Quiz bestanden).",
      "image": "badges/m6_l14.png",
      "criteria": [
        { "type": "quizgrade", "activityshortname": "quiz-main-14", "passinggrade": 80 }
      ],
      "autoissue": true,
      "active": true
    },
    {
      "name": "Mathe 6 – Lektion 15 bestanden",
      "shortname": "M6_L15_PASS",
      "description": "Du hast die Lektion 15 bestanden (Quiz bestanden).",
      "image": "badges/m6_l15.png",
      "criteria": [
        { "type": "quizgrade", "activityshortname": "quiz-main-15", "passinggrade": 80 }
      ],
      "autoissue": true,
      "active": true
    },
    {
      "name": "Mathe 6 – Math Wizard",
      "shortname": "M6_MATH_WIZARD",
      "description": "Alle Inhalte von Mathe 6 abgeschlossen.",
      "image": "badges/m6_math_wizard.png",
      "criteria": [
        { "type": "coursecompletion" }
      ],
      "autoissue": true,
      "active": true
    }
  ]
}
```

## Import & Refresh Workflow (Operator Runbook)
For a full rebuild:
1) Import course:
   - `OVERWRITE=1 ./scripts/import_content.sh` (or `make content-import`)
2) Apply completion rules:
   - `SET_COMPLETION=quiz ./scripts/import_content.sh`
3) Apply badges:
   - `BADGES=1 ./scripts/import_content.sh`

Recommended (single run):
```bash
SET_COMPLETION=quiz BADGES=1 OVERWRITE=1 ./scripts/import_content.sh
```

## Money Reward Policy (Outside Moodle)
Use badges as "proof of work" and keep payout rules stable, small, and capped.

### Suggested payout table (starting point)
- Each `M6_LXX_PASS` badge: 0.50–1.00 currency units.
- Weekly consistency bonus: +2–5 if >= 4 quiz sessions/week (can be approximated by 4 lesson badges or 4 logged attempts).
- `M6_MATH_WIZARD` one-time bonus: 5–15 (depends on total course length and your local allowance norms).

### Guardrails
- Weekly cap (e.g., 8–12 total) to avoid turning this into a salary.
- Reward improvements and reflection (optional): small bonus for correcting mistakes after a failed attempt.
- Keep base allowance separate from learning bonuses to reduce "crowding out" of intrinsic motivation.

## Next Implementation Steps (Concrete)
1) Add `content/courses/mathe6/badges.json` (start with lessons 01–24 main quizzes + `M6_MATH_WIZARD`).
2) Add badge icon assets under `content/courses/mathe6/badges/`.
3) Decide passing threshold policy:
   - Start with 70–80% for lesson pass; adjust after observing frustration/engagement.
4) (Optional automation) Create a script to set quiz grade-to-pass from `badges.json` so `passinggrade` is fully enforced.

