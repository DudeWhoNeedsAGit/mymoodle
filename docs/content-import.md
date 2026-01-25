# Content Import (Markdown + JSON)

This repo includes a local Moodle plugin + CLI to create courses from Markdown and JSON
without touching MBZ/XML.

## How it works

- Each course lives under `content/courses/<slug>/`.
- Each course has its own `manifest.json` describing the course, sections and books.
- Markdown files are read and stored using `FORMAT_MARKDOWN`.
- The CLI creates/updates the course and rebuilds sections + books.

## Quick start

```bash
make content-import
```

This imports **all** courses found under `content/courses/*/manifest.json` and overwrites
existing courses with the same shortname.

By default `make content-import` also runs post-import helpers:
- uses per-course import defaults from `manifest.json` under `import` (see below)
- falls back to repo defaults:
  - `SET_COMPLETION=quiz,assign,book,page,forum,label`
  - `QUIZ_GRADEPASS=2`
  - `ASSIGN_GRADEMAX=10`
  - `ASSIGN_GRADEPASS=2`
  - `CLEAN_DUPLICATE_ANSWERS=1`

Import a single course:

```bash
MANIFEST=/content/courses/ki6-8/manifest.json ./scripts/import_content.sh
```

Dry run:

```bash
DRY_RUN=1 ./scripts/import_content.sh
```

## CLI

Location: `plugins/local/contentimport/cli/import.php`

Options:
- `--manifest=/path/to/manifest.json` (required)
- `--categoryid=ID` (override category)
- `--overwrite` (update existing course by shortname)
- `--update` (update matching activities only)
- `--dry-run` (print actions only)

The wrapper `scripts/import_content.sh` scans all manifests and calls the CLI for each.

## Completion + grading defaults (recommended)

See `docs/completion-grading.md` for the exact per-module rules and SQL verification queries.

Common workflows:

```bash
# Re-import course and apply quiz completion + passing grade.
make re-import COURSE=mathe6

# Apply completion for content modules too (viewed completion).
MANIFEST=/content/courses/mathe6/manifest.json OVERWRITE=1 \
  SET_COMPLETION=quiz,book,page,forum,label CLEAN_DUPLICATE_ANSWERS=1 \
  ./scripts/import_content.sh
```

### Per-course defaults (manifest.json)

You can store import automation defaults in each course manifest:

```json
{
  "import": {
    "set_completion": "quiz,assign,book,page,forum,label",
    "quiz_gradepass": 2,
    "assign_grademax": 10,
    "assign_gradepass": 2,
    "clean_duplicate_answers": 1
  }
}
```

## Course structure

Example:

```
content/
  courses/
    ki6-8/
      manifest.json
      course.md
      sections/
        01-was-ist-ki.md
      books/
        lektion-1/
          intro.md
          01-ziele.md
```

## manifest.json schema

```json
{
  "course": {
    "fullname": "Course title",
    "shortname": "SHORT",
    "categoryid": 1,
    "summaryfile": "/content/courses/<slug>/course.md",
    "format": "topics",
    "numsections": 8
  },
  "sections": [
    {
      "number": 1,
      "name": "Section title",
      "summaryfile": "/content/courses/<slug>/sections/01-title.md",
      "book": "lektion-1",
      "activities": [
        {
          "type": "page",
          "name": "Page title",
          "introfile": "/content/courses/<slug>/pages/intro.md",
          "contentfile": "/content/courses/<slug>/pages/body.md"
        },
        {
          "type": "label",
          "name": "Label title",
          "textfile": "/content/courses/<slug>/labels/note.md"
        },
        {
          "type": "quiz",
          "quiz": "quiz-1"
        }
      ]
    }
  ],
  "books": [
    {
      "slug": "lektion-1",
      "name": "Book title",
      "introfile": "/content/courses/<slug>/books/lektion-1/intro.md",
      "chapters": [
        {"title": "Ziele", "file": "/content/courses/<slug>/books/lektion-1/01-ziele.md", "subchapter": 0}
      ]
    }
  ],
  "quizzes": [
    {
      "slug": "quiz-1",
      "name": "Quiz title",
      "introfile": "/content/courses/<slug>/quizzes/quiz-1/intro.md",
      "questionsfile": "/content/courses/<slug>/quizzes/quiz-1/questions.json",
      "grade": 10
    }
  ],
  "selfenrol": {
    "enabled": true,
    "roleid": 5,
    "enrolperiod": 0
  ]
}
```

## Markdown support

The importer **does not transform Markdown**. It stores raw Markdown as
`FORMAT_MARKDOWN` and Moodle renders it.

Supported today:
- Course summary (`course.md`)
- Section summaries (`sections/*.md`)
- Book intro + chapters (`books/*/*.md`)
- Page + label activities
- Quizzes (JSON -> GIFT -> quiz slots)
- Local file attachments referenced in Markdown

Local file links in Markdown (relative paths or `/content/...`) are uploaded into the
target file area and rewritten to `@@PLUGINFILE@@/path`.

## Quiz support

Each quiz lives under `content/courses/<slug>/quizzes/<quiz-slug>/` with an `intro.md`
and a `questions.json`. The manifest lists each quiz entry under `quizzes[]`, pointing
to the intro and the JSON. During import the CLI:

1. Reads the JSON (`questions.json`) and converts it to GIFT questions.
2. Creates or updates the quiz activity using the manifest-level slug/name.
3. Inserts the GIFT questions into the quiz bank and links them to the quiz slot.

The JSON follows this schema:

```json
{
  "questions": [
    {
      "type": "multichoice",
      "name": "Question title",
      "text": "Prompt text",
      "single": true,
      "answers": [
        {"text": "Correct answer", "fraction": 1},
        {"text": "Wrong answer", "fraction": 0}
      ]
    },
    {
      "type": "truefalse",
      "name": "TF title",
      "text": "Statement text",
      "answer": false
    },
    {
      "type": "shortanswer",
      "name": "Short answer title",
      "text": "Question prompt",
      "answers": [{"text": "Expected answer"}]
    }
  ]
}
```

Supported question types are: `multichoice`, `truefalse`, and `shortanswer`.

The CLI rewrites images/files referenced in `intro.md` or the JSON intro text using
`markdown_helper::store_files_from_markdown`, just like book chapters. This means you can
link local files in quiz intros and the importer uploads them into `mod_quiz/intro`.

## Quiz questions JSON

Example `questions.json`:

```json
{
  "questions": [
    {
      "type": "multichoice",
      "name": "KI im Alltag",
      "text": "Was ist ein Beispiel fuer KI?",
      "single": true,
      "answers": [
        {"text": "Autokorrektur", "fraction": 1},
        {"text": "Taschenrechner", "fraction": 0}
      ]
    },
    {
      "type": "truefalse",
      "name": "KI denkt wie Menschen",
      "text": "KI denkt wie ein Mensch.",
      "answer": false
    },
    {
      "type": "shortanswer",
      "name": "Beispiel nennen",
      "text": "Nenne ein KI-Beispiel.",
      "answers": [{"text": "Sprachassistent"}]
    }
  ]
}
```

Supported question types:
- `multichoice`
- `truefalse`
- `shortanswer`

## Mathe 6 quiz generator

This repo includes a generator that creates one quiz per Mathe 6 lesson and
updates the course manifest so the quizzes are imported automatically.

Run:

```bash
scripts/generate_mathe6_quizzes.py --count 12 --seed 42
```

It writes:
- `content/courses/mathe6/quizzes/quiz-XX/intro.md`
- `content/courses/mathe6/quizzes/quiz-XX/questions.json`
- and updates `content/courses/mathe6/manifest.json` with quiz activities.

## Overwrite behavior

With `--overwrite`, the importer will:
1) Update course metadata (fullname, summary, format)
2) Remove all existing modules in the course
3) Recreate sections + books

This keeps the course ID stable but replaces the content.

With `--update`, the importer will:
1) Update course metadata and section summaries
2) Replace only matching activities (book/page/label/quiz) by name/slug
3) Leave other modules in the course untouched

## Roadmap

See `docs/roadmap.md` for planned features and next steps.
